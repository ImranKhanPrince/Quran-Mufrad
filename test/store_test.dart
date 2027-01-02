import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/core/storage_io.dart';

/// How the user's words survive damaged files, failed and racing writes, and
/// a second browser tab.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late QuranRepo repo;
  late Lemma amana, mumin, kitab;
  var now = DateTime(2026, 1, 1, 9);

  setUpAll(() async {
    repo = await QuranRepo.load();
    amana = repo.lemmaByKey('آمَنَ|أمن')!;
    mumin = repo.lemmaByKey('مُؤْمِن|أمن')!;
    kitab = repo.lemmaByKey('كِتاب|كتب')!;
  });
  setUp(() => now = DateTime(2026, 1, 1, 9));

  Future<UserStore> open(Storage storage, {bool autosave = false}) =>
      UserStore.open(repo: repo, storage: storage, clock: () => now, autosave: autosave);

  Map<String, dynamic> decode(String? text) => jsonDecode(text!) as Map<String, dynamic>;
  Set<String> wordsIn(String? text) => (decode(text)['words'] as Map<String, dynamic>).keys.toSet();

  /// A document with the first [count] words of the lexicon.
  Future<String> documentOf(int count) async {
    final store = await open(MemoryStorage());
    repo.lemmas.take(count).forEach(store.collect);
    return store.exportJson();
  }

  group('files', () {
    late Directory root, documents, public;
    late File primary, previous, settings, backup;

    setUp(() {
      root = Directory.systemTemp.createTempSync('mufradat-store');
      documents = Directory('${root.path}/app')..createSync();
      public = Directory('${root.path}/Documents/Mufradat');
      primary = File('${documents.path}/mufradat.json');
      previous = File('${primary.path}.bak');
      settings = File('${documents.path}/mufradat-settings.json');
      backup = File('${public.path}/mufradat-backup.json');
    });
    tearDown(() => root.deleteSync(recursive: true));

    IoStorage storage() => IoStorage(documents: documents, backupFolders: [public]);
    List<String> names(Directory folder) => folder.existsSync()
        ? ([for (final f in folder.listSync()) f.uri.pathSegments.lastWhere((s) => s.isNotEmpty)]
          ..sort())
        : [];

    /// Two saves a minute apart, so that the previous copy lacks only the last
    /// word and is older than the backup.
    Future<void> study() async {
      final store = await open(storage());
      store
        ..collect(amana, at: const WordLoc(2, 3, 2))
        ..setRootNote(repo.rootOf(amana)!, 'safety');
      await store.flush();
      now = now.add(const Duration(minutes: 1));
      store.collect(kitab);
      await store.flush();
      store.dispose();
    }

    test('a first run writes nothing and says nothing', () async {
      final store = await open(storage());
      await store.flush();
      expect(store.notice.value, isNull);
      expect(names(documents), isEmpty);
      expect(names(public), isEmpty);
    });

    test('a save, the copy before it, and the backup', () async {
      await study();
      expect(names(documents), ['mufradat.json', 'mufradat.json.bak']);
      expect(names(public), ['mufradat-backup.json'], reason: 'nothing temporary is left');
      expect(wordsIn(primary.readAsStringSync()), {amana.key, kitab.key});
      expect(wordsIn(previous.readAsStringSync()), {amana.key});
      expect(wordsIn(backup.readAsStringSync()), {amana.key, kitab.key});
      final store = await open(storage());
      expect(store.notice.value, isNull);
      expect(store.collectedCount, 2);
    });

    for (final (how, damage) in <(String, void Function(File))>[
      ('cut short', (f) => f.writeAsStringSync(f.readAsStringSync().substring(0, 90))),
      ('not text', (f) => f.writeAsBytesSync([0xff, 0xfe, 0x00, 0xd8, 0x01])),
      ('something else', (f) => f.writeAsStringSync('{"app":"mufradat","words":[]}')),
    ]) {
      test('the save is $how: the newer of the other copies takes over', () async {
        await study();
        damage(primary);
        final bad = primary.readAsBytesSync();

        final store = await open(storage());
        expect(store.entries.map((e) => e.lemma), unorderedEquals([amana, kitab]),
            reason: 'the backup has the last word, the previous copy does not');
        expect(store.rootNote(repo.rootOf(amana)!), 'safety');
        final notice = store.notice.value!;
        expect(notice.from, DataCopy.backup);
        expect(notice.keptAt, '${public.path}/mufradat-damaged-2026-01-01.json');
        expect(File(notice.keptAt!).readAsBytesSync(), bad);

        // The next saves put both copies right and never touch the damaged one.
        await store.flush();
        store.collect(mumin);
        await store.flush();
        expect(wordsIn(primary.readAsStringSync()), {amana.key, kitab.key, mumin.key});
        expect(wordsIn(previous.readAsStringSync()), {amana.key, kitab.key});
        expect(File(notice.keptAt!).readAsBytesSync(), bad);

        // The notice stays until it is read.
        final again = await open(storage());
        expect(again.collectedCount, 3);
        expect(again.notice.value!.from, DataCopy.backup);
        expect(again.notice.value!.keptAt, notice.keptAt);
        again.dismissNotice();
        await again.flush();
        expect((await open(storage())).notice.value, isNull);
      });
    }

    test('an empty save is not worth keeping', () async {
      await study();
      primary.writeAsStringSync('');
      final store = await open(storage());
      expect(store.collectedCount, 2);
      expect(store.notice.value!.keptAt, isNull);
      expect(names(public), ['mufradat-backup.json']);
    });

    test('the save is damaged and the backup is the older copy: the previous one takes over',
        () async {
      now = DateTime(2025, 12, 1);
      final old = await documentOf(1);
      now = DateTime(2026, 1, 1, 9);
      await study();
      backup.writeAsStringSync(old);
      primary.writeAsStringSync('{"app":"mufr');
      final store = await open(storage());
      expect(store.entries.single.lemma, amana);
      expect(store.notice.value!.from, DataCopy.previous);
    });

    test('the save is damaged and there is no backup: the previous copy takes over', () async {
      await study();
      backup.deleteSync();
      primary.writeAsStringSync('{"app":"mufr');
      final store = await open(storage());
      expect(store.entries.single.lemma, amana);
      expect(store.notice.value!.from, DataCopy.previous);
    });

    test('both private copies damaged: the backup takes over', () async {
      await study();
      primary.writeAsStringSync('{"app":"mufr');
      previous.writeAsStringSync('nonsense');
      final store = await open(storage());
      expect(store.collectedCount, 2);
      expect(store.notice.value!.from, DataCopy.backup);
      await store.flush();
      expect(wordsIn(primary.readAsStringSync()), {amana.key, kitab.key});
      expect(names(public), [
        'mufradat-backup.json',
        'mufradat-damaged-2026-01-01-2.json',
        'mufradat-damaged-2026-01-01.json',
      ]);
    });

    test('both private copies gone: the backup takes over', () async {
      await study();
      primary.deleteSync();
      previous.deleteSync();
      final store = await open(storage());
      expect(store.collectedCount, 2);
      expect((store.notice.value!.from, store.notice.value!.keptAt), (DataCopy.backup, null));
    });

    test('nothing readable: every damaged file outlives the new words', () async {
      final many = await documentOf(300);
      documents.createSync();
      public.createSync(recursive: true);
      final cut = many.substring(0, many.length - 10);
      primary.writeAsStringSync('$cut 1');
      previous.writeAsStringSync('$cut 2');
      backup.writeAsStringSync('$cut 3');

      final store = await open(storage());
      expect(store.collectedCount, 0);
      expect(store.notice.value!.from, isNull);
      expect(store.notice.value!.keptAt, endsWith('mufradat-damaged-2026-01-01.json'));
      store.collect(amana);
      await store.flush();

      expect(wordsIn(primary.readAsStringSync()), {amana.key});
      expect(wordsIn(backup.readAsStringSync()), {amana.key});
      String kept(String name) => File('${public.path}/$name').readAsStringSync();
      expect(kept('mufradat-damaged-2026-01-01.json'), '$cut 1');
      expect(kept('mufradat-damaged-2026-01-01-2.json'), '$cut 2');
      expect(kept('mufradat-backup-2026-01-01.json'), '$cut 3');
    });

    test('one word does not replace a backup of hundreds', () async {
      final many = await documentOf(300);
      final one = await documentOf(1);
      public.createSync(recursive: true);
      backup.writeAsStringSync(many);
      primary.writeAsStringSync(one);

      final store = await open(storage());
      expect(store.collectedCount, 1);
      store.setNote(store.entries.single.lemma, 'mine');
      await store.flush();
      final kept = File('${public.path}/mufradat-backup-2026-01-01.json');
      expect(kept.readAsStringSync(), many);
      expect(wordsIn(backup.readAsStringSync()), hasLength(1));

      // Only once: the backup is this store's own from now on.
      store.collect(amana);
      await store.flush();
      expect(names(public), ['mufradat-backup-2026-01-01.json', 'mufradat-backup.json']);
    });

    test('words removed by the user leave no second backup', () async {
      primary.writeAsStringSync(await documentOf(30));
      public.createSync(recursive: true);
      backup.writeAsStringSync(await documentOf(30));
      final store = await open(storage());
      store.entries.take(20).map((e) => e.lemma).forEach(store.remove);
      await store.flush();
      expect(names(public), ['mufradat-backup.json']);
      expect(wordsIn(backup.readAsStringSync()), hasLength(10));

      // Replacing everything is another matter: it may have been the wrong file.
      store.importJson(await documentOf(2), merge: false);
      await store.flush();
      expect(names(public), ['mufradat-backup-2026-01-01.json', 'mufradat-backup.json']);
    });

    test('a backup of an earlier install is left alone', () async {
      public.createSync(recursive: true);
      backup.writeAsStringSync('theirs');
      Process.runSync('chmod', ['444', backup.path]);
      final store = await open(storage());
      expect(store.notice.value, isNull, reason: 'it is not a damaged copy of this app');
      store.collect(amana);
      await store.flush();
      expect(backup.readAsStringSync(), 'theirs');
      expect(store.backup.value.path, '${public.path}/mufradat-backup-2.json');
      expect(store.backup.value.error, isNull);
    });

    test('a folder that allows only the backup itself', () async {
      // A directory in the place of the temporary file: it cannot be written.
      Directory('${backup.path}.tmp').createSync(recursive: true);
      final store = await open(storage());
      store.collect(amana);
      await store.flush();
      expect(store.backup.value.error, isNull);
      expect(wordsIn(backup.readAsStringSync()), {amana.key});
    });

    for (final (how, end) in [
      ('fails', _HalfWay.fails),
      ('fails, and so does putting back the old text', _HalfWay.failsTwice),
      ('is cut off by the end of the app', _HalfWay.neverEnds),
    ]) {
      test('writing over the backup $how half way: no word is lost', () async {
        final own = Directory('${documents.path}/backup');
        IoStorage storage() => IoStorage(documents: documents, backupFolders: [public, own]);
        final store = await open(storage());
        repo.lemmas.take(20).forEach(store.collect);
        await store.flush();
        store.dispose();
        final old = backup.readAsStringSync();

        // Nothing can be written beside the backup from now on.
        Directory('${backup.path}.tmp').createSync();
        for (var n = 2; n <= 9; n++) {
          Directory('${public.path}/mufradat-backup-$n.json').createSync();
        }
        now = now.add(const Duration(minutes: 1));
        final next = await open(storage());
        next.collect(repo.lemmas[30]);
        final file = _FullFile(backup, end);
        await IOOverrides.runZoned(
          () async {
            final flushed = next.flush();
            if (end == _HalfWay.neverEnds) {
              await file.halfWay.future;
            } else {
              await flushed;
            }
          },
          createFile: (path) => path == backup.path ? file : Zone.root.run(() => File(path)),
        );
        expect(file.halfWay.isCompleted, isTrue);
        next.dispose();
        if (end == _HalfWay.fails) {
          expect(backup.readAsStringSync(), old);
          expect(names(own), ['mufradat-backup.json'], reason: 'the new one, in the next folder');
        } else {
          expect(() => decode(backup.readAsStringSync()), throwsFormatException);
        }

        // With both saves gone the best copy is still found.
        primary.writeAsStringSync('{"app":"mufr');
        previous.writeAsStringSync('nonsense');
        final last = await open(storage());
        expect(last.collectedCount, end == _HalfWay.neverEnds ? 20 : 21);
        expect(last.notice.value!.from, DataCopy.backup);
      });
    }

    test('damaged saves are out of the way although the shared folder never answers', () async {
      await study();
      primary.writeAsStringSync('{"app":"mufr 1');
      previous.writeAsStringSync('{"app":"mufr 2');
      final stuck = IoStorage(documents: documents, backupFolders: [_StuckFolder(public.path)]);
      final saved = await SavedData.read(
        stuck,
        clock: () => now,
        patience: const Duration(milliseconds: 200),
      );
      expect(saved.words!['words'], hasLength(2), reason: 'the backup itself can be read');
      expect(saved.notice!.from, DataCopy.backup);
      expect(saved.notice!.keptAt, isNull, reason: 'it is still on its way');
      for (var time = 1; time <= 3; time++) {
        await stuck.write('{"time":$time}');
      }
      expect(primary.readAsStringSync(), '{"time":3}');
      expect(previous.readAsStringSync(), '{"time":2}');
      String kept(String name) => File('${documents.path}/$name').readAsStringSync();
      expect(kept('mufradat-damaged-2026-01-01.json'), '{"app":"mufr 1');
      expect(kept('mufradat-damaged-2026-01-01-2.json'), '{"app":"mufr 2');
    });

    test('a damaged save that could not be moved is not written over', () async {
      await study();
      primary.writeAsStringSync('{"app":"mufr');
      final place = storage();
      Process.runSync('chmod', ['555', documents.path]);
      await expectLater(
          place.setAside(DataCopy.primary, 'mufradat-damaged'), throwsA(isA<FileSystemException>()));
      Process.runSync('chmod', ['755', documents.path]);
      await place.write('{"new":1}');
      expect(primary.readAsStringSync(), '{"new":1}');
      expect(File('${documents.path}/mufradat-damaged.json').readAsStringSync(), '{"app":"mufr');
    });

    test('a full disk leaves the backup of this run where it is', () async {
      final own = Directory('${documents.path}/backup');
      final store = await open(IoStorage(documents: documents, backupFolders: [public, own]));
      store.collect(amana);
      await store.flush();
      expect(store.backup.value.written, isTrue);
      final old = backup.readAsStringSync();

      Future<void> withoutRoom(Future<void> Function() action) => IOOverrides.runZoned(
            action,
            createFile: (path) {
              final file = Zone.root.run(() => File(path));
              return path.endsWith('.tmp') ? _NoRoom(file) : file;
            },
          );
      for (final lemma in [kitab, mumin]) {
        store.collect(lemma);
        await withoutRoom(store.flush);
        expect(names(public), ['mufradat-backup.json']);
        expect(backup.readAsStringSync(), old);
        expect(names(own), isEmpty);
        expect(store.backup.value.error, isNotNull);
        expect(store.backup.value.written, isFalse, reason: 'it is older than the words');
      }
      await store.flush();
      expect(names(public), ['mufradat-backup.json']);
      expect(wordsIn(backup.readAsStringSync()), {amana.key, kitab.key, mumin.key});
      expect(store.backup.value.error, isNull);
      expect(store.backup.value.path, backup.path);
    });

    test('whether a file is there: nobody knows without the shared folder', () async {
      final storage = IoStorage(documents: documents, external: () async => null);
      await expectLater(storage.isThere('${public.path}/kept.json'),
          throwsA(isA<FileSystemException>()));
    });

    test('no room in the shared folder only: the backup there is not written over', () async {
      final own = Directory('${documents.path}/backup');
      final store = await open(IoStorage(documents: documents, backupFolders: [public, own]));
      store.collect(amana);
      await store.flush();
      final old = backup.readAsStringSync();
      store.collect(kitab);
      final file = _FullFile(backup, _HalfWay.fails);
      await IOOverrides.runZoned(
        store.flush,
        createFile: (path) {
          if (path == backup.path) return file;
          final other = Zone.root.run(() => File(path));
          return path == '${backup.path}.tmp' ? _NoRoom(other) : other;
        },
      );
      expect(file.halfWay.isCompleted, isFalse);
      expect(backup.readAsStringSync(), old);
      expect(wordsIn(File('${own.path}/mufradat-backup.json').readAsStringSync()),
          {amana.key, kitab.key});
    });

    test('no room for a new backup in one folder: it goes to the next, complete', () async {
      final own = Directory('${documents.path}/backup');
      Directory('${backup.path}.tmp').createSync(recursive: true);
      final store = await open(IoStorage(documents: documents, backupFolders: [public, own]));
      store.collect(amana);
      final file = _FullFile(backup, _HalfWay.fails);
      await IOOverrides.runZoned(
        store.flush,
        createFile: (path) => path == backup.path ? file : Zone.root.run(() => File(path)),
      );
      expect(file.halfWay.isCompleted, isTrue);
      expect(names(public), ['mufradat-backup.json.tmp'], reason: 'half a backup is none');
      expect(wordsIn(File('${own.path}/mufradat-backup.json').readAsStringSync()), {amana.key});
    });

    test('the old text is kept in a file of its own while the backup is written over', () async {
      final own = Directory('${documents.path}/backup')..createSync();
      final other = File('${own.path}/mufradat-backup.json');
      other.writeAsStringSync(await documentOf(3));
      final before = other.readAsStringSync();
      now = now.add(const Duration(minutes: 1));
      public.createSync(recursive: true);
      backup.writeAsStringSync(await documentOf(5));
      Directory('${backup.path}.tmp').createSync();
      final store = await open(IoStorage(documents: documents, backupFolders: [public, own]));
      now = now.add(const Duration(minutes: 1));
      store.collect(repo.lemmas[20]);
      await store.flush();
      expect(wordsIn(backup.readAsStringSync()), hasLength(6));
      expect(names(own), ['mufradat-backup.json'], reason: 'and is gone afterwards');
      expect(other.readAsStringSync(), before);
    });

    test('a damaged copy that could not be moved gets nothing newer in its place', () async {
      await study();
      previous.writeAsStringSync('{"app":"mufr');
      final place = storage();
      // There is no such folder.
      await expectLater(place.setAside(DataCopy.previous, 'gone/mufradat-damaged'),
          throwsA(isA<FileSystemException>()));
      await place.write('{"new":1}');
      expect(primary.readAsStringSync(), '{"new":1}');
      expect(previous.readAsStringSync(), '{"app":"mufr');

      // It is tried again before every save.
      Directory('${documents.path}/gone').createSync();
      await place.write('{"new":2}');
      expect(File('${documents.path}/gone/mufradat-damaged.json').readAsStringSync(),
          '{"app":"mufr');
      expect(previous.readAsStringSync(), '{"new":1}');
    });

    test('a damaged file moves to the backup folder under a name that is free', () async {
      public.createSync(recursive: true);
      // A file that is there and cannot be seen.
      Link('${public.path}/bad.json').createSync('${root.path}/nowhere');
      final bad = File('${documents.path}/bad.json')..writeAsStringSync('bad');
      expect(await storage().makeReachable(bad.path), '${public.path}/bad-2.json');
      expect(File('${public.path}/bad-2.json').readAsStringSync(), 'bad');
      expect(bad.existsSync(), isFalse);

      // One that cannot be copied stays, and leaves no empty file there.
      final locked = File('${documents.path}/locked.json')..writeAsStringSync('locked');
      Process.runSync('chmod', ['000', locked.path]);
      expect(await storage().makeReachable(locked.path), locked.path);
      expect(File('${public.path}/locked.json').existsSync(), isFalse);
      expect(locked.existsSync(), isTrue);
    });

    group('on Android', () {
      late Directory shared;
      late File backup;
      var ready = false;
      setUp(() {
        shared = Directory('${root.path}/shared')..createSync();
        backup = File('${shared.path}/Documents/Mufradat/mufradat-backup.json');
        ready = false;
      });

      /// The shared storage is there only once it is [ready].
      IoStorage storage({bool throws = false}) => IoStorage(
            documents: documents,
            external: () async => ready
                ? Directory('${shared.path}/Android/data/app/files')
                : throws ? throw Exception('not mounted') : null,
          );

      for (final throws in [false, true]) {
        test('no shared folder yet ${throws ? '(an error)' : ''}: he is told, and it is tried '
            'again', () async {
          final store = await open(storage(throws: throws));
          store.dismissNotice();
          store.collect(amana);
          await store.flush();
          expect(wordsIn(primary.readAsStringSync()), {amana.key});
          expect(store.saveFailed.value, isFalse);
          final status = store.backup.value;
          expect(status.error, isNotNull);
          expect((status.supported, status.path, status.written), (true, null, false));
          expect(shared.listSync(), isEmpty);
          expect(Directory('${documents.path}/backup').existsSync(), isFalse);

          ready = true;
          store.collect(kitab);
          await store.flush();
          expect(store.backup.value.path, backup.path);
          expect(store.backup.value.error, isNull);
          expect(store.backup.value.written, isTrue);
          expect(wordsIn(backup.readAsStringSync()), {amana.key, kitab.key});
          expect(store.notice.value, isNull);
        });
      }

      test('the shared folder is off limits: he is told that the backup is elsewhere', () async {
        ready = true;
        File('${shared.path}/Documents').writeAsStringSync('no folder');
        final store = await open(storage());
        store.collect(amana);
        await store.flush();
        final status = store.backup.value;
        expect(status.path, '${shared.path}/Android/data/app/files/backup/mufradat-backup.json');
        expect(status.error, contains('is kept in the app folder'));
        expect(status.written, isTrue);
      });

      test('the backup in it has not been seen, and is no missing one', () async {
        ready = true;
        final first = await open(storage());
        repo.lemmas.take(5).forEach(first.collect);
        await first.flush();
        now = now.add(const Duration(minutes: 1));
        Process.runSync('chmod', ['555', documents.path]);
        first
          ..collect(repo.lemmas[8])
          ..remove(repo.lemmas[2]);
        await first.flush();
        Process.runSync('chmod', ['755', documents.path]);
        expect(wordsIn(primary.readAsStringSync()), hasLength(5));

        ready = false;
        now = now.add(const Duration(minutes: 1));
        final store = await open(storage());
        store.collect(repo.lemmas[9]);
        await store.flush();
        expect(store.backup.value.error, isNotNull);
        ready = true;
        await store.backupNow();
        expect(store.entries.map((e) => e.lemma),
            unorderedEquals([for (final i in [0, 1, 3, 4, 8, 9]) repo.lemmas[i]]));
        expect(store.notice.value, isNull);
        expect(names(backup.parent), ['mufradat-backup.json']);
        expect(wordsIn(backup.readAsStringSync()), hasLength(6));

        // Without a save it may be the only copy.
        primary.deleteSync();
        previous.deleteSync();
        ready = false;
        final last = await open(storage());
        expect(last.notice.value!.toJson(), {'from': null, 'backupUnread': true});
        ready = true;
        last.collect(repo.lemmas[30]);
        await last.flush();
        expect(last.collectedCount, 7);
        expect(last.notice.value!.from, DataCopy.backup);
      });

      testWidgets('it is there a moment later: Settings knows the place', (tester) async {
        final storage = _Shared()..locations = [null];
        final store = await open(storage, autosave: true);
        await tester.pump();
        expect((store.backup.value.supported, store.backup.value.path), (true, null));
        await tester.pump(const Duration(seconds: 2));
        expect(store.backup.value.path, 'memory');
        store.dispose();
      });
    });

    test('a damaged settings file costs neither words nor settings', () async {
      final first = await open(storage());
      first
        ..updateSettings((s) => s.copyWith(theme: AppTheme.dark, lastSurah: 2, lastAyah: 5))
        ..collect(amana);
      await first.flush();
      settings.writeAsStringSync('{"app":');
      final store = await open(storage());
      expect(store.collectedCount, 1);
      expect(store.settings.value, first.settings.value, reason: 'the words document has them too');
    });
  });

  group('copies that disagree', () {
    late Directory root, documents, public, fallback;
    late File primary, backup, second;

    setUp(() {
      root = Directory.systemTemp.createTempSync('mufradat-copies');
      documents = Directory('${root.path}/app')..createSync();
      public = Directory('${root.path}/Documents/Mufradat');
      fallback = Directory('${root.path}/external/backup');
      primary = File('${documents.path}/mufradat.json');
      backup = File('${public.path}/mufradat-backup.json');
      second = File('${fallback.path}/mufradat-backup.json');
    });

    void mode(FileSystemEntity what, String mode) =>
        Process.runSync('chmod', [mode, what.path]);
    tearDown(() {
      for (final folder in [documents, public, fallback]) {
        if (folder.existsSync()) mode(folder, '755');
      }
      root.deleteSync(recursive: true);
    });

    IoStorage storage() => IoStorage(documents: documents, backupFolders: [public, fallback]);
    List<String> names(Directory folder) => folder.existsSync()
        ? ([for (final f in folder.listSync()) f.uri.pathSegments.lastWhere((s) => s.isNotEmpty)]
          ..sort())
        : [];
    String everything() => [
          for (final f in root.listSync(recursive: true).whereType<File>()) f.readAsStringSync(),
        ].join('\n');

    /// Saves the first [count] words, a minute passes, and then the app's own
    /// folder cannot be written while the backup still can.
    Future<UserStore> unsaved(int count) async {
      final store = await open(storage());
      repo.lemmas.take(count).forEach(store.collect);
      await store.flush();
      now = now.add(const Duration(minutes: 1));
      mode(documents, '555');
      return store;
    }

    test('changes that only reached the backup are brought in, removals too', () async {
      final store = await unsaved(100);
      repo.lemmas.skip(100).take(8).forEach(store.collect);
      store
        ..remove(repo.lemmas[3])
        ..setNote(repo.lemmas[5], 'only in the backup')
        ..setRootNote(repo.rootOf(amana)!, 'safety');
      await store.flush();
      expect(store.saveFailed.value, isTrue);
      expect(store.backup.value.error, isNull);
      store.dispose();
      mode(documents, '755');

      now = now.add(const Duration(minutes: 1));
      final next = await open(storage());
      next.remove(repo.lemmas[7]); // before the backup has been looked at
      await next.flush();
      expect(next.collectedCount, 106);
      expect(next.entryOf(repo.lemmas[3]), isNull, reason: 'he removed it');
      expect(next.entryOf(repo.lemmas[7]), isNull, reason: 'he removed it just now');
      expect(next.entryOf(repo.lemmas[5])!.note, 'only in the backup');
      expect(next.rootNote(repo.rootOf(amana)!), 'safety');
      expect(next.notice.value, isNull, reason: 'nothing is missing');
      for (final file in [primary, backup]) {
        expect(wordsIn(file.readAsStringSync()), hasLength(106));
      }
      expect(names(public), ['mufradat-backup.json']);
      expect((await open(storage())).collectedCount, 106);
    });

    test('saving goes on failing: nothing is lost over several starts', () async {
      final store = await unsaved(10);
      store.collect(repo.lemmas[10]);
      await store.flush();
      for (var run = 1; run <= 3; run++) {
        now = now.add(const Duration(minutes: 1));
        final next = await open(storage());
        next.collect(repo.lemmas[10 + run]);
        await next.flush();
        expect(next.saveFailed.value, isTrue);
        expect(next.collectedCount, 11 + run);
      }
      mode(documents, '755');
      final last = await open(storage());
      await last.flush();
      expect(last.collectedCount, 14);
      expect(wordsIn(primary.readAsStringSync()), hasLength(14));
    });

    test('a newer backup of unknown origin is kept, and he is told', () async {
      public.createSync(recursive: true);
      primary.writeAsStringSync(await documentOf(100));
      now = now.add(const Duration(minutes: 1));
      final newer = await documentOf(108);
      backup.writeAsStringSync(newer);

      final store = await open(storage());
      store.setNote(repo.lemmas[0], 'mine');
      await store.flush();
      expect(store.collectedCount, 100, reason: 'he may have removed the others himself');
      expect(File('${public.path}/mufradat-backup-2026-01-01.json').readAsStringSync(), newer);
      expect(wordsIn(backup.readAsStringSync()), hasLength(100));
      expect(store.notice.value!.toJson(), {
        'from': 'primary',
        'backupAt': '${public.path}/mufradat-backup-2026-01-01.json',
      });

      // Until he has read it, and once.
      final again = await open(storage());
      await again.flush();
      expect(again.notice.value!.toJson(), store.notice.value!.toJson());
      again.dismissNotice();
      await again.flush();
      final last = await open(storage());
      last.collect(repo.lemmas[200]);
      await last.flush();
      expect(last.notice.value, isNull);
      expect(names(public), ['mufradat-backup-2026-01-01.json', 'mufradat-backup.json']);
    });

    test('importing the newer backup answers the notice', () async {
      final storage = MemoryStorage(await documentOf(10));
      now = now.add(const Duration(minutes: 1));
      storage.backup = await documentOf(12);
      final store = await open(storage);
      await store.flush();
      expect(store.notice.value!.backupAt, 'mufradat-backup-2026-01-01.json');
      store.importJson(storage.kept.values.single);
      expect(store.collectedCount, 12);
      expect(store.notice.value, isNull);
    });

    testWidgets('a backup that cannot be read in time does not hold up the words', (tester) async {
      final storage = _Recorder();
      final store = await open(storage, autosave: true);
      storage.backupRead = Completer();
      store.collect(amana);
      await tester.pump(const Duration(seconds: 2));
      expect(storage.log, isEmpty);
      await tester.pump(const Duration(seconds: 3));
      expect(storage.log, ['words']);
      await tester.pump(const Duration(seconds: 10));
      store.dispose();
    });

    testWidgets('it is looked at by itself, after the start', (tester) async {
      final storage = _Recorder();
      final store = await open(storage);
      repo.lemmas.take(5).forEach(store.collect);
      await store.flush();
      now = now.add(const Duration(minutes: 1));
      storage.brokenWords = true;
      store.collect(kitab);
      await store.flush();
      expect(wordsIn(storage.data), hasLength(5));
      storage.brokenWords = false;
      storage.log.clear();

      final next = await open(storage, autosave: true);
      final had = next.entries.length;
      var fired = 0;
      next.changes.addListener(() => fired++);
      expect(had, 5, reason: 'the start does not wait');
      await tester.pump(const Duration(milliseconds: 1500));
      expect(next.collectedCount, 6);
      expect(next.watch(kitab).value.collected, isTrue);
      expect(fired, 1);
      await tester.pump(const Duration(minutes: 1));
      expect(storage.log, ['words', 'backup']);
      expect(wordsIn(storage.data), hasLength(6));
      storage.log.clear();

      // All is well: nothing is written, and nothing goes on.
      final last = await open(storage, autosave: true);
      await tester.pump(const Duration(minutes: 5));
      expect(storage.log, isEmpty);
      expect(last.backup.value.written, isTrue);
      storage.backup = null;
      final lost = await open(storage, autosave: true);
      await tester.pump(const Duration(seconds: 2));
      expect(lost.backup.value.written, isFalse);
      await tester.pump(const Duration(minutes: 1));
      expect(storage.log, ['backup']);
      expect(lost.backup.value.written, isTrue);
    });

    test('a backup of the same words, written a moment later, is no news', () async {
      public.createSync(recursive: true);
      primary.writeAsStringSync(await documentOf(30));
      final doc = decode(primary.readAsStringSync());
      doc['savedAt'] = (doc['savedAt'] as int) + 30000;
      backup.writeAsStringSync(jsonEncode(doc));
      final store = await open(storage());
      await store.flush();
      store.collect(repo.lemmas[40]);
      await store.flush();
      expect(store.notice.value, isNull);
      expect(names(public), ['mufradat-backup.json']);
    });

    test('a backup of 1.0.0+2 is no news after a word is removed, whatever the clock says',
        () async {
      // It is dated a moment later than its save. The clock was set back, so
      // that the next saves are only one apart.
      final storage = MemoryStorage(await documentOf(6));
      final at = decode(storage.data)['savedAt'] as int;
      storage.backup = storage.data!.replaceFirst('$at', '${at + 3}');
      now = now.subtract(const Duration(hours: 1));
      final disk = _Shared()
        ..data = storage.data
        ..backup = storage.backup;
      final store = await open(disk);
      store.remove(repo.lemmas[2]);
      disk.brokenBackup = true;
      await store.flush();
      expect(wordsIn(disk.data), hasLength(5));
      expect(wordsIn(disk.backup), hasLength(6));
      disk.brokenBackup = false;
      final next = await open(disk);
      next.collect(repo.lemmas[10]);
      await next.flush();
      expect(next.notice.value, isNull);
      expect(disk.kept, isEmpty);
      expect(wordsIn(disk.backup), hasLength(6));
    });

    test('everything replaced, and it could not be saved: he is told of the old backup',
        () async {
      final disk = _Shared();
      final store = await open(disk);
      repo.lemmas.take(5).forEach(store.collect);
      await store.flush();
      now = now.add(const Duration(minutes: 1));
      disk.brokenWords = true;
      store.collect(repo.lemmas[8]);
      await store.flush();
      expect(wordsIn(disk.backup), hasLength(6));
      store.importJson(await documentOf(1), merge: false);
      await store.flush();
      // Only this file has the sixth word now, and the save has five.
      expect(wordsIn(disk.kept.values.single), hasLength(6));
      expect(store.notice.value!.backupAt, disk.kept.keys.single);

      // Where that word was saved, he took it away himself.
      now = now.add(const Duration(days: 1));
      final other = _Shared();
      final second = await open(other);
      repo.lemmas.take(5).forEach(second.collect);
      await second.flush();
      other.brokenWords = true;
      second.importJson(await documentOf(1), merge: false);
      await second.flush();
      expect(other.kept, hasLength(1));
      expect(second.notice.value, isNull);
    });

    test('a backup dated in the future takes no words away', () async {
      public.createSync(recursive: true);
      primary.writeAsStringSync(await documentOf(30));
      now = DateTime(2027);
      backup.writeAsStringSync(await documentOf(20));
      now = DateTime(2026, 1, 2);
      final store = await open(storage());
      await store.flush();
      expect(store.collectedCount, 30);
      store.collect(repo.lemmas[40]);
      await store.flush();
      expect(wordsIn(primary.readAsStringSync()), hasLength(31));
      expect(wordsIn(backup.readAsStringSync()), hasLength(31));
    });

    test('a damaged record: the backup that still has it is kept', () async {
      final first = await open(storage());
      [amana, kitab].forEach(first.collect);
      first.setNote(kitab, 'a note of his');
      await first.flush();
      final whole = backup.readAsStringSync();
      final doc = decode(primary.readAsStringSync());
      (doc['words'] as Map)[kitab.key] = 'broken';
      primary.writeAsStringSync(jsonEncode(doc));

      final store = await open(storage());
      await store.flush();
      store.collect(mumin);
      await store.flush();
      expect(store.entryOf(kitab), isNull);
      final kept = File('${public.path}/mufradat-backup-2026-01-01.json');
      expect(kept.readAsStringSync(), whole);
      expect(store.notice.value!.backupAt, kept.path);
      expect((store.notice.value!.from, store.notice.value!.records), (DataCopy.primary, 1));

      // Importing it brings the word back.
      store.importJson(kept.readAsStringSync());
      expect(store.entryOf(kitab)!.note, 'a note of his');
      await store.flush();
      await (await open(storage())).flush();
      expect(names(public), hasLength(2), reason: 'only once');
    });

    for (final newer in [1, 5, 10]) {
      test('a damaged backup with $newer newer words is kept', () async {
        final first = await open(storage());
        repo.lemmas.take(100).forEach(first.collect);
        await first.flush();
        now = now.add(const Duration(minutes: 1));
        repo.lemmas.skip(100).take(newer).forEach(first.collect);
        await first.flush();
        final text = backup.readAsStringSync();
        final bad = text.substring(0, text.length - 1);
        backup.writeAsStringSync(bad);
        primary.writeAsStringSync('{"app":"mufr');

        final store = await open(storage());
        expect(store.collectedCount, 100);
        expect(store.notice.value!.from, DataCopy.previous);
        await store.flush();
        expect(File('${public.path}/mufradat-backup-2026-01-01.json').readAsStringSync(), bad);
        expect(wordsIn(backup.readAsStringSync()), hasLength(100));
      });
    }

    test('a damaged backup beside a sound save is kept as well', () async {
      final first = await open(storage());
      repo.lemmas.take(20).forEach(first.collect);
      await first.flush();
      final bad = backup.readAsStringSync().replaceFirst('"savedAt":', '"savedAt":1');
      final middle = bad.length ~/ 2;
      final broken = bad.replaceRange(middle, middle + 40, '\u0000' * 40);
      backup.writeAsStringSync(broken);
      final store = await open(storage());
      store.collect(repo.lemmas[30]);
      await store.flush();
      expect(everything(), contains(broken));
      // Nobody knows whether a word of his is in it that is not here.
      expect(store.notice.value!.toJson(), {
        'from': 'primary',
        'backupAt': '${public.path}/mufradat-backup-2026-01-01.json',
        'backupUnread': true,
      });
    });

    test('a backup that failed is made up for at the next start', () async {
      public.createSync(recursive: true);
      fallback.createSync(recursive: true);
      mode(public, '555');
      mode(fallback, '555');
      final store = await open(storage());
      repo.lemmas.take(30).forEach(store.collect);
      await store.flush();
      expect(store.backup.value.error, isNotNull);
      expect(store.backup.value.written, isFalse);
      mode(public, '755');

      final next = await open(storage());
      await next.flush();
      expect(wordsIn(backup.readAsStringSync()), hasLength(30));
      expect(next.backup.value.error, isNull);

      // Out of date is as good as missing.
      final old = backup.readAsStringSync();
      now = now.add(const Duration(minutes: 1));
      next.collect(repo.lemmas[40]);
      await next.flush();
      backup.writeAsStringSync(old);
      await (await open(storage())).flush();
      expect(wordsIn(backup.readAsStringSync()), hasLength(31));

      // Up to date: nothing is written.
      final before = backup.lastModifiedSync();
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      await (await open(storage())).flush();
      expect(backup.lastModifiedSync(), before);
    });

    test('of backups in two folders the newest is read', () async {
      final store = await open(storage());
      repo.lemmas.take(10).forEach(store.collect);
      await store.flush();
      store.dispose();
      final old = backup.readAsStringSync();
      mode(public, '555');
      mode(backup, '444');
      now = now.add(const Duration(minutes: 1));
      final later = await open(storage());
      repo.lemmas.skip(10).take(200).forEach(later.collect);
      await later.flush();
      expect(wordsIn(second.readAsStringSync()), hasLength(210));
      mode(public, '755');
      mode(backup, '644');
      // Touched last, but not saved last.
      backup.setLastModifiedSync(DateTime.now().add(const Duration(days: 1)));
      primary.writeAsStringSync('{"app":"mufr');
      File('${primary.path}.bak').writeAsStringSync('nonsense');

      final next = await open(storage());
      expect(next.collectedCount, 210);
      await next.flush();
      expect(wordsIn(backup.readAsStringSync()), hasLength(210));
      expect(everything(), contains(old), reason: 'the store has not looked at that one');
      expect((await open(storage())).collectedCount, 210);
    });

    test('a damaged backup does not hide a sound one in another folder', () async {
      final many = await documentOf(20);
      for (final folder in [public, fallback]) {
        folder.createSync(recursive: true);
      }
      final bad = (await documentOf(30)).substring(0, 2000);
      backup.writeAsStringSync(bad);
      second.writeAsStringSync(many);
      final store = await open(storage());
      expect(store.collectedCount, 20);
      await store.flush();
      expect(everything(), contains(bad));
      expect(wordsIn(backup.readAsStringSync()), hasLength(20));
    });

    test('a backup of an earlier install is told, whatever there is', () async {
      public.createSync(recursive: true);
      backup.writeAsStringSync(await documentOf(210));
      mode(backup, '000');
      // Android has put an old save back.
      primary.writeAsStringSync(await documentOf(10));

      final store = await open(storage());
      expect(store.earlierBackup.value, isNull, reason: 'the start does not wait');
      await store.flush();
      expect(store.earlierBackup.value, backup.path);
      expect(names(public), ['mufradat-backup-2.json', 'mufradat-backup.json']);
      expect((await open(storage())).notice.value, isNull);

      // Until it is dismissed.
      final again = await open(storage());
      await again.flush();
      expect(again.earlierBackup.value, backup.path);
      again.dismissEarlierBackup();
      expect(again.earlierBackup.value, isNull);
      await again.flush();
      final last = await open(storage());
      last.collect(repo.lemmas[300]);
      await last.flush();
      expect(last.earlierBackup.value, isNull);

      // After one more install the newest of the two is told.
      final other = File('${public.path}/mufradat-backup-2.json');
      for (final file in [backup, other]) {
        file.setLastModifiedSync(DateTime(2026));
      }
      mode(other, '000');
      final third = await open(storage());
      await third.flush();
      expect(third.earlierBackup.value, other.path);
    });

    test('importing settles the earlier backup, also one that is found later', () async {
      public.createSync(recursive: true);
      backup.writeAsStringSync('theirs');
      mode(backup, '000');
      final store = await open(storage());
      await store.flush();
      expect(store.earlierBackup.value, backup.path, reason: 'with nothing collected too');
      store.importJson(await documentOf(5));
      expect(store.earlierBackup.value, isNull);
      await store.flush();
      final again = await open(storage());
      await again.flush();
      expect(again.earlierBackup.value, isNull);

      for (final file in documents.listSync()) {
        file.deleteSync();
      }
      final quick = await open(storage());
      quick.importJson(await documentOf(5));
      await quick.flush();
      expect(quick.earlierBackup.value, isNull);
      final next = await open(storage());
      await next.flush();
      expect(next.earlierBackup.value, isNull);
    });

    test('an earlier backup that cannot even be seen shows by its name being taken', () async {
      public.createSync(recursive: true);
      final locked = Directory('${root.path}/locked')..createSync();
      mode(locked, '555');
      // It does not seem to be there, and cannot be written.
      Link(backup.path).createSync('${locked.path}/file');
      Directory('${backup.path}.tmp').createSync();
      expect(backup.existsSync(), isFalse);
      final store = await open(storage());
      store.collect(amana);
      await store.flush();
      expect(store.backup.value.path, '${public.path}/mufradat-backup-2.json');
      expect(store.earlierBackup.value, backup.path);
      mode(locked, '755');
    });

    test('a folder that cannot be written is no earlier install', () async {
      public.createSync(recursive: true);
      mode(public, '555');
      final store = await open(storage());
      store.collect(amana);
      await store.flush();
      expect(store.backup.value.path, second.path);
      expect(store.earlierBackup.value, isNull);
    });

    test('the clock was ahead for a while: the last save is still the last', () async {
      now = DateTime(2027);
      final store = await open(storage());
      repo.lemmas.take(10).forEach(store.collect);
      await store.flush();
      store.dispose();
      now = DateTime(2026, 1, 1, 9);
      final later = await open(storage());
      repo.lemmas.skip(10).take(5).forEach(later.collect);
      await later.flush();
      primary.writeAsStringSync('{"app":"mufr');
      final next = await open(storage());
      expect(next.collectedCount, 15);
      expect(next.notice.value!.from, DataCopy.backup);
    });
  });

  group('documents', () {
    test('a save of the first version still loads', () async {
      // One file with everything, as written before the settings had their own.
      final storage = MemoryStorage(
        '{"app":"mufradat","schema":1,"savedAt":1700000000000,"words":{'
        '"آمَنَ|أمن":{"s":"l","r":1,"f":0,"m":1,"n":"to believe","src":[2003002],'
        '"a":1600000000000,"u":1650000000000,"b":3,"d":1660000000000,"rv":4,"lp":1,"lr":1640000000000},'
        '"كِتاب|كتب":{"s":"r","r":1,"f":0,"m":1,"src":[],"a":1,"u":2,"b":0,"d":0,"rv":0,"lp":0,"lr":0}},'
        '"rootNotes":{"أمن":"safety"},"familyNotes":{"4":"to cause"},'
        '"settings":{"theme":"dark","arabicScale":1.2,"showTranslation":false,"showGloss":true,'
        '"selfTest":false,"collectOnTap":false,"sessionLength":10,"lastSurah":2,"lastAyah":255},'
        '"lastSession":{"w":9,"r":7,"ro":9,"f":3,"fo":6,"m":8,"mo":9,"at":1}}',
      );
      final saved = await SavedData.read(storage);
      expect(saved.lastSurah, 2);
      final store = await open(storage);
      expect(store.notice.value, isNull);
      final e = store.entryOf(amana)!;
      expect((e.root, e.family, e.meaning, e.note), (true, false, true, 'to believe'));
      expect((e.sched.box, e.sched.reviews, e.sched.lapses), (3, 4, 1));
      expect(e.sources, [const WordLoc(2, 3, 2)]);
      expect(store.markOf(kitab).remembered, isTrue);
      expect(store.rootNote(repo.rootOf(amana)!), 'safety');
      expect(store.familyNote(4), 'to cause');
      expect(store.lastSession!.familyOf, 6);
      expect(
        store.settings.value,
        const Settings(
          theme: AppTheme.dark, arabicScale: 1.2, showTranslation: false, showGloss: true,
          selfTest: false, collectOnTap: false, sessionLength: 10, lastSurah: 2, lastAyah: 255),
      );
      expect((await open(MemoryStorage(store.exportJson()))).collectedCount, 2);
    });

    test('it is empty only while there is nothing of his in it', () async {
      final store = await open(MemoryStorage());
      expect(store.isEmpty, isTrue);
      store.updateSettings((s) => s.copyWith(showGloss: true));
      expect(store.isEmpty, isTrue, reason: 'settings are not his work');
      store.collect(amana);
      expect(store.isEmpty, isFalse);
      store.restore(amana, null);
      expect(store.isEmpty, isTrue);
      store.setRootNote(repo.rootOf(amana)!, 'safety');
      expect(store.isEmpty, isFalse);

      // Nothing to show, but the file has more than this version can read.
      for (final (words, what) in [
        ({'لا|ءءء': {'addedAt': '2026-01-01T00:00:00Z'}}, 'a word this version does not know'),
        ({amana.key: 'broken'}, 'a damaged record'),
      ]) {
        final doc = decode(MemoryStorage(store.exportJson()).data);
        doc
          ..['words'] = words
          ..remove('rootNotes');
        final other = await open(MemoryStorage(jsonEncode(doc)));
        expect(other.collectedCount, 0, reason: what);
        expect(other.isEmpty, isFalse, reason: what);
      }
    });

    test('one damaged record does not cost the others', () async {
      final storage = MemoryStorage();
      final first = await open(storage);
      [amana, mumin, kitab].forEach(first.collect);
      first
        ..setRootNote(repo.rootOf(amana)!, 'safety')
        ..setFamilyNote(4, 'to cause');
      await first.flush();
      final doc = decode(storage.data);
      (doc['words'] as Map)[mumin.key] = 'broken';
      (doc['rootNotes'] as Map)['كتب'] = 7;
      doc['settings'] = {'lastSurah': 'two', 'showGloss': true};
      storage.data = jsonEncode(doc);

      final store = await open(storage);
      expect(store.entries.map((e) => e.lemma), unorderedEquals([amana, kitab]));
      expect(store.rootNote(repo.rootOf(amana)!), 'safety');
      expect(store.familyNote(4), 'to cause');
      expect(store.settings.value.showGloss, isTrue);
      expect(store.settings.value.lastSurah, 1);
      expect((store.notice.value!.from, store.notice.value!.records), (DataCopy.primary, 2));
      expect(storage.data, contains('broken'), reason: 'nothing is written before a flush');

      // What could not be read stays in every copy, and is reported once.
      store.dismissNotice();
      await store.flush();
      for (final text in [storage.data, storage.backup, store.exportJson()]) {
        expect(decode(text)['unreadable'], {
          'words': {mumin.key: 'broken'},
          'rootNotes': {'كتب': 7},
        });
      }
      final again = await open(storage);
      expect(again.notice.value, isNull);
      expect(again.collectedCount, 2);
      expect(again.exportJson(), contains('broken'));
    });

    test('a reading place that does not exist', () async {
      Future<Settings> read(int surah, int ayah) async => (await open(MemoryStorage()
            ..settings = jsonEncode({'settings': {'lastSurah': surah, 'lastAyah': ayah}})))
          .settings
          .value;
      expect((await read(1, 40)).lastAyah, 7);
      expect((await read(0, 3)).lastSurah, 1);
      final far = await read(400, 3);
      expect((far.lastSurah, far.lastAyah), (114, 1));
    });

    test('the saved document says the same as an exported one', () async {
      final storage = MemoryStorage();
      final store = await open(storage);
      await store.flush();
      store.updateSettings((s) => s.copyWith(showGloss: true));
      expect(store.importJson('{"app":"mufradat","words":{"no|word":{"n":"\\"quoted\\""}}}'), 1);
      await store.flush();
      expect(decode(storage.data), decode(store.exportJson()));
      store
        ..collect(amana, at: const WordLoc(2, 3, 2))
        ..setNote(amana, 'a "quoted" note\nin two lines')
        ..setFamilyNote(4, 'to cause')
        ..collect(kitab);
      await store.flush();
      expect(decode(storage.data), decode(store.exportJson()));
      store.setFlag(amana, Flag.root, true);
      store.remove(kitab);
      await store.flush();
      expect(decode(storage.data), decode(store.exportJson()));
      expect(decode(storage.backup), decode(store.exportJson()));
    });

    test('the Arabic font is saved, and is Madinah where nothing sound is', () async {
      final storage = MemoryStorage();
      final store = await open(storage);
      expect(store.settings.value.arabicFont, ArabicFont.madinah);
      store.updateSettings((s) => s.copyWith(arabicFont: ArabicFont.amiri));
      expect(store.settings.value, isNot(const Settings()));
      expect(store.settings.value.copyWith(lastAyah: 3).arabicFont, ArabicFont.amiri);
      await store.flush();
      expect(jsonDecode(storage.settings!)['settings']['arabicFont'], 'amiri');
      expect((await open(storage)).settings.value, store.settings.value);
      // A backup brings it along.
      final other = await open(MemoryStorage());
      other.importJson(store.exportJson(), merge: false);
      expect(other.settings.value.arabicFont, ArabicFont.amiri);

      for (final saved in [<String, Object?>{}, {'arabicFont': 'naskh'}, {'arabicFont': 7}]) {
        final read = await open(MemoryStorage()..settings = jsonEncode({'settings': saved}));
        expect(read.settings.value, const Settings(), reason: '$saved');
      }
    });

    test('settings and the reading place rewrite nothing but themselves', () async {
      final storage = _Recorder();
      final store = await open(storage);
      store.collect(amana);
      await store.flush();
      expect(storage.log, ['words', 'backup']);
      storage.log.clear();

      store.updateSettings((s) => s.copyWith(lastSurah: 2, lastAyah: 40));
      await store.flush();
      expect(storage.log, ['settings']);
      expect(storage.settings!.length, lessThan(400));
      store.updateSettings((s) => s.copyWith(lastAyah: 40));
      await store.flush();
      expect(storage.log, ['settings'], reason: 'nothing changed');
      final again = await open(storage);
      expect((again.settings.value.lastSurah, again.settings.value.lastAyah), (2, 40));
    });

    test('an import that fails changes nothing', () async {
      final store = await open(MemoryStorage());
      store
        ..collect(amana)
        ..updateSettings((s) => s.copyWith(showGloss: true));
      final before = store.exportJson();
      for (final text in [
        '{"app":"mufradat","words":{"${kitab.key}":{},"${mumin.key}":3}}',
        '{"app":"mufradat","words":{},"rootNotes":{"أمن":1}}',
        '{"app":"mufradat","words":3}',
      ]) {
        for (final merge in [true, false]) {
          expect(() => store.importJson(text, merge: merge), throwsFormatException);
          expect(store.exportJson(), before);
        }
      }
    });

    test('an import answers the notice that nothing could be read', () async {
      final storage = MemoryStorage('{"app":"mufr');
      final store = await open(storage);
      expect(store.notice.value!.from, isNull);
      store.importJson('{"app":"mufradat","words":{}}');
      expect(store.notice.value, isNotNull, reason: 'there was nothing in it');
      store.importJson(await documentOf(5));
      await store.flush();
      expect(store.notice.value, isNull);
      expect((await open(storage)).notice.value, isNull);

      // Words that came from an older copy may still lack the last ones.
      storage.data = '{"app":"mufr';
      final restored = await open(storage);
      restored.importJson(await documentOf(5));
      expect(restored.notice.value, isNotNull);
    });

    test('merging keeps both notes where they differ', () async {
      final rootA = repo.rootOf(amana)!;
      final rootK = repo.rootOf(kitab)!;
      final phone = await open(MemoryStorage());
      phone
        ..setRootNote(rootA, 'safety')
        ..setRootNote(rootK, 'to write')
        ..setFamilyNote(4, 'to cause');
      now = now.add(const Duration(hours: 1));
      final tablet = await open(MemoryStorage());
      tablet
        ..setRootNote(rootA, 'trust, being free from fear')
        ..setRootNote(rootK, 'to write')
        ..setFamilyNote(4, 'to cause, to make');
      final file = tablet.exportJson();

      phone.importJson(file);
      expect(phone.rootNote(rootA), 'trust, being free from fear\n\nsafety', reason: 'newer first');
      expect(phone.rootNote(rootK), 'to write');
      expect(phone.familyNote(4), 'to cause, to make');
      phone.importJson(file);
      expect(phone.rootNote(rootA), 'trust, being free from fear\n\nsafety', reason: 'only once');

      tablet.importJson(phone.exportJson());
      expect(tablet.rootNote(rootA), phone.rootNote(rootA));

      // A file that is older than what is here comes second.
      now = now.add(const Duration(hours: 1));
      final desk = await open(MemoryStorage());
      desk.setRootNote(rootA, 'peace');
      desk.importJson(file);
      expect(desk.rootNote(rootA), 'peace\n\ntrust, being free from fear');
    });
  });

  group('writing', () {
    test('writes never overlap, and the last state wins', () async {
      final storage = _Recorder()..slow = true;
      final store = await open(storage);
      store.collect(amana);
      final first = store.flush(); // "inactive"
      await Future<void>.delayed(const Duration(milliseconds: 1));
      expect(storage.running, 1);
      store.setNote(amana, 'stored as the app goes away');
      final second = store.flush(); // "hidden"
      final third = store.flush(); // "paused"
      await Future.wait([first, second, third]);
      expect(storage.mostAtOnce, 1);
      expect(storage.running, 0);
      expect(storage.data, contains('stored as the app goes away'));
      expect(storage.backup, contains('stored as the app goes away'));
    });

    test('a flush waits for the write that is running', () async {
      final storage = _Recorder()..slow = true;
      final store = await open(storage);
      store.collect(amana);
      unawaited(store.flush());
      await store.flush();
      expect(storage.running, 0);
      expect(storage.data, isNotNull);
      expect(storage.backup, isNotNull);
    });

    testWidgets('two changes, then the app goes away', (tester) async {
      final storage = _Recorder();
      final store = await open(storage, autosave: true);
      await tester.pumpWidget(SaveOnPause(store: store, child: const SizedBox()));
      store.collect(amana);
      await tester.pump(const Duration(milliseconds: 200));
      store.collect(kitab);
      store.updateSettings((s) => s.copyWith(lastSurah: 2));
      expect(storage.log, isEmpty);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      expect(storage.log, ['words', 'settings', 'backup']);
      expect(wordsIn(storage.data), {amana.key, kitab.key});
      expect(wordsIn(storage.backup), {amana.key, kitab.key});
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump(const Duration(minutes: 5));
      expect(storage.log, hasLength(3), reason: 'nothing is left to write');
    });

    testWidgets('saves by itself: words soon, the backup later', (tester) async {
      final storage = _Recorder();
      final store = await open(storage, autosave: true);
      // More than are encoded in one go.
      repo.lemmas.take(250).forEach(store.collect);
      store.updateSettings((s) => s.copyWith(lastSurah: 2));
      await tester.pump(const Duration(seconds: 1));
      expect(storage.log, ['settings']);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(Duration.zero);
      await tester.pump(Duration.zero);
      expect(storage.log, ['settings', 'words']);
      expect(wordsIn(storage.data), hasLength(250));
      await tester.pump(const Duration(seconds: 30));
      expect(storage.log, ['settings', 'words', 'backup']);
      store.dispose();
    });

    testWidgets('a failed save is reported and tried again', (tester) async {
      final storage = _Recorder()..broken = true;
      final store = await open(storage, autosave: true);
      store.collect(amana);
      await tester.pump(const Duration(seconds: 2));
      expect(store.saveFailed.value, isTrue);
      expect(storage.data, isNull);
      await tester.pump(const Duration(seconds: 15));
      expect(store.saveFailed.value, isTrue);

      // The settings can be saved; that does not make the words safe.
      storage.broken = false;
      storage.brokenWords = true;
      store.updateSettings((s) => s.copyWith(lastSurah: 2));
      await tester.pump(const Duration(seconds: 1));
      expect(storage.settings, isNotNull);
      expect(store.saveFailed.value, isTrue);

      storage.brokenWords = false;
      await tester.pump(const Duration(seconds: 15));
      expect(store.saveFailed.value, isFalse);
      expect(wordsIn(storage.data), {amana.key});
      await tester.pump(const Duration(seconds: 30));
      storage.log.clear();
      await tester.pump(const Duration(minutes: 5));
      expect(storage.log, isEmpty, reason: 'no retry goes on');
    });

    test('trying again saves and backs up', () async {
      final storage = _Recorder()..broken = true;
      final store = await open(storage);
      store.collect(amana);
      await store.flush();
      expect(store.saveFailed.value, isTrue);
      expect(store.backup.value.error, isNotNull);
      storage.broken = false;
      await store.backupNow();
      expect(store.saveFailed.value, isFalse);
      expect(store.backup.value.error, isNull);
      expect(wordsIn(storage.data), {amana.key});
      expect(wordsIn(storage.backup), {amana.key});
    });

    test('a fuller backup that cannot be moved is not overwritten', () async {
      final many = await documentOf(50);
      final storage = _Recorder()
        ..data = await documentOf(1)
        ..backup = many
        ..stuck = true;
      final store = await open(storage);
      store.collect(kitab);
      await store.flush();
      expect(storage.backup, many);
      expect(store.backup.value.error, isNotNull);
      expect(wordsIn(storage.data), hasLength(2));
    });

    test('the start does not wait for the backup location', () async {
      final storage = _Recorder()..location = Completer();
      final store = await open(storage).timeout(const Duration(seconds: 1));
      expect(store.backup.value.path, isNull);
      storage.location!.complete('/somewhere');
      await pumpEventQueue();
      expect(store.backup.value.path, '/somewhere');
    });
  });

  group('a shared folder that is slow or never answers', () {
    /// [count] saved words with a backup of the same.
    Future<_Shared> saved(int count) async {
      final text = await documentOf(count);
      return _Shared()
        ..data = text
        ..backup = text;
    }

    /// Six words, the last of which reached only the backup, as did [also] more.
    Future<_Shared> ahead({int also = 0}) async {
      final storage = _Shared();
      final store = await open(storage);
      repo.lemmas.take(5).forEach(store.collect);
      await store.flush();
      now = now.add(const Duration(minutes: 1));
      storage.brokenWords = true;
      store.collect(repo.lemmas[7]);
      repo.lemmas.skip(12).take(also).forEach(store.collect);
      await store.flush();
      storage
        ..brokenWords = false
        ..log.clear();
      now = now.add(const Duration(minutes: 1));
      expect(wordsIn(storage.data), hasLength(5));
      expect(wordsIn(storage.backup), hasLength(6 + also));
      return storage;
    }

    const slow = 'The backup folder does not answer. Use Export to save a copy.';

    for (final (what, set, error) in <(String, void Function(_Shared), String?)>[
      ('writing the backup', (s) => s.stuckFor('backup'), slow),
      ('the first look at the backup', (s) => s.stuckFor('read'), slow),
      ('the second read of the backup', (s) => s.takes['read'] = [Duration.zero, null], slow),
      (
        'setting the backup aside',
        (s) => s
          ..backup = 'nonsense'
          ..stuckFor('aside'),
        slow,
      ),
      // Nothing depends on this one.
      ('the search for an earlier backup', (s) => s.stuckFor('earlier'), null),
    ]) {
      testWidgets('$what never comes back: the words are saved, and he is told', (tester) async {
        final storage = await saved(3);
        set(storage);
        final before = storage.backup;
        final store = await open(storage, autosave: true);
        await tester.pump(const Duration(seconds: 10));
        store.collect(repo.lemmas[10]);
        await tester.pump(const Duration(minutes: 2));
        expect(wordsIn(storage.data), hasLength(4));
        expect(store.backup.value.error, error);
        store.collect(repo.lemmas[11]);
        await tester.pump(const Duration(minutes: 2));
        expect(wordsIn(storage.data), hasLength(5));

        // The app goes away, he tries again, and he imports a file.
        store.updateSettings((s) => s.copyWith(lastSurah: 2));
        var done = 0;
        unawaited(store.flush().then((_) => done++));
        unawaited(store.backupNow().then((_) => done++));
        await tester.pump(const Duration(seconds: 4));
        expect(done, 2);
        expect(storage.settings, contains('"lastSurah":2'));
        final file = await documentOf(8);
        unawaited(applyBackup(store, PickedBackup(file, 8)).then((_) => done++));
        await tester.pump(const Duration(seconds: 4));
        expect(done, 3);
        expect(wordsIn(storage.data), hasLength(10));
        expect(store.saveFailed.value, isFalse);
        expect(store.backup.value.error, error);
        expect(storage.mostInFolder, lessThanOrEqualTo(1));
        if (error != null) {
          expect(storage.backup, before);
        } else {
          expect(wordsIn(storage.backup), hasLength(10));
        }
        store.dispose();
      });
    }

    testWidgets('a slow write of the backup ends before the next one begins', (tester) async {
      final storage = await saved(3);
      storage.takes['backup'] = [const Duration(seconds: 60)];
      final store = await open(storage, autosave: true);
      store.collect(repo.lemmas[10]);
      await tester.pump(const Duration(seconds: 35));
      expect(store.backup.value.error, isNull);
      store.collect(repo.lemmas[11]);
      await tester.pump(const Duration(seconds: 20));
      expect(store.backup.value.error, slow);
      expect(wordsIn(storage.data), hasLength(5));
      unawaited(store.backupNow());
      await tester.pump(const Duration(minutes: 5));
      expect(wordsIn(storage.backup), hasLength(5));
      expect(store.backup.value.error, isNull);
      expect(storage.mostInFolder, 1);
      store.dispose();
    });

    testWidgets('a slow look at a backup that is complete changes nothing', (tester) async {
      for (final seconds in [4, 15]) {
        final storage = await saved(5);
        storage.takes['read'] = [Duration(seconds: seconds), Duration(seconds: seconds)];
        final store = await open(storage, autosave: true);
        store.collect(repo.lemmas[9]);
        await tester.pump(const Duration(seconds: 5));
        expect(wordsIn(storage.data), hasLength(6), reason: 'the words do not wait longer');
        await tester.pump(const Duration(minutes: 2));
        expect(storage.kept, isEmpty);
        expect(store.notice.value, isNull);
        expect(store.backup.value.error, isNull);
        expect(wordsIn(storage.backup), hasLength(6));
        store.dispose();
      }
    });

    testWidgets('a slow look still brings in what only the backup has', (tester) async {
      for (final seconds in [4, 15]) {
        now = DateTime(2026, 1, 1, 9);
        final storage = await ahead();
        storage.takes['read'] = [Duration(seconds: seconds), Duration(seconds: seconds)];
        final store = await open(storage, autosave: true);
        store
          ..collect(repo.lemmas[20])
          ..remove(repo.lemmas[2]);
        await tester.pump(const Duration(minutes: 2));
        expect(store.entries.map((e) => e.lemma),
            unorderedEquals([for (final i in [0, 1, 3, 4, 7, 20]) repo.lemmas[i]]));
        expect(wordsIn(storage.data), hasLength(6));
        expect(wordsIn(storage.backup), hasLength(6));
        expect(storage.kept, isEmpty);
        expect(store.notice.value, isNull);
        store.dispose();
      }
    });

    testWidgets('the save is lost and the clock was set back: no later save is taken for it',
        (tester) async {
      final storage = _Shared();
      var store = await open(storage);
      store.collect(repo.lemmas[0]);
      await store.flush();
      now = now.subtract(const Duration(hours: 1));
      store.collect(repo.lemmas[1]);
      await store.flush();
      // Only the backup gets this one: it follows the save that will be lost.
      storage.brokenWords = true;
      store.collect(repo.lemmas[2]);
      await store.flush();
      storage
        ..brokenWords = false
        ..data = storage.data!.substring(0, 20)
        ..stuckFor('read');
      final opening = open(storage, autosave: true);
      await tester.pump(const Duration(seconds: 13));
      store = await opening;
      expect(store.entries, hasLength(1));
      repo.lemmas.skip(10).take(3).forEach(store.collect);
      await tester.pump(const Duration(seconds: 10));
      expect(wordsIn(storage.data), hasLength(4));
      store.dispose();
      storage.takes.clear();
      store = await open(storage, autosave: true);
      await tester.pump(const Duration(minutes: 2));
      expect(store.entries.map((e) => e.lemma),
          unorderedEquals([for (final i in [0, 1, 2, 10, 11, 12]) repo.lemmas[i]]));
      expect(storage.kept.keys, everyElement(contains('damaged')));
      store.dispose();
    });

    testWidgets('words taken from the backup and words removed: the backup has no more',
        (tester) async {
      final storage = await ahead(also: 4);
      storage.takes['read'] = [const Duration(seconds: 3)];
      final store = await open(storage, autosave: true);
      for (var i = 0; i < 4; i++) {
        store.remove(repo.lemmas[i]);
      }
      await tester.pump(const Duration(minutes: 2));
      expect(store.entries, hasLength(6));
      expect(storage.kept, isEmpty);
      expect(store.notice.value, isNull);
      expect(wordsIn(storage.backup), hasLength(6));
      store.dispose();
    });

    testWidgets('a slow look at a newer backup of unknown origin: he is told', (tester) async {
      final storage = await saved(5);
      now = now.add(const Duration(minutes: 1));
      final newer = storage.backup = await documentOf(8);
      storage.takes['read'] = [const Duration(seconds: 4)];
      final store = await open(storage, autosave: true);
      store.collect(repo.lemmas[20]);
      await tester.pump(const Duration(minutes: 2));
      expect(storage.kept, {'mufradat-backup-2026-01-01.json': newer});
      expect(store.notice.value!.toJson(),
          {'from': 'primary', 'backupAt': 'mufradat-backup-2026-01-01.json'});
      store.dispose();
    });

    /// A run in which the backup cannot be seen, with [change] made in it.
    Future<void> blind(
      WidgetTester tester,
      _Shared storage,
      void Function(UserStore store) change,
    ) async {
      now = now.add(const Duration(minutes: 1));
      storage.stuckFor('read');
      final store = await open(storage, autosave: true);
      change(store);
      await tester.pump(const Duration(seconds: 10));
      store.dispose();
      storage.takes.clear();
      now = now.add(const Duration(minutes: 1));
    }

    testWidgets('a folder that never answers does not make the save grow for ever',
        (tester) async {
      final storage = await ahead();
      for (var i = 0; i < 40; i++) {
        await blind(tester, storage, (store) => store.collect(repo.lemmas[10 + i]));
      }
      final document = jsonDecode(storage.data!) as Map<String, dynamic>;
      expect(document['words'], hasLength(45));
      expect(document['unseen'], hasLength(30));
      final store = await open(storage, autosave: true);
      await tester.pump(const Duration(minutes: 2));
      expect(store.entries, hasLength(46), reason: 'also the one only the backup had');
      expect(wordsIn(storage.backup), hasLength(46));
      store.collect(repo.lemmas[60]);
      await tester.pump(const Duration(minutes: 2));
      expect(jsonDecode(storage.data!), isNot(contains('unseen')));
      expect(storage.kept, isEmpty);
      expect(store.notice.value, isNull);
      store.dispose();
    });

    testWidgets('put together, then everything replaced, and nothing could be saved',
        (tester) async {
      final storage = await ahead();
      await blind(tester, storage, (store) => store.collect(repo.lemmas[20]));
      storage.brokenWords = true;
      final store = await open(storage, autosave: true);
      await tester.pump(const Duration(seconds: 5));
      expect(store.entries, hasLength(7));
      store.importJson(await documentOf(1), merge: false);
      await tester.pump(const Duration(minutes: 1));
      // The save has six words and does not know the seventh.
      expect(wordsIn(storage.data), hasLength(6));
      expect(wordsIn(storage.kept.values.single), contains(repo.lemmas[7].key));
      expect(store.notice.value!.backupAt, storage.kept.keys.single);
      store.dispose();
    });

    testWidgets('everything replaced before the backup was seen: the next start puts nothing back',
        (tester) async {
      final storage = await ahead();
      final file = await documentOf(1);
      await blind(tester, storage, (store) => store.importJson(file, merge: false));
      final newer = storage.backup;
      final store = await open(storage, autosave: true);
      await tester.pump(const Duration(minutes: 2));
      expect(store.entries.single.lemma, repo.lemmas[0]);
      expect(storage.kept.values, [newer]);
      expect(store.notice.value!.backupAt, storage.kept.keys.single);
      store.dispose();
    });

    testWidgets('the backup is imported by hand before it answers: it has no more',
        (tester) async {
      final storage = await saved(5);
      now = now.add(const Duration(minutes: 1));
      final newer = storage.backup = await documentOf(8);
      storage.takes['read'] = [const Duration(seconds: 6)];
      final store = await open(storage, autosave: true);
      await tester.pump(const Duration(seconds: 2));
      store.importJson(newer);
      await tester.pump(const Duration(minutes: 2));
      expect(store.entries, hasLength(8));
      expect(store.notice.value, isNull);
      expect(storage.kept, isEmpty);
      store.dispose();
    });

    testWidgets('killed before a slow look has ended: later starts put both together',
        (tester) async {
      final storage = await ahead();
      final root = repo.rootOf(amana)!;
      // What only the backup has: a word (7), a removal, and notes.
      await tester.runAsync(() async {
        final store = await open(storage);
        store
          ..setNote(repo.lemmas[3], 'old')
          ..setRootNote(root, 'old')
          ..setFamilyNote(4, 'old');
        await store.flush();
        now = now.add(const Duration(minutes: 1));
        storage.brokenWords = true;
        store
          ..remove(repo.lemmas[2])
          ..setNote(repo.lemmas[3], 'only in the backup')
          ..setRootNote(root, 'safety')
          ..setFamilyNote(4, 'to cause');
        await store.flush();
        storage.brokenWords = false;
      });
      final had = decode(storage.data)['words'] as Map;
      expect(had, contains(repo.lemmas[2].key));

      await blind(tester, storage, (store) {
        store
          ..collect(repo.lemmas[20])
          ..remove(repo.lemmas[1])
          ..setFamilyNote(3, 'mine');
      });
      await blind(tester, storage, (store) {
        final undone = store.entryOf(repo.lemmas[0]);
        store
          ..collect(repo.lemmas[21])
          ..remove(repo.lemmas[0])
          ..restore(repo.lemmas[0], undone)
          ..setRootNote(repo.rootOf(kitab)!, 'mine')
          ..remove(repo.lemmas[20]);
      });
      expect(decode(storage.data)['unseen'], hasLength(2));

      final next = await open(storage, autosave: true);
      await tester.pump(const Duration(minutes: 2));
      expect(next.entries.map((e) => e.lemma),
          unorderedEquals([for (final i in [0, 3, 4, 7, 21]) repo.lemmas[i]]));
      expect(next.entryOf(repo.lemmas[3])!.note, 'only in the backup');
      expect(next.rootNote(root), 'safety');
      expect(next.rootNote(repo.rootOf(kitab)!), 'mine');
      expect((next.familyNote(3), next.familyNote(4)), ('mine', 'to cause'));
      expect(next.notice.value, isNull, reason: 'nothing is missing');
      expect(storage.kept, isEmpty);
      expect(decode(storage.data), isNot(contains('unseen')));
      next.dispose();
    });

    testWidgets('killed before a slow look at a backup of unknown origin: he is told, once',
        (tester) async {
      final storage = await saved(5);
      now = now.add(const Duration(minutes: 1));
      final newer = storage.backup = await documentOf(8);
      for (final n in [20, 21]) {
        await blind(tester, storage, (store) => store.collect(repo.lemmas[n]));
      }
      final next = await open(storage, autosave: true);
      await tester.pump(const Duration(minutes: 2));
      expect(next.collectedCount, 7);
      expect(storage.kept.values, [newer]);
      expect(next.notice.value!.backupAt, isNotNull);
      next.dismissNotice();
      next.collect(repo.lemmas[22]);
      await tester.pump(const Duration(minutes: 2));
      next.dispose();
      final last = await open(storage, autosave: true);
      await tester.pump(const Duration(minutes: 2));
      expect(last.notice.value, isNull, reason: 'once');
      expect(storage.kept, hasLength(1));
      last.dispose();
    });

    testWidgets('seen, and killed before it is set aside: it is still news', (tester) async {
      final storage = await saved(5);
      now = now.add(const Duration(minutes: 1));
      final newer = storage.backup = await documentOf(8);
      now = now.add(const Duration(minutes: 1));
      final store = await open(storage, autosave: true);
      store.collect(repo.lemmas[20]);
      await tester.pump(const Duration(seconds: 5));
      expect(wordsIn(storage.data), hasLength(6));
      store.dispose();
      now = now.add(const Duration(minutes: 1));
      final next = await open(storage, autosave: true);
      await tester.pump(const Duration(minutes: 2));
      expect(storage.kept.values, [newer]);
      expect(next.notice.value!.backupAt, isNotNull);
      next.dispose();
    });

    testWidgets('a removal that only the backup has outlives a start that did not see it',
        (tester) async {
      final storage = await saved(5);
      await tester.runAsync(() async {
        final store = await open(storage);
        now = now.add(const Duration(minutes: 1));
        storage.brokenWords = true;
        store.remove(repo.lemmas[2]);
        await store.flush();
        storage.brokenWords = false;
      });
      expect(wordsIn(storage.data), hasLength(5));
      expect(wordsIn(storage.backup), hasLength(4));
      await blind(tester, storage, (store) => store.collect(repo.lemmas[20]));
      final next = await open(storage, autosave: true);
      await tester.pump(const Duration(minutes: 1));
      expect(next.entryOf(repo.lemmas[2]), isNull, reason: 'he removed it');
      expect(next.collectedCount, 5);
      expect(next.notice.value, isNull);
      next.dispose();
    });

    testWidgets('a word removed while the folder is slow is no news in a sound backup',
        (tester) async {
      final storage = await saved(5);
      // The folder is slow. A word is collected at once, and all ends well.
      storage.takes['read'] = [const Duration(seconds: 4)];
      now = now.add(const Duration(minutes: 1));
      final first = await open(storage, autosave: true);
      first.collect(repo.lemmas[10]);
      await tester.pump(const Duration(minutes: 1));
      first.dispose();
      expect(wordsIn(storage.backup), hasLength(6));
      expect(decode(storage.data), contains('unseen'));
      await blind(tester, storage, (store) => store.remove(repo.lemmas[2]));
      final next = await open(storage, autosave: true);
      await tester.pump(const Duration(minutes: 1));
      expect(next.collectedCount, 5);
      expect(next.notice.value, isNull);
      expect(storage.kept, isEmpty);
      expect(wordsIn(storage.backup), hasLength(5));
      next.dispose();
    });

    testWidgets('nor in one of 1.0.0+2, which is dated a moment later', (tester) async {
      final storage = await saved(5);
      final at = decode(storage.data)['savedAt'] as int;
      storage.backup = storage.data!.replaceFirst('$at', '${at + 3}');
      await blind(tester, storage, (store) => store.remove(repo.lemmas[2]));
      final next = await open(storage, autosave: true);
      await tester.pump(const Duration(minutes: 1));
      expect(next.collectedCount, 4);
      expect(next.notice.value, isNull);
      expect(storage.kept, isEmpty);
      next.dispose();
    });

    testWidgets('what a save says of the past is unreadable: the backup is not dropped',
        (tester) async {
      for (final past in ['[7]', '[{"savedAt":1,"words":{"${amana.key}":3}}]', '"x"']) {
        final storage = await saved(5);
        now = now.add(const Duration(minutes: 1));
        final newer = storage.backup = await documentOf(8);
        await blind(tester, storage, (store) => store.collect(repo.lemmas[20]));
        final document = decode(storage.data)..['unseen'] = jsonDecode(past);
        storage.data = jsonEncode(document);
        final next = await open(storage, autosave: true);
        await tester.pump(const Duration(minutes: 1));
        expect(next.collectedCount, 6);
        expect(storage.kept.values, [newer], reason: past);
        expect(next.notice.value!.backupAt, isNotNull);
        next.dispose();
      }
    });

    testWidgets('killed just after the backup was moved: the next start tells him',
        (tester) async {
      final storage = await saved(5);
      now = now.add(const Duration(minutes: 1));
      final newer = storage.backup = await documentOf(8);
      // It is moved, and the call never returns.
      storage
        ..stuckFor('aside')
        ..first.add('aside');
      final store = await open(storage, autosave: true);
      await tester.pump(const Duration(minutes: 1));
      expect(storage.kept.values, [newer]);
      expect(store.notice.value, isNull);
      store.dispose();

      // The first start after that cannot find out, and the next one can.
      storage
        ..takes.clear()
        ..stuckFor('there');
      final blind = await open(storage, autosave: true);
      await tester.pump(const Duration(minutes: 1));
      expect(blind.notice.value, isNull);
      expect(wordsIn(storage.backup), hasLength(5), reason: 'the backup does not wait for it');
      blind.dispose();
      storage.takes.clear();
      final next = await open(storage, autosave: true);
      await tester.pump(const Duration(seconds: 2));
      expect(next.notice.value!.toJson(),
          {'from': 'primary', 'backupAt': 'mufradat-backup-2026-01-01.json'});
      next.dismissNotice();
      await tester.pump(const Duration(minutes: 1));
      next.dispose();
      final last = await open(storage, autosave: true);
      await tester.pump(const Duration(minutes: 1));
      expect(last.notice.value, isNull, reason: 'once');
      last.dispose();
    });

    testWidgets('killed just before the backup is moved: nothing is said until it is',
        (tester) async {
      final storage = await saved(5);
      now = now.add(const Duration(minutes: 1));
      final newer = storage.backup = await documentOf(8);
      storage.stuckFor('aside');
      final store = await open(storage, autosave: true);
      await tester.pump(const Duration(minutes: 1));
      expect(jsonDecode(storage.settings!), contains('moving'));
      store.dispose();

      storage.takes.clear();
      now = now.add(const Duration(days: 1));
      final next = await open(storage, autosave: true);
      await tester.pump(const Duration(seconds: 10));
      expect(next.notice.value, isNull);
      expect(jsonDecode(storage.settings!), isNot(contains('moving')));
      expect(storage.kept, isEmpty);
      await tester.pump(const Duration(minutes: 1));
      expect(storage.kept, {'mufradat-backup-2026-01-02.json': newer});
      expect(next.notice.value!.backupAt, 'mufradat-backup-2026-01-02.json');
      next.dispose();
    });

    testWidgets('a second backup is not moved before the first move is known',
        (tester) async {
      final storage = await saved(5);
      now = now.add(const Duration(minutes: 1));
      final first = storage.backup = await documentOf(8);
      storage
        ..stuckFor('aside')
        ..first.add('aside');
      final store = await open(storage, autosave: true);
      await tester.pump(const Duration(minutes: 1));
      expect(storage.kept.values, [first]);
      store.dispose();

      now = now.add(const Duration(minutes: 1));
      final second = storage.backup = await documentOf(9);
      storage
        ..takes.clear()
        ..stuckFor('there');
      final blind = await open(storage, autosave: true);
      await tester.pump(const Duration(minutes: 1));
      expect(storage.backup, second);
      expect(blind.backup.value.error, isNotNull);
      blind.dispose();

      storage.takes.clear();
      final next = await open(storage, autosave: true);
      await tester.pump(const Duration(seconds: 2));
      expect(next.notice.value!.backupAt, 'mufradat-backup-2026-01-01.json');
      await tester.pump(const Duration(minutes: 1));
      expect(storage.kept.values, [first, second]);
      next.dispose();
    });

    test('moved, although the call says it failed: he is told all the same', () async {
      final storage = await saved(5);
      now = now.add(const Duration(minutes: 1));
      storage
        ..backup = await documentOf(8)
        ..failsAfter = true;
      final store = await open(storage);
      await store.flush();
      expect(storage.kept, hasLength(1));
      expect(store.notice.value, isNull);
      expect(store.backup.value.error, isNotNull);
      storage.failsAfter = false;
      await store.flush();
      expect(store.notice.value!.backupAt, storage.kept.keys.single);
      expect(wordsIn(storage.backup), hasLength(5));
    });

    testWidgets('everything replaced: a backup that comes late brings nothing back',
        (tester) async {
      final file = await documentOf(1);
      final late = await documentOf(6);
      now = now.add(const Duration(minutes: 1));
      for (final killed in [false, true]) {
        final storage = _Shared()
          ..backup = late
          ..takes['read'] = [null, if (killed) null else const Duration(seconds: 9)];
        UserStore? opened;
        unawaited(open(storage, autosave: true).then((s) => opened = s));
        await tester.pump(const Duration(seconds: 13));
        var store = opened!;
        expect(store.collectedCount, 0);
        store.importJson(file, merge: false);
        await tester.pump(const Duration(seconds: 15));
        if (killed) {
          store.dispose();
          storage.takes.clear();
          now = now.add(const Duration(minutes: 1));
          store = await open(storage, autosave: true);
        }
        await tester.pump(const Duration(minutes: 2));
        expect(store.collectedCount, 1);
        expect(storage.kept.values, [late], reason: 'it may have been a mistake');
        expect(wordsIn(storage.data), hasLength(1));
        store.dispose();
      }
    });

    testWidgets('a late backup that is older than what was taken changes nothing',
        (tester) async {
      final old = await documentOf(6);
      now = now.add(const Duration(minutes: 1));
      final storage = _Shared()
        ..data = '{"app":"mufr'
        ..previous = await documentOf(4)
        ..backup = old
        ..takes['read'] = [null];
      UserStore? store;
      unawaited(open(storage, autosave: true).then((s) => store = s));
      await tester.pump(const Duration(seconds: 13));
      await tester.pump(const Duration(minutes: 1));
      expect(store!.collectedCount, 4, reason: 'he removed two');
      expect(store!.notice.value!.from, DataCopy.previous);
      expect(wordsIn(storage.data), hasLength(4));
      store!.dispose();
    });

    testWidgets('the words of a start without a backup join it at a later start',
        (tester) async {
      final storage = _Shared()
        ..backup = await documentOf(6)
        ..stuckFor('read');
      now = now.add(const Duration(minutes: 1));
      UserStore? store;
      unawaited(open(storage, autosave: true).then((s) => store = s));
      await tester.pump(const Duration(seconds: 13));
      store!.collect(repo.lemmas[30]);
      await tester.pump(const Duration(seconds: 15));
      store!.dispose();
      expect(wordsIn(storage.data), hasLength(1));
      storage.takes.clear();
      final next = await open(storage, autosave: true);
      await tester.pump(const Duration(minutes: 1));
      expect(next.collectedCount, 7);
      expect(next.notice.value!.toJson(), {'from': 'backup'});
      expect(storage.kept, isEmpty);
      next.dispose();
    });

    testWidgets('a look that never returns is given up, and the next one works', (tester) async {
      final storage = await saved(5);
      storage.takes['read'] = [null];
      final store = await open(storage, autosave: true);
      await tester.pump(const Duration(seconds: 12));
      expect(store.backup.value.error, isNull, reason: 'nothing is waited for any more');
      store.collect(repo.lemmas[10]);
      await tester.pump(const Duration(minutes: 1));
      expect(wordsIn(storage.backup), hasLength(6));
      expect(storage.kept, isEmpty);
      store.dispose();
    });

    test('a backup that was set aside is not looked at again', () async {
      final storage = await saved(5)
        ..badReads = 9;
      final store = await open(storage);
      await store.flush();
      expect(storage.kept, hasLength(1));
      storage
        ..badReads = 0
        ..reads = 0;
      store.collect(repo.lemmas[10]);
      await store.flush();
      expect(storage.reads, 0);
      expect(store.notice.value!.backupUnread, isTrue);
    });

    test('the last session comes along with the words of the backup', () async {
      final storage = await saved(5);
      final store = await open(storage);
      storage.brokenWords = true;
      SessionStats session(int at) => SessionStats(
            words: 9, rootKnown: 7, rootOf: 9, familyKnown: 3, familyOf: 6,
            meaningKnown: 8, meaningOf: 9, at: at,
          );
      now = now.add(const Duration(minutes: 1));
      store.saveSession(session(5));
      await store.flush();
      storage.brokenWords = false;
      now = now.add(const Duration(minutes: 1));
      final next = await open(storage);
      expect(next.lastSession, isNull);
      await next.flush();
      expect(next.lastSession!.at, 5);
    });

    test('a newer notice about the backup takes the place of an older one', () async {
      final storage = await saved(5)
        ..badReads = 9;
      final store = await open(storage);
      await store.flush();
      expect(store.notice.value!.backupUnread, isTrue);
      storage.badReads = 0;
      now = now.add(const Duration(days: 1));
      storage.backup = await documentOf(8);
      final next = await open(storage);
      await next.flush();
      expect(next.notice.value!.toJson(),
          {'from': 'primary', 'backupAt': 'mufradat-backup-2026-01-02.json'});
    });

    testWidgets('where the backup goes is found out late', (tester) async {
      // Meanwhile it was set aside and the next one is on its way.
      final storage = await saved(5);
      now = now.add(const Duration(minutes: 1));
      storage
        ..backup = await documentOf(8)
        ..stuckFor('backup');
      final place = storage.location = Completer<String?>();
      final store = await open(storage, autosave: true);
      await tester.pump(const Duration(seconds: 35));
      expect(storage.kept, hasLength(1));
      place.complete('/somewhere');
      await tester.pump();
      expect((store.backup.value.path, store.backup.value.written), ('/somewhere', false));
      await tester.pump(const Duration(seconds: 10));
      store.dispose();

      // Meanwhile writing it failed.
      final second = await saved(5)
        ..brokenBackup = true;
      final other = second.location = Completer<String?>();
      final next = await open(second);
      next.collect(repo.lemmas[10]);
      await tester.runAsync(next.flush);
      final error = next.backup.value.error;
      expect(error, isNotNull);
      other.complete('/somewhere');
      await tester.pump();
      expect((next.backup.value.path, next.backup.value.error), ('/somewhere', error));
    });

    test('the only copy could not be read for a while: he is told where it is', () async {
      final storage = _Shared()
        ..backup = await documentOf(50)
        ..badReads = 3;
      final store = await open(storage);
      store.collect(repo.lemmas[60]);
      await store.flush();
      expect(wordsIn(storage.kept.values.single), hasLength(50));
      expect(store.notice.value!.toJson(), {
        'from': null,
        'backupAt': storage.kept.keys.single,
        'backupUnread': true,
      });
      store.importJson(storage.kept.values.single);
      expect(store.collectedCount, 51);
      expect(store.notice.value, isNull);
    });

    test('a backup that cannot be read at first is looked at again', () async {
      final storage = await ahead();
      storage.badReads = 1;
      final store = await open(storage);
      await store.flush();
      expect(store.collectedCount, 6);
      expect(storage.kept, isEmpty);
      expect(store.notice.value, isNull);
      expect(wordsIn(storage.data), hasLength(6));
    });

    testWidgets('one that can no longer be read when it is due is kept', (tester) async {
      final storage = await saved(3);
      final before = storage.backup;
      final store = await open(storage, autosave: true);
      await tester.pump(const Duration(seconds: 5)); // the look, which finds nothing wrong
      storage.badReads = 1;
      store.collect(repo.lemmas[10]);
      await tester.pump(const Duration(minutes: 1));
      expect(storage.badReads, lessThan(1));
      expect(storage.kept.values, [before]);
      expect(store.notice.value!.backupUnread, isTrue);
      expect(wordsIn(storage.backup), hasLength(4));
      store.dispose();
    });

    test('one that still cannot be read is kept, and he is told that', () async {
      final storage = await ahead();
      final text = storage.backup;
      storage.badReads = 9;
      final store = await open(storage);
      await store.flush();
      expect(store.collectedCount, 5);
      expect(storage.kept, {'mufradat-backup-2026-01-01.json': text});
      expect(store.notice.value!.toJson(), {
        'from': 'primary',
        'backupAt': 'mufradat-backup-2026-01-01.json',
        'backupUnread': true,
      });
      expect(wordsIn(storage.backup), hasLength(5));
      storage.badReads = 0;
      final again = await open(storage);
      await again.flush();
      expect(again.notice.value!.toJson(), store.notice.value!.toJson());
      expect(storage.kept, hasLength(1));
      // Importing it brings the word back, and answers the notice.
      again.importJson(text!);
      expect(again.collectedCount, 6);
      expect(again.notice.value, isNull);
    });

    testWidgets('the app opens although the backup never answers', (tester) async {
      // On a first run, and with a damaged save.
      for (final data in [null, '{"app":"mufr']) {
        final storage = _Shared()
          ..data = data
          ..stuckFor('read');
        UserStore? store;
        unawaited(open(storage, autosave: true).then((s) => store = s));
        await tester.pump(const Duration(seconds: 8));
        expect(store, isNull, reason: 'it may be the only copy of his words');
        await tester.pump(const Duration(seconds: 7));
        expect(store, isNotNull);
        expect(store!.notice.value!.from, isNull);
        store!.collect(amana);
        await tester.pump(const Duration(minutes: 1));
        expect(wordsIn(storage.data), {amana.key});
        expect(store!.backup.value.error, slow);
        expect(storage.kept.values, [?data]);
        store!.dispose();
      }
    });

    testWidgets('the only copy of the words comes late', (tester) async {
      for (final (data, previous) in [
        (null, null),
        ('{"app":"mufr', await documentOf(2)),
      ]) {
        now = now.add(const Duration(minutes: 1));
        final storage = _Shared()
          ..data = data
          ..previous = previous
          ..backup = await documentOf(6)
          ..takes['read'] = [const Duration(seconds: 40), const Duration(seconds: 9)];
        now = now.add(const Duration(minutes: 1));
        UserStore? store;
        unawaited(open(storage, autosave: true).then((s) => store = s));
        await tester.pump(const Duration(seconds: 15));
        store!.collect(repo.lemmas[30]);
        await tester.pump(const Duration(seconds: 5));
        // They were not held up, but there is more to come.
        expect(wordsIn(storage.data), hasLength(previous == null ? 1 : 3));
        await tester.pump(const Duration(minutes: 2));
        expect(store!.collectedCount, 7);
        expect(wordsIn(storage.data), hasLength(7));
        expect(wordsIn(storage.backup), hasLength(7));
        expect(store!.notice.value!.from, DataCopy.backup);
        expect(store!.notice.value!.backupAt, isNull);
        expect(jsonDecode(storage.settings!)['notice'], store!.notice.value!.toJson());
        expect(storage.kept, hasLength(data == null ? 0 : 1));
        store!.dispose();
      }
    });

    testWidgets('a late backup is taken, and damage in the save is still told', (tester) async {
      final storage = await ahead()
        ..stuckFor('read');
      storage
        ..previous = storage.data
        ..data = '{"app":"mufr';
      final opening = open(storage, autosave: true);
      await tester.pump(const Duration(seconds: 13));
      final store = await opening;
      store.collect(repo.lemmas[20]);
      await tester.pump(const Duration(seconds: 10));
      store.dispose();
      final document = jsonDecode(storage.data!) as Map<String, dynamic>;
      (document['words'] as Map<String, dynamic>)[repo.lemmas[20].key] = 'broken';
      storage
        ..data = jsonEncode(document)
        ..settings = null
        ..takes.clear();
      now = now.add(const Duration(minutes: 1));
      final next = await open(storage, autosave: true);
      await tester.pump(const Duration(minutes: 2));
      expect(next.entries, hasLength(6), reason: 'five, and the one only the backup had');
      expect(next.notice.value!.from, DataCopy.primary);
      expect(next.notice.value!.records, 1);
      next.dispose();
    });

    testWidgets('no backup after all: nothing is said to be wrong', (tester) async {
      final storage = _Shared()..takes['read'] = [const Duration(seconds: 40)];
      UserStore? store;
      unawaited(open(storage, autosave: true).then((s) => store = s));
      await tester.pump(const Duration(milliseconds: 12500));
      expect(store!.notice.value!.toJson(), {'from': null, 'backupUnread': true});
      await tester.pump(const Duration(seconds: 5));
      expect(store!.notice.value, isNull);
      expect(jsonDecode(storage.settings!)['notice'], isNull);
      await tester.pump(const Duration(seconds: 40));
      store!.dispose();
    });
  });

  group('files of earlier builds', () {
    // Written by the code of these builds: the last save, its backup, and the
    // backup after two more changes that the save did not get.
    for (final (build, savedAt, backupAt, save, ahead, settings) in [
      ('1.0.0+2', 1797753900087, 1797753900090, _save2, _ahead2, _settings2),
      ('1.0.0+3', 1797753900084, 1797753900084, _save3, _ahead3, _settings3),
    ]) {
      late Directory root, documents, public;
      late File primary, backup;
      setUp(() {
        now = DateTime(2026, 12, 26);
        root = Directory.systemTemp.createTempSync('mufradat-builds');
        documents = Directory('${root.path}/app')..createSync();
        public = Directory('${root.path}/Documents/Mufradat')..createSync(recursive: true);
        primary = File('${documents.path}/mufradat.json')..writeAsStringSync(save);
        File('${documents.path}/mufradat-settings.json').writeAsStringSync(settings);
        backup = File('${public.path}/mufradat-backup.json')
          ..writeAsStringSync(save.replaceFirst('$savedAt', '$backupAt'));
      });
      tearDown(() => root.deleteSync(recursive: true));
      Future<UserStore> start() =>
          open(IoStorage(documents: documents, backupFolders: [public]));

      test('$build: everything is there, and nothing is said to be wrong', () async {
        final had = decode(save);
        final store = await start();
        void same() {
          final now = decode(store.exportJson());
          for (final key in ['words', 'rootNotes', 'familyNotes', 'lastSession']) {
            expect(now[key], had[key], reason: key);
          }
          expect(now['settings'], {
            'arabicFont': 'madinah',
            'language': 'en', // the default of the tests
            'pieceMeanings': false,
            ...had['settings'] as Map,
          });
          expect(store.notice.value, isNull);
        }

        same();
        expect(store.collectedCount, 4);
        expect(store.entryOf(amana)!.note, 'he "believed"\nأَمِنَ');
        await store.flush();
        same();
        expect(public.listSync(), hasLength(1), reason: 'no backup is set aside');

        store.collect(repo.lemmas[40]);
        await store.flush();
        for (final file in [primary, backup]) {
          final words = decode(file.readAsStringSync())['words'] as Map;
          expect(words, hasLength(6));
          expect(words, containsPair('كلمة|ءءء', {'s': 'l', 'n': 'unknown'}));
        }
        final again = await start();
        await again.flush();
        expect(again.notice.value, isNull);
        expect(public.listSync(), hasLength(1));
      });

      test('$build: a save that fell behind its backup', () async {
        backup.writeAsStringSync(ahead);
        final store = await start();
        await store.flush();
        final mumin = store.entryOf(repo.lemmaByKey('مُؤْمِن|أمن')!)!;
        if (build == '1.0.0+2') {
          // It does not say which save it comes after: kept, and he is told.
          expect(mumin.note, isEmpty);
          expect(File(store.notice.value!.backupAt!).readAsStringSync(), ahead);
        } else {
          expect(mumin.note, 'a believer');
          expect(store.collectedCount, 3, reason: 'he removed one');
          expect(store.notice.value, isNull);
          expect(public.listSync(), hasLength(1));
        }
      });
    }
  });

  group('notes on a word that both sides have', () {
    /// A word whose note is [before] in the save, [there] in a backup that is
    /// ahead of it, and [here] after a change in the next run.
    Future<String> after(String before, {required String there, required String here}) async {
      now = DateTime(2026, 1, 1, 9);
      final storage = _Recorder();
      final store = await open(storage);
      store
        ..collect(amana)
        ..setNote(amana, before);
      await store.flush();
      now = now.add(const Duration(minutes: 1));
      storage.brokenWords = true;
      store
        ..setFlag(amana, Flag.root, true)
        ..setNote(amana, there);
      await store.flush();
      storage.brokenWords = false;
      now = now.add(const Duration(minutes: 1));
      final next = await open(storage);
      next
        ..setFlag(amana, Flag.meaning, true)
        ..setNote(amana, here);
      await next.flush();
      expect(next.markOf(amana).meaning, isTrue, reason: 'the newer one is kept');
      expect((await open(storage)).entryOf(amana)!.note, next.entryOf(amana)!.note);
      return next.entryOf(amana)!.note;
    }

    test('the side that changed it is followed', () async {
      expect(await after('', there: 'long note', here: ''), 'long note');
      expect(await after('old', there: 'new', here: 'old'), 'new');
      expect(await after('old and long', there: 'old', here: 'old and long'), 'old');
      expect(await after('old', there: '', here: 'old'), '');
      expect(await after('old', there: 'old', here: 'new'), 'new');
      expect(await after('old', there: 'old', here: ''), '');
    });

    test('changed on both sides, both are kept, the newer first', () async {
      expect(await after('old', there: 'theirs', here: 'mine'), 'mine\n\ntheirs');
      expect(await after('old', there: '', here: 'mine'), 'mine');
      expect(await after('', there: 'a book', here: 'a book, writing'), 'a book, writing');
    });

    test('an import joins notes that differ, once', () async {
      final old = await open(MemoryStorage());
      old
        ..setNote(amana, 'from the old phone')
        ..setNote(kitab, 'a book');
      final file = old.exportJson();
      now = now.add(const Duration(days: 1));
      final store = await open(MemoryStorage());
      store
        ..setNote(amana, 'mine')
        ..setFlag(kitab, Flag.meaning, true);
      for (var time = 1; time <= 2; time++) {
        store.importJson(file);
        expect(store.entryOf(amana)!.note, 'mine\n\nfrom the old phone');
        expect(store.entryOf(kitab)!.note, 'a book');
        expect(store.markOf(kitab).meaning, isTrue);
      }
    });
  });

  group('two browser tabs', () {
    late _Browser browser;
    setUp(() => browser = _Browser());

    test('scrolling in one never costs the words of the other', () async {
      final a = await open(_Tab(browser));
      final b = await open(_Tab(browser, deaf: true)); // asleep: it hears nothing
      a.collect(amana);
      a.collect(kitab);
      await a.flush();
      b.updateSettings((s) => s.copyWith(lastAyah: 5));
      await b.flush();
      expect(wordsIn(browser.words), {amana.key, kitab.key});
      b.collect(mumin);
      await b.flush();
      expect(wordsIn(browser.words), {amana.key, kitab.key, mumin.key});
      expect(b.collectedCount, 3);
      await pumpEventQueue();
      expect(a.collectedCount, 3, reason: 'the first tab has heard of it');
    });

    test('a tab without changes of its own follows the other', () async {
      final a = await open(_Tab(browser));
      final b = await open(_Tab(browser));
      final watched = b.watch(amana);
      var fired = 0;
      b.changes.addListener(() => fired++);
      a
        ..setFlag(amana, Flag.root, true)
        ..collect(kitab);
      await a.flush();
      await pumpEventQueue();
      expect(watched.value.root, isTrue);
      expect(fired, 1);
      a.remove(kitab);
      await a.flush();
      await pumpEventQueue();
      expect(b.entries.single.lemma, amana);
      b.updateSettings((s) => s.copyWith(lastSurah: 4));
      b.collect(mumin);
      await b.flush();
      expect(wordsIn(browser.words), {amana.key, mumin.key}, reason: 'removed stays removed');
    });

    test('changes on both sides are put together', () async {
      final root = repo.rootOf(amana)!;
      final a = await open(_Tab(browser));
      [amana, kitab].forEach(a.collect);
      a.setRootNote(root, 'safety');
      await a.flush();
      final b = await open(_Tab(browser, deaf: true));

      now = now.add(const Duration(minutes: 1));
      a
        ..remove(kitab)
        ..setRootNote(root, 'safety, trust')
        ..collect(mumin);
      await a.flush();
      final before = b.entryOf(amana);
      b
        ..setRemembered(amana, true)
        ..restore(amana, before) // undone: the older record must win as well
        ..setFlag(amana, Flag.meaning, true)
        ..setFamilyNote(4, 'to cause');
      await b.flush();

      expect(wordsIn(browser.words), {amana.key, mumin.key});
      expect(b.markOf(amana).meaning, isTrue);
      expect(b.rootNote(root), 'safety, trust', reason: 'only one side has changed it');
      expect(b.familyNote(4), 'to cause');
      await pumpEventQueue();
      expect(decode(a.exportJson())['words'], decode(b.exportJson())['words']);
      expect(a.familyNote(4), 'to cause');
    });

    test('reviews of both are counted, once each', () async {
      final a = await open(_Tab(browser));
      final b = await open(_Tab(browser));
      final asleep = await open(_Tab(browser, deaf: true));
      void grade(UserStore tab, Lemma lemma) {
        now = now.add(const Duration(seconds: 30));
        tab.grade(lemma, root: true, family: true, meaning: true);
      }

      int count(UserStore tab) => tab.reviewDays().fold(0, (sum, day) => sum + day.reviews);
      for (var n = 0; n < 3; n++) {
        grade(a, amana);
        grade(b, kitab);
        grade(asleep, amana);
        await a.flush();
        await pumpEventQueue();
        await b.flush();
        await asleep.flush();
        await pumpEventQueue();
      }
      expect([a, b, asleep].map(count), [9, 9, 9]);
      expect(a.lastAnswers(amana), hasLength(5));
      expect(b.lastAnswers(amana), a.lastAnswers(amana));
    });

    test('what an older build in another tab leaves out is put back, in one write', () async {
      final a = await open(_Tab(browser));
      a.grade(amana, root: true, family: true, meaning: true);
      a.updateSettings((s) => s.copyWith(language: AppLanguage.en, pieceMeanings: true));
      await a.flush();
      await pumpEventQueue();
      // It saves a word, and its settings, as it knows them.
      final document = decode(browser.words!)..remove('reviewLog');
      document['savedAt'] += 1000;
      (document['words'] as Map)[kitab.key] = {'s': 'l', 'src': <int>[], 'a': 1, 'u': 1};
      browser.words = jsonEncode(document);
      browser.settings = '{"settings":{"theme":"dark"}}';
      final old = _Tab(browser);
      browser.written
        ..add((old, ChangedElsewhere.words))
        ..add((old, ChangedElsewhere.settings));
      var writes = 0;
      final heard = browser.written.stream.listen((_) => writes++);
      await pumpEventQueue();
      await pumpEventQueue();
      expect(wordsIn(browser.words), {amana.key, kitab.key});
      expect(decode(browser.words!)['reviewLog'], isNotNull);
      expect(writes, 1);
      expect(a.reviewDays().single.reviews, 1);
      final now = a.settings.value;
      expect((now.theme, now.language, now.pieceMeanings), (AppTheme.dark, AppLanguage.en, true));
      await heard.cancel();
    });

    test('a tab with nothing of its own puts the log back with its timer, not at once', () async {
      // Every tab hears of a save at the same moment. One that wrote at once,
      // only to put the log back, could write over what another tab, with a
      // change of its own, is just saving. Real time: the timer is 1.5 s.
      final a = await open(_Tab(browser), autosave: true);
      addTearDown(a.dispose);
      a.grade(amana, root: true, family: true, meaning: true);
      await a.flush();
      await pumpEventQueue();
      expect(decode(browser.words!)['reviewLog'], isNotNull);
      // An older build in another tab saves a word, without the log.
      final document = decode(browser.words!)..remove('reviewLog');
      document['savedAt'] += 1000;
      (document['words'] as Map)[kitab.key] = {'s': 'l', 'src': <int>[], 'a': 1, 'u': 1};
      browser.words = jsonEncode(document);
      var writes = 0;
      final heard = browser.written.stream.listen((event) {
        if (event.$2 == ChangedElsewhere.words) writes++;
      });
      addTearDown(heard.cancel);
      browser.written.add((_Tab(browser), ChangedElsewhere.words));
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(writes, 1, reason: 'only the other tab has written so far');
      expect(decode(browser.words!)['reviewLog'], isNull);
      expect(a.entries.map((entry) => entry.lemma), containsAll([amana, kitab]));
      expect(a.reviewDays().single.reviews, 1);
      await Future<void>.delayed(const Duration(milliseconds: 2000));
      expect(writes, 2);
      expect(decode(browser.words!)['reviewLog'], isNotNull);
      expect(wordsIn(browser.words), {amana.key, kitab.key});
      await Future<void>.delayed(const Duration(milliseconds: 2000));
      expect(writes, 2, reason: 'and then it is quiet');
    });

    test('a notice dismissed in one tab stays away from the other', () async {
      final doc = decode(await documentOf(3));
      (doc['words'] as Map)[amana.key] = 'broken';
      browser.words = jsonEncode(doc);
      final a = await open(_Tab(browser));
      final b = await open(_Tab(browser));
      for (final tab in [a, b]) {
        await tab.flush();
        await pumpEventQueue();
      }
      a.dismissNotice();
      b.updateSettings((s) => s.copyWith(lastAyah: 3)); // not saved yet
      await a.flush();
      await pumpEventQueue();
      await b.flush();
      await pumpEventQueue();
      expect((a.notice.value, b.notice.value), (null, null));
      expect(jsonDecode(browser.settings!)['notice'], isNull);

      // Nor is it undone by a tab that has not heard of it.
      final c = await open(_Tab(browser));
      browser.settings = jsonEncode({
        'settings': <String, Object?>{},
        'notice': {'from': 'primary', 'records': 1},
      });
      final d = await open(_Tab(browser));
      d.dismissNotice();
      c.updateSettings((s) => s.copyWith(lastAyah: 4));
      browser.written.add((_Tab(browser), ChangedElsewhere.settings));
      await pumpEventQueue();
      expect(d.notice.value, isNull);
      await d.flush();
      await pumpEventQueue();
      expect(jsonDecode(browser.settings!)['notice'], isNull);
    });

    test('preferences are shared, the reading place is not', () async {
      final a = await open(_Tab(browser));
      final b = await open(_Tab(browser));
      b.updateSettings((s) => s.copyWith(lastSurah: 2, lastAyah: 7));
      await b.flush();
      await pumpEventQueue();
      a.updateSettings((s) => s.copyWith(theme: AppTheme.dark, lastSurah: 9));
      await a.flush();
      await pumpEventQueue();
      final settings = b.settings.value;
      expect((settings.theme, settings.lastSurah, settings.lastAyah), (AppTheme.dark, 2, 7));
    });
  });
}

