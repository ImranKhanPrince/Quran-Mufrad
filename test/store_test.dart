import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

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

  /// [setAside] does not work.
  bool stuck = false;
  Completer<String?>? location;

  int running = 0;
  int mostAtOnce = 0;

  Future<void> _do(String what, Future<Object?> Function() write) async {
    running++;
    mostAtOnce = math.max(mostAtOnce, running);
    try {
      if (slow) await Future<void>.delayed(const Duration(milliseconds: 5));
      if (broken || (brokenWords && what == 'words')) throw Exception('no space');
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
  Future<String?> setAside(DataCopy copy, String name) =>
      stuck ? throw Exception('not allowed') : super.setAside(copy, name);

  @override
  Future<String?> backupLocation() => location?.future ?? super.backupLocation();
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
