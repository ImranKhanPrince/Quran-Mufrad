import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/core/storage_io.dart';
import 'package:mufradat/features/revise/card_place.dart';

/// Files that the code of builds 1.0.0+2, +3, +4 and +5 wrote, with every word that
/// has had another spelling, another root or other places since then, and, in build
/// 5, groups of words that are one word now. The words are saved under a key that
/// never changes, but for those that went with the rule of test/merged_words_test.dart
/// (test/support/moved_keys.txt says which); what is shown for a key may.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const saves = 'test/support/saves';
  late QuranRepo repo;
  setUpAll(() async => repo = await QuranRepo.load());

  /// The keys that went, and where each one belongs.
  final moved = {
    for (final line in File('test/support/moved_keys.txt').readAsLinesSync())
      line.split('\t').first: line.split('\t').last,
  };
  Map<String, dynamic> read(String name) =>
      jsonDecode(File('$saves/$name.json').readAsStringSync()) as Map<String, dynamic>;

  /// The records of a document by the word they are of.
  Map<String, Map<String, Object?>> byWord(Map<String, dynamic> words) {
    final found = <String, Map<String, Object?>>{};
    for (final MapEntry(:key, :value) in words.entries) {
      (found[moved[key] ?? key] ??= {})[key] = value;
    }
    return found;
  }

  /// What [had] is to be now: every record under the key that stays, and in place
  /// of two or three of one word the record written out in [together].
  Map<String, Object?> expected(Map<String, dynamic> had, Map<String, String> together) => {
        for (final MapEntry(key: word, value: records)
            in byWord(had['words'] as Map<String, dynamic>).entries)
          word: together.containsKey(word) ? jsonDecode(together[word]!) : records.values.single,
      };

  /// What the records of [had] said that is not in [now], as
  /// "key mark r", "key place 2002002", "key note", "key review", "key state".
  Set<String> notThere(Map<String, dynamic> had, Map<String, Object?> now) {
    final gone = <String>{};
    for (final MapEntry(:key, :value) in (had['words'] as Map<String, dynamic>).entries) {
      final old = value as Map<String, dynamic>;
      final word = now[moved[key] ?? key] as Map<String, dynamic>?;
      if (word == null) {
        gone.add(key);
        continue;
      }
      for (final mark in ['r', 'f', 'm']) {
        if (old[mark] == 1 && word[mark] != 1) gone.add('$key mark $mark');
      }
      for (final place in old['src'] as List? ?? const []) {
        if (!(word['src'] as List).contains(place)) gone.add('$key place $place');
      }
      final note = old['n'] as String?;
      if (note != null && !(word['n'] as String? ?? '').contains(note)) gone.add('$key note');
      if ((old['lr'] as int? ?? 0) > 0 &&
          ['b', 'd', 'rv', 'lp', 'lr'].any((part) => old[part] != word[part])) {
        gone.add('$key review');
      }
      if (old['s'] != null && old['s'] != word['s']) gone.add('$key state');
    }
    return gone;
  }

  /// [pieces] of [notThere] with the line of the rule that says why.
  Set<String> pieces(Map<String, List<String>> dropped) =>
      {for (final list in dropped.values) ...list};

  for (final build in ['build-2', 'build-3', 'build-4', 'build-5']) {
    group(build, () {
      late Directory folder;
      late UserStore store;
      late Map<String, dynamic> had;
      late Map<String, dynamic> settings;
      late Map<String, Object?> want;
      final today = DateTime(2027, 1, 20);

      Future<UserStore> open() => UserStore.open(
            repo: repo,
            storage: IoStorage(
              documents: Directory('${folder.path}/app'),
              backupFolders: [Directory('${folder.path}/Documents')],
            ),
            clock: () => today,
            autosave: false,
          );
      setUp(() async {
        folder = Directory.systemTemp.createTempSync('mufradat-old');
        Directory('${folder.path}/app').createSync();
        Directory('${folder.path}/Documents').createSync();
        final save = File('$saves/$build.json')..copySync('${folder.path}/app/mufradat.json');
        File(build == 'build-5' ? '$saves/$build-backup.json' : save.path)
            .copySync('${folder.path}/Documents/mufradat-backup.json');
        final other = File('$saves/$build-settings.json')
          ..copySync('${folder.path}/app/mufradat-settings.json');
        settings = jsonDecode(other.readAsStringSync()) as Map<String, dynamic>;
        had = read(build);
        want = expected(had, _together[build]!);
        store = await open();
      });
      tearDown(() => folder.deleteSync(recursive: true));

      WordEntry entry(String key) =>
          store.entries.singleWhere((e) => e.lemma.key == (moved[key] ?? key));

      test('the records that were put together are those written out here', () {
        final several = {
          for (final MapEntry(:key, :value) in byWord(had['words'] as Map<String, dynamic>).entries)
            if (value.length > 1) key,
        };
        expect(_together[build]!.keys.toSet(), several);
        expect(several, hasLength(build == 'build-5' ? 13 : 3));
      });

      test('every word, mark, note, place and review is there, or the rule says why not', () {
        expect(notThere(had, want), pieces(_dropped[build]!));
      });

      test('every word, status, flag, note and place is there, and stays', () async {
        final orphans = [for (final key in want.keys) if (key == 'كلمة|ءءء') key];
        void same(UserStore store, {required bool first}) {
          final now = jsonDecode(store.exportJson()) as Map<String, dynamic>;
          expect(now['words'], want);
          for (final part in ['rootNotes', 'familyNotes', 'lastSession']) {
            expect(now[part], had[part], reason: part);
          }
          expect(store.entries, hasLength(want.length - orphans.length));
          // Build 4 had moved a backup, and he has not read that yet.
          expect(settings['notice'], build == 'build-4' || build == 'build-5' ? isNotNull : isNull);
          final told = store.notice.value!;
          if (settings['notice'] != null) {
            expect(told.toJson(), settings['notice']);
          } else {
            expect((told.from, told.merged, told.records), (DataCopy.primary, _together[build]!.length, 0));
          }
          expect(store.settings.value.lastSurah, (had['settings'] as Map)['lastSurah']);
          expect(store.settings.value.arabicScale, (had['settings'] as Map)['arabicScale']);
        }

        expect(want.length, greaterThan(125));
        same(store, first: true);
        await store.flush();
        final again = await open();
        same(again, first: false);
        if (again.notice.value!.merged == 0) again.dismissNotice();
        expect(again.notice.value!.merged, _together[build]!.length);
        expect(
          again.notice.value!.mergedCopy,
          '${folder.path}/Documents/mufradat-before-merging-2027-01-20.json',
        );
        // The backup, and the file of before as it was.
        expect(
          [for (final f in Directory('${folder.path}/Documents').listSync()) f.uri.pathSegments.last]..sort(),
          ['mufradat-backup.json', 'mufradat-before-merging-2027-01-20.json'],
        );
        expect(
          File(again.notice.value!.mergedCopy!).readAsBytesSync(),
          File('$saves/$build.json').readAsBytesSync(),
        );
        for (final file in ['app/mufradat.json', 'Documents/mufradat-backup.json']) {
          final written = jsonDecode(File('${folder.path}/$file').readAsStringSync()) as Map;
          expect(written['words'], want, reason: file);
        }
      });

      test('every word opens itself, at a place that has it', () async {
        for (final e in store.entries) {
          final at = await store.cardLocation(e);
          expect((await repo.wordAt(at)).lemmaId, e.lemma.id, reason: e.lemma.key);
          expect((await loadCardPlace(repo, store, e.lemma)).word.lemmaId, e.lemma.id);
        }
      });

      if (build != 'build-5') {
        test('and is shown as it is written today, under its root', () {
          for (final (key, text, root) in const [
            ('عِبادَت|عبد', 'عِبادَة', 'عبد'),
            ('هاد|هدي', 'هادٍ', 'هدي'),
            ('ظالِمِي|ظلم', 'ظالِم', 'ظلم'),
            ('والِدَي|ولد', 'والِد', 'ولد'),
            ('ه|', 'ها', null),
            ('مُغِيرَة|غير', 'مُغِيرَة', 'غور'),
            ('هَواء|هوي', 'هَوًى', 'هوي'),
            ('دُعاء|دعو', 'دُعاء', 'دعو'),
          ]) {
            expect(entry(key).lemma.text, text, reason: key);
            expect(repo.rootOf(entry(key).lemma)?.letters, root, reason: key);
            final page = store.collectedRoots.where((g) => g.root.letters == root).toList();
            if (root != null) {
              expect(page.single.words.map((e) => e.lemma.key), contains(moved[key] ?? key),
                  reason: key);
            }
          }
        });
      }

      test('a place that is another word by now is kept, and another one opens', () async {
        // Collected at 14:43 هَوَآءٌ, 11:42 يَـٰبُنَىَّ, 33:4 أَدْعِيَآءَكُمْ and 7:22 فَدَلَّىٰهُمَا, which
        // have entries of their own now, and at 4:5 قِيَـٰمًا, which was in قائِم.
        var moved = 0;
        for (final e in store.entries) {
          for (final at in e.sources) {
            if ((await repo.wordAt(at)).lemmaId == e.lemma.id) continue;
            moved++;
            expect(await store.cardLocation(e), isNot(at));
          }
        }
        // In build 3 the word at 7:22 had its own entry already, in build 4 all
        // four of the first. Only the file of build 5 has the word of 4:5.
        expect(moved, switch (build) { 'build-2' => 4, 'build-3' => 3, 'build-4' => 0, _ => 1 });
      });
    });
  }

  // Build 4 saved these at a start in which the backup did not answer. In the
  // first pair the backup has nothing else, in the second one a word that the
  // run before could write there only: that file is kept, and he is told.
  for (final more in [false, true]) {
    final kind = more ? 'more' : 'same';
    test('a save of build 4 that had not seen the backup: $kind', () async {
      final folder = Directory.systemTemp.createTempSync('mufradat-old');
      addTearDown(() => folder.deleteSync(recursive: true));
      final own = Directory('${folder.path}/app')..createSync();
      final shared = Directory('${folder.path}/Documents')..createSync();
      Object? wordsIn(File file) => (jsonDecode(file.readAsStringSync()) as Map)['words'];
      final save = File('$saves/build-4-unseen-$kind.json')
        ..copySync('${own.path}/mufradat.json');
      final backup = File('$saves/build-4-unseen-$kind-backup.json')
        ..copySync('${shared.path}/mufradat-backup.json');
      expect(jsonDecode(save.readAsStringSync()), containsPair('unseen', isA<int>()));
      expect(wordsIn(save), hasLength(6));

      Future<UserStore> open() => UserStore.open(
            repo: repo,
            storage: IoStorage(documents: own, backupFolders: [shared]),
            autosave: false,
          );
      final store = await open();
      await store.flush();
      final next = await open();
      await next.flush();
      for (final s in [store, next]) {
        expect((jsonDecode(s.exportJson()) as Map)['words'], wordsIn(save));
        final kept = s.notice.value?.backupAt;
        expect(kept, more ? isNotNull : isNull);
        if (kept != null) {
          expect(File(kept).readAsStringSync(), backup.readAsStringSync());
        }
      }
      expect(shared.listSync(), hasLength(more ? 2 : 1));
      expect(wordsIn(File('${shared.path}/mufradat-backup.json')), wordsIn(save));
      expect(wordsIn(File('${own.path}/mufradat.json')), wordsIn(save));
    });
  }

  group('a start on the files of build 5', () {
    final today = DateTime(2027, 1, 20);

    /// The words that are to be there, and how many the save had twice, for a
    /// save and the backup beside it.
    ({Map<String, Object?> words, int told}) wanted(String save, String backup) => switch (save) {
          'build-5-unseen' => (words: expected(read(save), _togetherUnseen), told: 3),
          // The backup is ahead: what he did after the save, among it the removal
          // of words, holds.
          'build-5-ahead' => (
              words: {for (final e in _ahead.entries) e.key: jsonDecode(e.value)},
              told: 2,
            ),
          _ => (words: expected(read(save), _together['build-5']!), told: 13),
        };

    /// Removed before the update, and only in an old backup: never to come back.
    const removed = {
      'build-5-behind-backup': ['رِبا|ربو', 'مُنادِي|ندي'],
      'build-5-unseen-backup': ['رِبا|ربو', 'مُنادِي|ندي'],
    };

    for (final (what, save, backup) in [
      ('a backup of the same words, under the old keys', 'build-5', 'build-5-backup'),
      ('a backup one save behind, with words removed since', 'build-5', 'build-5-behind-backup'),
      ('a save that had not seen the backup', 'build-5-unseen', 'build-5-unseen-backup'),
      ('a backup that is ahead of the save', 'build-5-ahead', 'build-5-ahead-backup'),
    ]) {
      // How long the folder takes to give the backup, the first time and then.
      for (final (how, first, later) in [
        ('at once', 0, 0),
        ('after the words are saved', 6, 0),
        ('too late for the first look', 25, 0),
      ]) {
        testWidgets('$what, read $how', (tester) async {
          final disk = _Folder(Duration(seconds: first), Duration(seconds: later))
            ..data = File('$saves/$save.json').readAsStringSync()
            ..backup = File('$saves/$backup.json').readAsStringSync()
            ..settings = File('$saves/build-5-settings.json').readAsStringSync();
          final want = wanted(save, backup);

          Future<void> run(void Function(UserStore) check) async {
            UserStore? store;
            unawaited(UserStore.open(repo: repo, storage: disk, clock: () => today)
                .then((s) => store = s));
            for (var i = 0; i < 90; i++) {
              await tester.pump(const Duration(seconds: 1));
            }
            unawaited(store!.flush());
            await tester.pump(const Duration(seconds: 30));
            check(store!);
            store!.dispose();
            await tester.pump(const Duration(seconds: 30));
          }

          void right(UserStore store) {
            expect((jsonDecode(store.exportJson()) as Map)['words'], want.words);
            // Nothing is said of the backup, and it is not set aside: only the
            // copy of the save is kept.
            expect(disk.kept.keys, ['mufradat-before-merging-2027-01-20.json']);
            expect(disk.kept.values.single, File('$saves/$save.json').readAsStringSync());
            for (final key in removed[backup] ?? const <String>[]) {
              expect((jsonDecode(disk.data!) as Map)['words'], isNot(contains(key)));
            }
            expect((jsonDecode(disk.data!) as Map)['words'], want.words);
            expect((jsonDecode(disk.backup!) as Map)['words'], want.words);
          }

          await run((store) {
            right(store);
            // What was there to read in Settings before, and then this.
            expect(store.notice.value!.toJson(), (jsonDecode(File(
                '$saves/build-5-settings.json').readAsStringSync()) as Map)['notice']);
            store.dismissNotice();
            expect(store.notice.value!.merged, want.told);
            expect(store.notice.value!.backupAt, isNull);
          });
          disk.first = Duration.zero;
          await run(right);
        });
      }
    }

    testWidgets('killed before the folder ever answered, and started again', (tester) async {
      final disk = _Folder(const Duration(days: 1), const Duration(days: 1))
        ..data = File('$saves/build-5.json').readAsStringSync()
        ..backup = File('$saves/build-5-behind-backup.json').readAsStringSync();
      final want = expected(read('build-5'), _together['build-5']!);
      UserStore? store;
      unawaited(UserStore.open(repo: repo, storage: disk, clock: () => today)
          .then((s) => store = s));
      await tester.pump(const Duration(seconds: 20));
      expect((jsonDecode(disk.data!) as Map)['words'], want);
      expect(jsonDecode(disk.data!), contains('unseen'));
      store!.dispose();
      await tester.pump(const Duration(days: 2));

      disk
        ..first = Duration.zero
        ..later = Duration.zero;
      UserStore? next;
      unawaited(UserStore.open(repo: repo, storage: disk, clock: () => today)
          .then((s) => next = s));
      await tester.pump(const Duration(seconds: 60));
      expect((jsonDecode(next!.exportJson()) as Map)['words'], want);
      expect(disk.kept.keys, ['mufradat-before-merging-2027-01-20.json']);
      expect((jsonDecode(disk.backup!) as Map)['words'], want);
      expect(next!.notice.value!.backupAt, isNull);
      next!.dispose();
    });
  });
}