/// Notes every write, and can be slow or broken.
class _Recorder extends MemoryStorage {
  final List<String> log = [];
  bool slow = false;
  bool broken = false;
  bool brokenWords = false;
  bool brokenBackup = false;

  /// [setAside] does not work.
  bool stuck = false;
  Completer<String?>? location;
  Completer<String?>? backupRead;

  int running = 0;
  int mostAtOnce = 0;

  Future<void> _do(String what, Future<Object?> Function() write) async {
    running++;
    mostAtOnce = math.max(mostAtOnce, running);
    try {
      if (slow) await Future<void>.delayed(const Duration(milliseconds: 5));
      if (broken || (brokenWords && what == 'words') || (brokenBackup && what == 'backup')) {
        throw Exception('no space');
      }
      await write();
      log.add(what);
    } finally {
      running--;
    }
  }

  @override
  Future<void> write(String data) => _do('words', () => super.write(data));

  @override
  Future<void> writeSettings(String data) => _do('settings', () => super.writeSettings(data));

  @override
  Future<BackupResult?> writeBackup(String data) async {
    BackupResult? result;
    await _do('backup', () async => result = await super.writeBackup(data));
    return result;
  }

  @override
  Future<String?> read([DataCopy copy = DataCopy.primary]) =>
      copy == DataCopy.backup && backupRead != null ? backupRead!.future : super.read(copy);

  @override
  Future<String?> setAside(DataCopy copy, String name) =>
      stuck ? throw Exception('not allowed') : super.setAside(copy, name);

  @override
  Future<String?> backupLocation() => location?.future ?? super.backupLocation();
}

/// The shared folder of a phone, where a call can take long or never return.
class _Shared extends _Recorder {
  /// How long the next calls take, by kind; null for a call that never comes
  /// back. After those they answer at once.
  final Map<String, List<Duration?>> takes = {};

  /// The kinds of calls that do their work first and take their time then.
  final Set<String> first = {};

  /// The next reads of the backup that fail.
  int badReads = 0;
  int reads = 0;

  /// [setAside] moves the backup and fails all the same.
  bool failsAfter = false;

  /// What the next calls of [backupLocation] answer; null for an error.
  List<String?> locations = [];

  /// The most calls that may change something there and were under way at the
  /// same time.
  int mostInFolder = 0;
  int _inFolder = 0;

  void stuckFor(String kind) => takes[kind] = List.filled(99, null, growable: true);

  Future<T> _after<T>(String kind, Future<T> Function() call) async {
    final writes = kind == 'backup' || kind == 'aside';
    if (writes) mostInFolder = math.max(mostInFolder, ++_inFolder);
    final done = first.contains(kind) ? await call() : null;
    if (takes[kind] case final List<Duration?> next when next.isNotEmpty) {
      final time = next.removeAt(0);
      await (time == null ? Completer<void>().future : Future<void>.delayed(time));
    }
    if (writes) _inFolder--;
    return first.contains(kind) ? done as T : call();
  }