/// A shared folder that takes its time to give the backup.
class _Folder extends MemoryStorage {
  _Folder(this.first, this.later);

  Duration first;
  Duration later;
  int _reads = 0;

  @override
  Future<String?> read([DataCopy copy = DataCopy.primary]) async {
    if (copy == DataCopy.backup) {
      final wait = _reads++ == 0 ? first : later;
      if (wait > Duration.zero) await Future<void>.delayed(wait);
    }
    return super.read(copy);
  }
}

// Written out by hand from the rule: the records of these words that were put
// together. Everything else in a file is as it was, under the key that stays.
const _build2 = <String, String>{
  'مُلاقُوا|لقي':
      r'{"s":"l","r":1,"f":0,"m":0,"n":"note 4 \"مُلاقُوا\"","src":[69020004,11029017,2046004],'
      r'"a":1797753600084,"u":1797753602100,"b":0,"d":1797753600084,"rv":0,"lp":0,"lr":0}',
  'حَسْرَة|حسر':
      r'{"s":"l","r":1,"f":0,"m":0,"n":"note 104 \"حَسْرَتَى\"","src":[39056004,6031013],'
      r'"a":1797753600663,"u":1797753601797,"b":0,"d":1797753600663,"rv":0,"lp":0,"lr":0}',
  'صالُوا|صلي':
      r'{"s":"l","r":1,"f":1,"m":0,"src":[83016003,38059009,37163004],"a":1797753601698,'
      r'"u":1797753601767,"b":0,"d":1797753601698,"rv":0,"lp":0,"lr":0}',
};
const _build3 = <String, String>{
  'مُلاقُوا|لقي':
      r'{"s":"l","r":1,"f":0,"m":0,"n":"note 4 \"مُلاقُوا\"","src":[69020004,11029017,2046004],'
      r'"a":1797753600084,"u":1797753602106,"b":0,"d":1797753600084,"rv":0,"lp":0,"lr":0}',
  'حَسْرَة|حسر':
      r'{"s":"l","r":1,"f":0,"m":0,"n":"note 104 \"حَسْرَتَى\"","src":[39056004,6031013],'
      r'"a":1797753600669,"u":1797753601803,"b":0,"d":1797753600669,"rv":0,"lp":0,"lr":0}',
  'صالُوا|صلي':
      r'{"s":"l","r":1,"f":1,"m":0,"src":[83016003,38059009,37163004],"a":1797753601704,'
      r'"u":1797753601773,"b":0,"d":1797753601704,"rv":0,"lp":0,"lr":0}',
};
const _build4 = <String, String>{
  'مُلاقُوا|لقي':
      r'{"s":"l","r":0,"f":1,"m":0,"n":"note 4 \"مُلاقٍ\"","src":[69020004,2046004,11029017],'
      r'"a":1798200000093,"u":1798200002349,"b":0,"d":1798200000093,"rv":0,"lp":0,"lr":0}',
  'حَسْرَة|حسر':
      r'{"s":"l","r":0,"f":0,"m":1,"n":"note 104 \"حَسْرَة\"","src":[39056004,6031013],'
      r'"a":1798200000762,"u":1798200002022,"b":0,"d":1798200000762,"rv":0,"lp":0,"lr":0}',
  'صالُوا|صلي':
      r'{"s":"l","r":1,"f":0,"m":0,"src":[38059009,83016003,37163004],"a":1798200001911,'
      r'"u":1798200001986,"b":0,"d":1798200001971,"rv":0,"lp":0,"lr":0}',
};
const _build5 = <String, String>{
  'كِتاب|كتب':
      r'{"s":"l","r":0,"f":0,"m":1,"n":"kitab: what is written\n\nmy book, 27:28",'
      r'"src":[2002002,27028002],"a":1798300100000,"u":1798300120000,"b":0,"d":1798300720000,'
      r'"rv":1,"lp":1,"lr":1798300120000}',
  'سَوَّى|سوي':
      r'{"s":"l","r":1,"f":1,"m":1,"src":[4042008,2029013],"a":1798300200000,"u":1798300204000,'
      r'"b":0,"d":1798300200000,"rv":0,"lp":0,"lr":0}',
  'أَغْنَتْ|غني':
      r'{"s":"r","r":1,"f":1,"m":1,"n":"to avail","src":[7048009,3010005],"a":1798300300000,'
      r'"u":1798300321000,"b":0,"d":1798300910000,"rv":1,"lp":1,"lr":1798300310000}',
  'ظالِم|ظلم':
      r'{"s":"l","r":1,"f":1,"m":0,"src":[4097005,2095009],"a":1798300400000,"u":1798300420000,'
      r'"b":0,"d":1798301020000,"rv":1,"lp":1,"lr":1798300420000}',
  'والِد|ولد':
      r'{"s":"l","r":0,"f":0,"m":0,"n":"the two parents","src":[27019015,19014002,14041004,'
      r'4007005,2215009],"a":1798300500000,"u":1798300507000,"b":0,"d":1798300500000,"rv":0,'
      r'"lp":0,"lr":0}',
  'عالِي|علو':
      r'{"s":"l","r":1,"f":0,"m":1,"n":"high up\n\nhaughty","src":[11082005,10083017,23046007],'
      r'"a":1798300600000,"u":1798300640000,"b":0,"d":1798301230000,"rv":1,"lp":1,'
      r'"lr":1798300630000}',
  'مُلاقُوا|لقي':
      r'{"s":"l","r":1,"f":1,"m":1,"n":"they will meet\n\nwill meet you","src":[62008008,'
      r'2046004,69020004],"a":1798300700000,"u":1798300707000,"b":0,"d":1798300700000,"rv":0,'
      r'"lp":0,"lr":0}',
  'امْرِئ|مرأ':
      r'{"s":"l","r":1,"f":0,"m":1,"n":"a man, a person","src":[4176008,19028006],'
      r'"a":1798300800000,"u":1798300821000,"b":0,"d":1798301410000,"rv":1,"lp":1,'
      r'"lr":1798300810000}',
  'صالُوا|صلي':
      r'{"s":"l","r":1,"f":0,"m":0,"src":[38059009,37163004],"a":1798300900000,'
      r'"u":1798300920000,"b":0,"d":1798300900000,"rv":0,"lp":0,"lr":0}',
  'مُهْتَدي|هدي':
      r'{"s":"l","r":1,"f":0,"m":0,"n":"rightly guided","src":[17097005,7178005,2016011],'
      r'"a":1798301000000,"u":1798301020000,"b":0,"d":1798301620000,"rv":1,"lp":1,'
      r'"lr":1798301020000}',
  'داعِي|دعو':
      r'{"s":"l","r":1,"f":1,"m":1,"src":[20108003,2186009],"a":1798301100000,"u":1798700000000,'
      r'"b":1,"d":1798754400000,"rv":1,"lp":0,"lr":1798700000000}',
  'يَتَمَنَّ|مني':
      r'{"s":"r","r":1,"f":1,"m":1,"n":"to wish","src":[2094013,22052011],"a":1798301200000,'
      r'"u":1798301211000,"b":0,"d":1798301200000,"rv":0,"lp":0,"lr":0}',
  'حَسْرَة|حسر':
      r'{"s":"l","r":1,"f":0,"m":1,"n":"sorrow\n\nregret","src":[6031013,2167017,39056004],'
      r'"a":1798301300000,"u":1798301320000,"b":0,"d":1798301910000,"rv":1,"lp":1,'
      r'"lr":1798301310000}',
};
const _together = {
  'build-2': _build2,
  'build-3': _build3,
  'build-4': _build4,
  'build-5': _build5,
};
const _togetherUnseen = <String, String>{
  'حَسْرَة|حسر':
      r'{"s":"l","r":0,"f":0,"m":0,"n":"a regret\n\nalas","src":[6031013,39056004],'
      r'"a":1799300000000,"u":1799301014000,"b":0,"d":1799300000000,"rv":0,"lp":0,"lr":0}',
  'عالِي|علو':
      r'{"s":"l","r":1,"f":0,"m":1,"src":[11082005,10083017],"a":1799300007000,'
      r'"u":1799302017000,"b":0,"d":1799300007000,"rv":0,"lp":0,"lr":0}',
  'غُرْفَة|غرف':
      r'{"s":"l","r":0,"f":0,"m":0,"src":[2249023,34037022],"a":1799302018000,"u":1799302019000,'
      r'"b":0,"d":1799302018000,"rv":0,"lp":0,"lr":0}',
};
// The words of the backup that is ahead of the save of build-5-ahead.
const _ahead = <String, String>{
  'حَسْرَة|حسر':
      r'{"s":"l","r":0,"f":0,"m":0,"n":"regret","src":[2167017],"a":1800300000000,'
      r'"u":1800300011000,"b":0,"d":1800300000000,"rv":0,"lp":0,"lr":0}',
  'صالُوا|صلي':
      r'{"s":"l","r":0,"f":0,"m":0,"src":[37163004,38059009],"a":1800300005000,'
      r'"u":1800300009000,"b":0,"d":1800300005000,"rv":0,"lp":0,"lr":0}',
  'هاد|هدي':
      r'{"s":"l","r":0,"f":0,"m":0,"src":[7186005],"a":1800300010000,"u":1800300010000,"b":0,'
      r'"d":1800300010000,"rv":0,"lp":0,"lr":0}',
};
// What the records said that is not in the word any more, by the line of the
// rule (putTogether in lib/core/user_store.dart) that says why.
const _dropped = <String, Map<String, List<String>>>{
  'build-2': {
  },
  'build-3': {
  },
  'build-4': {
    'State: the learning one was changed after the word was remembered': [
      'صال|صلي state',
    ],
    'Marks: a remembered record has no say in a word that stays in revision': [
      'صال|صلي mark f',
      'صال|صلي mark m',
    ],
  },
  'build-5': {
    'Marks: it was not changed after the other was last reviewed': [
      'كِتابِي|كتب mark r',
      'ظالِم|ظلم mark m',
      'عالي|علو mark f',
      'مُهْتَدي|هدي mark m',
      'مُهْتَدِي|هدي mark f',
      'مُهْتَدِي|هدي mark m',
    ],
    'Review record: all of it from the one reviewed last': [
      'عالِي|علو review',
      'داع|دعو review',
    ],
    'State: the learning one was not changed after the word was remembered': [
      'أَغْنَتْ|غني state',
    ],
    'State: the learning one was changed after the word was remembered': [
      'ظالِم|ظلم state',
      'مُهْتَدِي|هدي state',
      'صال|صلي state',
    ],
    'Marks: a remembered record has no say in a word that stays in revision': [
      'صال|صلي mark f',
      'صال|صلي mark m',
    ],
    'Places: no more than a word keeps': [
      'والِد|ولد place 2180011',
      'والِد|ولد place 2083010',
    ],
  },
};