  @override
  Future<String?> read([DataCopy copy = DataCopy.primary]) => copy != DataCopy.backup
      ? super.read(copy)
      : _after('read', () {
          reads++;
          return badReads-- > 0 ? throw Exception('no answer') : super.read(copy);
        });

  @override
  Future<String?> setAside(DataCopy copy, String name) => copy != DataCopy.backup
      ? super.setAside(copy, name)
      : _after('aside', () async {
          final path = await super.setAside(copy, name);
          return failsAfter ? throw Exception('no answer') : path;
        });

  @override
  Future<bool> isThere(String path) => _after('there', () => super.isThere(path));

  @override
  Future<String?> backupLocation() async => locations.isEmpty
      ? super.backupLocation()
      : locations.removeAt(0) ?? (throw Exception('not there yet'));

  @override
  Future<BackupResult?> writeBackup(String data) =>
      _after('backup', () => super.writeBackup(data));

  @override
  Future<String?> earlierBackup() => _after('earlier', super.earlierBackup);
}

/// A file on a disk that is full: writing it ends after a few letters.
class _NoRoom implements File {
  _NoRoom(this.file);

  final File file;

  @override
  String get path => file.path;
  @override
  Future<bool> exists() => file.exists();
  @override
  Future<FileSystemEntity> delete({bool recursive = false}) => file.delete();
  @override
  Future<File> writeAsString(
    String contents, {
    FileMode mode = FileMode.write,
    Encoding encoding = utf8,
    bool flush = false,
  }) async {
    file.writeAsStringSync(contents.substring(0, 9)); // the start still finds room
    throw FileSystemException('full', path, const OSError('No space left', 28));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A shared folder in which nothing new can be made: the call never returns.
class _StuckFolder implements Directory {
  _StuckFolder(this.path);

  @override
  final String path;

  @override
  Future<Directory> create({bool recursive = false}) => Completer<Directory>().future;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// How writing a [_FullFile] ends.
enum _HalfWay { fails, failsTwice, neverEnds }

/// A file on a full disk: half of a new text is written, and then this
/// happens.
class _FullFile implements File {
  _FullFile(this.file, this.end);

  final File file;
  final _HalfWay end;
  final Completer<void> halfWay = Completer();

  Future<File> _half(List<int> bytes) async {
    await file.writeAsBytes(bytes.sublist(0, bytes.length ~/ 2));
    if (!halfWay.isCompleted) halfWay.complete();
    if (end == _HalfWay.neverEnds) await Completer<void>().future;
    throw FileSystemException('full', path, const OSError('No space left on device', 28));
  }

  @override
  String get path => file.path;
  @override
  Uri get uri => file.uri;
  @override
  Directory get parent => file.parent;
  @override
  Future<bool> exists() => file.exists();
  @override
  Future<FileSystemEntity> delete({bool recursive = false}) => file.delete();
  @override
  Future<int> length() => file.length();
  @override
  Future<RandomAccessFile> open({FileMode mode = FileMode.read}) => file.open(mode: mode);
  @override
  Future<String> readAsString({Encoding encoding = utf8}) => file.readAsString(encoding: encoding);
  @override
  Future<Uint8List> readAsBytes() => file.readAsBytes();
  @override
  Future<DateTime> lastModified() => file.lastModified();
  @override
  Future<File> writeAsString(
    String contents, {
    FileMode mode = FileMode.write,
    Encoding encoding = utf8,
    bool flush = false,
  }) => _half(encoding.encode(contents));
  @override
  Future<File> writeAsBytes(
    List<int> bytes, {
    FileMode mode = FileMode.write,
    bool flush = false,
  }) => end == _HalfWay.failsTwice
      ? _half(bytes)
      : file.writeAsBytes(bytes, mode: mode, flush: flush);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// What the tabs of one browser share.
class _Browser {
  String? words;
  String? settings;
  final StreamController<(_Tab, ChangedElsewhere)> written = StreamController.broadcast();
}

/// One tab, like the storage of the web build.
class _Tab extends MemoryStorage {
  _Tab(this.browser, {this.deaf = false});

  final _Browser browser;

  /// Gets no word of what other tabs do.
  final bool deaf;
  String? _seen;

  @override
  Future<String?> read([DataCopy copy = DataCopy.primary]) async =>
      copy == DataCopy.primary ? _seen = browser.words : null;

  @override
  Future<void> write(String data) async {
    browser.words = _seen = data;
    browser.written.add((this, ChangedElsewhere.words));
  }

  @override
  Future<String?> readSettings() async => browser.settings;

  @override
  Future<void> writeSettings(String data) async {
    browser.settings = data;
    browser.written.add((this, ChangedElsewhere.settings));
  }

  @override
  Future<BackupResult?> writeBackup(String data) async => null;

  @override
  Stream<ChangedElsewhere> get changedElsewhere => deaf
      ? const Stream.empty()
      : browser.written.stream.where((e) => e.$1 != this).map((e) => e.$2);

  @override
  Future<({String? base, String text})?> takeChanged() async {
    final (base, text) = (_seen, browser.words);
    if (text == null || text == base) return null;
    _seen = text;
    return (base: base, text: text);
  }
}

// 1.0.0+2
const _save2 =
    r'{"app":"mufradat","schema":1,"savedAt":1797753900087,"words":{'
    r'"كلمة|ءءء":{"s":"l","n":"unknown"},'
    r'"آمَنَ|أمن":{"s":"l","r":1,"f":1,"m":0,"n":"he \"believed\"\nأَمِنَ","src":[2003002],'
    r'"a":1797753600003,"u":1797753600024,"b":0,"d":1797753600003,"rv":0,"lp":0,"lr":0},'
    r'"كِتاب|كتب":{"s":"r","r":1,"f":0,"m":1,"src":[2002002],"a":1797753600030,'
    r'"u":1797753600033,"b":0,"d":1797753600030,"rv":0,"lp":0,"lr":0},'
    r'"مُؤْمِن|أمن":{"s":"l","r":1,"f":0,"m":1,"src":[],"a":1797753600039,"u":1797753600054,'
    r'"b":0,"d":1797754200051,"rv":2,"lp":1,"lr":1797753600051},'
    r'"كَتَبَ|كتب":{"s":"l","r":0,"f":0,"m":0,"src":[2079003],"a":1797753900078,'
    r'"u":1797753900081,"b":0,"d":1797753900078,"rv":0,"lp":0,"lr":0}},'
    r'"rootNotes":{"أمن":"safety"},'
    r'"familyNotes":{"4":"to cause","11":"plain"},'
    r'"settings":{"theme":"dark","arabicScale":1.3,"showTranslation":false,"showGloss":true,'
    r'"selfTest":false,"collectOnTap":false,"sessionLength":10,"lastSurah":18,"lastAyah":45},'
    r'"lastSession":{"w":9,"r":7,"ro":9,"f":3,"fo":6,"m":8,"mo":9,"at":1798000000000}}';
const _ahead2 =
    r'{"app":"mufradat","schema":1,"savedAt":1797754200105,"words":{'
    r'"كلمة|ءءء":{"s":"l","n":"unknown"},'
    r'"آمَنَ|أمن":{"s":"l","r":1,"f":1,"m":0,"n":"he \"believed\"\nأَمِنَ","src":[2003002],'
    r'"a":1797753600003,"u":1797753600024,"b":0,"d":1797753600003,"rv":0,"lp":0,"lr":0},'
    r'"كِتاب|كتب":{"s":"r","r":1,"f":0,"m":1,"src":[2002002],"a":1797753600030,'
    r'"u":1797753600033,"b":0,"d":1797753600030,"rv":0,"lp":0,"lr":0},'
    r'"مُؤْمِن|أمن":{"s":"l","r":1,"f":0,"m":1,"n":"a believer","src":[],"a":1797753600039,'
    r'"u":1797754200096,"b":0,"d":1797754200051,"rv":2,"lp":1,"lr":1797753600051}},'
    r'"rootNotes":{"أمن":"safety"},'
    r'"familyNotes":{"4":"to cause","11":"plain"},'
    r'"settings":{"theme":"dark","arabicScale":1.3,"showTranslation":false,"showGloss":true,'
    r'"selfTest":false,"collectOnTap":false,"sessionLength":10,"lastSurah":18,"lastAyah":45},'
    r'"lastSession":{"w":9,"r":7,"ro":9,"f":3,"fo":6,"m":8,"mo":9,"at":1798000000000}}';
const _settings2 =
    r'{"app":"mufradat","savedAt":1797753600072,"settings":{"theme":"dark","arabicScale":1.3,'
    r'"showTranslation":false,"showGloss":true,"selfTest":false,"collectOnTap":false,'
    r'"sessionLength":10,"lastSurah":18,"lastAyah":45}}';

// 1.0.0+3
const _save3 =
    r'{"app":"mufradat","schema":1,"savedAt":1797753900084,"words":{'
    r'"كلمة|ءءء":{"s":"l","n":"unknown"},'
    r'"آمَنَ|أمن":{"s":"l","r":1,"f":1,"m":0,"n":"he \"believed\"\nأَمِنَ","src":[2003002],'
    r'"a":1797753600003,"u":1797753600024,"b":0,"d":1797753600003,"rv":0,"lp":0,"lr":0},'
    r'"كِتاب|كتب":{"s":"r","r":1,"f":0,"m":1,"src":[2002002],"a":1797753600030,'
    r'"u":1797753600033,"b":0,"d":1797753600030,"rv":0,"lp":0,"lr":0},'
    r'"مُؤْمِن|أمن":{"s":"l","r":1,"f":0,"m":1,"src":[],"a":1797753600039,"u":1797753600054,'
    r'"b":0,"d":1797754200051,"rv":2,"lp":1,"lr":1797753600051},'
    r'"كَتَبَ|كتب":{"s":"l","r":0,"f":0,"m":0,"src":[2079003],"a":1797753900075,'
    r'"u":1797753900078,"b":0,"d":1797753900075,"rv":0,"lp":0,"lr":0}},'
    r'"rootNotes":{"أمن":"safety"},'
    r'"familyNotes":{"4":"to cause","11":"plain"},'
    r'"settings":{"theme":"dark","arabicScale":1.3,"arabicFont":"madinah",'
    r'"showTranslation":false,"showGloss":true,"selfTest":false,"collectOnTap":false,'
    r'"sessionLength":10,"lastSurah":18,"lastAyah":45},'
    r'"lastSession":{"w":9,"r":7,"ro":9,"f":3,"fo":6,"m":8,"mo":9,"at":1798000000000}}';
const _ahead3 =
    r'{"app":"mufradat","schema":1,"savedAt":1797754200096,"after":1797753900084,"words":{'
    r'"كلمة|ءءء":{"s":"l","n":"unknown"},'
    r'"آمَنَ|أمن":{"s":"l","r":1,"f":1,"m":0,"n":"he \"believed\"\nأَمِنَ","src":[2003002],'
    r'"a":1797753600003,"u":1797753600024,"b":0,"d":1797753600003,"rv":0,"lp":0,"lr":0},'
    r'"كِتاب|كتب":{"s":"r","r":1,"f":0,"m":1,"src":[2002002],"a":1797753600030,'
    r'"u":1797753600033,"b":0,"d":1797753600030,"rv":0,"lp":0,"lr":0},'
    r'"مُؤْمِن|أمن":{"s":"l","r":1,"f":0,"m":1,"n":"a believer","src":[],"a":1797753600039,'
    r'"u":1797754200090,"b":0,"d":1797754200051,"rv":2,"lp":1,"lr":1797753600051}},'
    r'"rootNotes":{"أمن":"safety"},'
    r'"familyNotes":{"4":"to cause","11":"plain"},'
    r'"settings":{"theme":"dark","arabicScale":1.3,"arabicFont":"madinah",'
    r'"showTranslation":false,"showGloss":true,"selfTest":false,"collectOnTap":false,'
    r'"sessionLength":10,"lastSurah":18,"lastAyah":45},'
    r'"lastSession":{"w":9,"r":7,"ro":9,"f":3,"fo":6,"m":8,"mo":9,"at":1798000000000}}';
const _settings3 =
    r'{"app":"mufradat","savedAt":1797753600072,"settings":{"theme":"dark","arabicScale":1.3,'
    r'"arabicFont":"madinah","showTranslation":false,"showGloss":true,"selfTest":false,'
    r'"collectOnTap":false,"sessionLength":10,"lastSurah":18,"lastAyah":45}}';
