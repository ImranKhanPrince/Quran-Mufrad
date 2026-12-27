import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/core/storage_io.dart';

/// The words that the dictionary had two or three times are one each, under one
/// of their old keys (QuranRepo.movedKeys). What was saved under the others is
/// put together: the rule, where documents are read, and what is kept and told
/// when the app's own save had both.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late QuranRepo repo;
  var now = DateTime(2026, 12, 27, 9);
  setUpAll(() async => repo = await QuranRepo.load());
  setUp(() => now = DateTime(2026, 12, 27, 9));

  /// [typed] with the marks in the order of the data: a shadda before its vowel.
  String asStored(String typed) =>
      typed.replaceAllMapped(RegExp('([\u064B-\u0650])\u0651'), (m) => '\u0651${m[1]}');

  Lemma lemma(String key) => repo.lemmaByKey(asStored(key))!;
  String gone(String key) {
    final k = asStored(key);
    expect(repo.movedKeys, contains(k), reason: key);
    return k;
  }

  /// One record as it is saved. [stays] says whether its key is the one that
  /// stays; it is no part of the record.
  Map<String, Object?> rec({
    String s = 'l',
    int r = 0,
    int f = 0,
    int m = 0,
    String n = '',
    List<int> src = const [],
    int a = 1,
    int u = 1,
    int b = 0,
    int d = 1,
    int rv = 0,
    int lp = 0,
    int lr = 0,
  }) =>
      {
        's': s,
        'r': r,
        'f': f,
        'm': m,
        if (n.isNotEmpty) 'n': n,
        'src': src,
        'a': a,
        'u': u,
        'b': b,
        'd': d,
        'rv': rv,
        'lp': lp,
        'lr': lr,
      };

  String document(Map<String, Object?> words, {int savedAt = 1000, Map<String, Object?>? more}) =>
      jsonEncode({
        'app': 'mufradat',
        'schema': 1,
        'savedAt': savedAt,
        ...?more,
        'words': words,
      });

  Map<String, dynamic> decode(String? text) => jsonDecode(text!) as Map<String, dynamic>;
  Map<String, dynamic> wordsIn(String? text) => decode(text)['words'] as Map<String, dynamic>;

  Future<UserStore> open(Storage storage, {bool autosave = false}) =>
      UserStore.open(repo: repo, storage: storage, clock: () => now, autosave: autosave);

  // ------------------------------------------------------------------ the rule

  WordEntry entry(Lemma of, Map<String, Object?> j) => WordEntry(
        lemma: of,
        status: j['s'] == 'r' ? WordStatus.remembered : WordStatus.learning,
        root: j['r'] == 1,
        family: j['f'] == 1,
        meaning: j['m'] == 1,
        note: (j['n'] as String?) ?? '',
        sources: [for (final p in j['src']! as List) WordLoc.unpack(p as int)],
        addedAt: j['a']! as int,
        updatedAt: j['u']! as int,
        sched: Sched(
          box: j['b']! as int,
          due: j['d']! as int,
          reviews: j['rv']! as int,
          lapses: j['lp']! as int,
          last: j['lr']! as int,
        ),
      );

  Map<String, Object?> asRecord(WordEntry e) => rec(
        s: e.status == WordStatus.remembered ? 'r' : 'l',
        r: e.root ? 1 : 0,
        f: e.family ? 1 : 0,
        m: e.meaning ? 1 : 0,
        n: e.note,
        src: [for (final s in e.sources) s.packed],
        a: e.addedAt,
        u: e.updatedAt,
        b: e.sched.box,
        d: e.sched.due,
        rv: e.sched.reviews,
        lp: e.sched.lapses,
        lr: e.sched.last,
      );

  List<List<T>> orders<T>(List<T> of) => of.length < 2
      ? [of]
      : [
          for (final (i, first) in of.indexed)
            for (final rest in orders([...of]..removeAt(i))) [first, ...rest],
        ];

  /// Puts [records] of one word of [of] together in every order; the first one
  /// is under the key that stays unless [stays] is false. Also puts the result
  /// together once more with each of them.
  Map<String, Object?> together(
    Lemma of,
    List<Map<String, Object?>> records, {
    bool stays = true,
  }) {
    final given = [
      for (final (i, record) in records.indexed) (entry: entry(of, record), stays: stays && i == 0),
    ];
    final result = putTogether(given);
    for (final order in orders(given)) {
      expect(asRecord(putTogether(order)), asRecord(result), reason: 'in any order');
    }
    for (final source in given) {
      for (final other in {false, source.stays}) {
        final again = putTogether([(entry: result, stays: true), (entry: source.entry, stays: other)]);
        expect(asRecord(again), asRecord(result), reason: 'with ${asRecord(source.entry)} again');
      }
    }
    return asRecord(result);
  }

  group('the rule', () {
    /// A word with a root and a family, and one with no family.
    Lemma verb() => lemma('سَوَّى|سوي');
    Lemma noun() => lemma('كِتاب|كتب');

    test('the words it is tried on', () {
      expect((verb().hasRoot, verb().hasFamily), (true, true));
      expect((noun().hasRoot, noun().hasFamily), (true, false));
    });

    // Which record leads: the review record shows it.
    for (final (how, records, leader) in [
      (
        'the one reviewed last leads, though another was changed later',
        [rec(u: 90, b: 1, lr: 10), rec(u: 30, b: 2, lr: 20)],
        1,
      ),
      (
        'never reviewed counts as never, however late it was changed',
        [rec(u: 90, b: 1), rec(u: 10, b: 2, lr: 5)],
        1,
      ),
      (
        'reviewed at the same moment: the one changed last',
        [rec(u: 20, b: 1, lr: 10), rec(u: 30, b: 2, lr: 10)],
        1,
      ),
      (
        'changed at the same moment too: the one under the key that stays',
        [rec(u: 30, b: 2, lr: 10), rec(u: 30, b: 1, lr: 10)],
        0,
      ),
    ]) {
      test(how, () {
        expect(together(verb(), records)['b'], records[leader]['b']);
      });
    }

    test('the review record is the leading one, whole, never mixed', () {
      final result = together(verb(), [
        rec(b: 4, d: 900, rv: 9, lp: 3, lr: 50, u: 50),
        rec(b: 1, d: 70, rv: 1, lp: 0, lr: 60, u: 60),
      ]);
      expect(
        [for (final key in ['b', 'd', 'rv', 'lp', 'lr']) result[key]],
        [1, 70, 1, 0, 60],
      );
    });

    test('never reviewed, none of them: the earlier day due, the rest from the leader', () {
      final result = together(verb(), [rec(u: 90, d: 900), rec(u: 10, d: 100)]);
      expect((result['d'], result['lr'], result['u']), (100, 0, 90));
    });

    group('marks', () {
      Object marks(Map<String, Object?> record) =>
          '${record['r']}${record['f']}${record['m']}';

      test('a mark of the leading record is kept', () {
        expect(marks(together(verb(), [rec(r: 1, u: 20, lr: 20), rec(u: 50)])), '100');
      });

      test('a mark of another that was changed after that review is kept', () {
        expect(marks(together(verb(), [rec(u: 20, lr: 20), rec(f: 1, u: 21)])), '010');
      });

      test('one that was not is dropped', () {
        expect(marks(together(verb(), [rec(u: 20, lr: 20), rec(m: 1, u: 19)])), '000');
      });

      test('changed at the very moment of the review is not after it', () {
        expect(marks(together(verb(), [rec(u: 20, lr: 20), rec(m: 1, u: 20)])), '000');
      });

      test('never reviewed, none of them: every mark that either has', () {
        expect(marks(together(verb(), [rec(r: 1, u: 5), rec(f: 1, m: 1, u: 9)])), '111');
        expect(marks(together(verb(), [rec(r: 1, u: 9), rec(m: 1, u: 5)])), '101');
      });
    });

    group('the state', () {
      Map<String, Object?> learning({int lr = 0, int u = 30, int r = 0}) =>
          rec(r: r, u: u, lr: lr);
      Map<String, Object?> retired({int u = 20}) => rec(s: 'r', r: 1, f: 1, m: 1, u: u);
      Object state(Map<String, Object?> record) =>
          '${record['s']}${record['r']}${record['f']}${record['m']}';

      test('both learning, both remembered: that', () {
        expect(state(together(verb(), [learning(u: 30), learning(u: 40)])), 'l000');
        expect(state(together(verb(), [retired(u: 30), retired(u: 40)])), 'r111');
      });

      test('learning reviewed after the word was remembered: learning', () {
        final result = together(verb(), [learning(lr: 30), retired()]);
        // The marks go by the rule for marks: that was before the review.
        expect(state(result), 'l000');
      });

      test('learning, and not changed since the word was remembered: remembered, with every mark',
          () {
        expect(state(together(verb(), [learning(lr: 10, u: 15), retired()])), 'r111');
        expect(state(together(verb(), [learning(u: 10), retired()])), 'r111',
            reason: 'never reviewed');
        expect(state(together(verb(), [learning(lr: 20, u: 20), retired()])), 'r111',
            reason: 'at the very moment');
      });

      test('put back into revision after the other entry was remembered: learning, as it was there',
          () {
        // What a build writes when a mark is taken off a remembered word: learning,
        // never reviewed, changed now. The remembered record has every mark and an
        // old review record, and neither is taken over.
        final result = together(verb(), [
          rec(r: 1, f: 1, u: 300, d: 300),
          rec(s: 'r', r: 1, f: 1, m: 1, u: 100, lr: 90, b: 4, d: 900, rv: 6),
        ]);
        expect(state(result), 'l110');
        expect([for (final key in ['b', 'd', 'rv', 'lr']) result[key]], [0, 300, 0, 0]);
        expect(result['u'], 300);
      });

      test('collected, or only its note changed, after the other entry was remembered: learning',
          () {
        expect(state(together(verb(), [learning(u: 21), retired()])), 'l000');
        expect(state(together(verb(), [learning(lr: 10, u: 40, r: 1), retired()])), 'l100');
      });

      test('three records: the learning ones are put together, the remembered one has no say', () {
        final result = together(verb(), [
          rec(r: 1, u: 50, lr: 50, b: 2, d: 500, rv: 3),
          rec(s: 'r', r: 1, f: 1, m: 1, u: 100, lr: 95, b: 5, d: 950, rv: 9),
          rec(f: 1, u: 300, d: 310),
        ]);
        // The one reviewed last of the two leads; the other was changed since.
        expect(state(result), 'l110');
        expect([for (final key in ['b', 'd', 'rv', 'lr']) result[key]], [2, 500, 3, 50]);
      });

      test('every mark that applies: not the family of a word that has none', () {
        final result = together(noun(), [learning(), rec(s: 'r', r: 1, m: 1, u: 40)]);
        expect(state(result), 'r101');
      });
    });

    test('places: those of the record changed last first, none twice', () {
      final result = together(verb(), [
        rec(u: 20, src: [1001001, 1001002]),
        rec(u: 30, src: [1001003, 1001001]),
      ]);
      expect(result['src'], [1001003, 1001001, 1001002]);
    });

    test('places: no more than a word keeps', () {
      final result = together(verb(), [
        rec(u: 30, src: [1001001, 1001002, 1001003]),
        rec(u: 20, src: [1001004, 1001005, 1001006, 1001007]),
      ]);
      expect(result['src'], [1001001, 1001002, 1001003, 1001004, 1001005]);
    });

    for (final (how, a, b, note) in [
      ('only one has a note', '', 'mine', 'mine'),
      ('one holds the other: the longer', 'a book', 'a book, writing', 'a book, writing'),
      ('both, the one collected first on top', 'later', 'first', 'first\n\nlater'),
    ]) {
      test('notes: $how', () {
        // The second one was collected first; the first one was changed later.
        final result = together(verb(), [rec(n: a, a: 10, u: 90), rec(n: b, a: 5, u: 20)]);
        expect(result['n'] ?? '', note);
      });
    }

    test('collected at the earlier time, changed at the later', () {
      final result = together(verb(), [rec(a: 7, u: 30), rec(a: 3, u: 20)]);
      expect((result['a'], result['u']), (3, 30));
    });

    test('three records', () {
      final records = [
        rec(r: 1, n: 'a', src: [1001001], a: 3, u: 10, lr: 10, b: 1, d: 100, rv: 1),
        rec(s: 'r', r: 1, f: 1, m: 1, n: 'b', src: [1001002], a: 2, u: 20),
        rec(n: 'c', src: [1001003], a: 1, u: 30, lr: 30, b: 2, d: 300, rv: 2),
      ];
      expect(
        together(verb(), records, stays: false),
        rec(n: 'c\n\nb\n\na', src: [1001003, 1001002, 1001001], a: 1, u: 30, lr: 30, b: 2, d: 300, rv: 2),
      );
      // The same, never reviewed: every mark, the earliest day.
      expect(
        together(verb(), [
          rec(r: 1, u: 10, d: 500),
          rec(f: 1, u: 20, d: 100),
          rec(m: 1, u: 30, d: 300),
        ]),
        rec(r: 1, f: 1, m: 1, u: 30, d: 100),
      );
    });

    test('any records at all: the order never matters, and doing it twice changes nothing', () {
      final random = math.Random(5);
      int pick(int below) => random.nextInt(below);
      // Few values, so that ties and notes that hold one another are frequent.
      Map<String, Object?> any() {
        final s = pick(3) == 0 ? 'r' : 'l';
        return rec(
          s: s,
          r: pick(2),
          f: pick(2),
          m: pick(2),
          n: const ['', 'a', 'b', 'ab', 'a\n\nb'][pick(5)],
          src: {for (var i = pick(5); i > 0; i--) 1001001 + pick(8)}.toList(),
          a: pick(4),
          u: pick(4),
          b: pick(3),
          d: pick(4),
          rv: pick(3),
          lp: pick(3),
          lr: pick(2) * pick(4),
        );
      }

      for (var n = 0; n < 4000; n++) {
        final records = [for (var i = 2 + pick(2); i > 0; i--) any()];
        final result = together(verb(), records, stays: pick(2) == 0);
        for (final record in records) {
          expect(result['n'] ?? '', contains(record['n'] ?? ''), reason: '$records');
        }
      }
    });
  });

  // ------------------------------------------------------------------- reading

  group('read under the keys that stay', () {
    late MemoryStorage disk;

    /// A word of each kind: under the key that went only, under both, under
    /// three, one that never moved, and one the dictionary does not know.
    Map<String, Object?> old() => {
          gone('تُسَوَّى|سوي'): rec(n: 'only the old one', u: 5),
          asStored('أَغْنَتْ|غني'): rec(r: 1, u: 4, a: 2),
          gone('أَغْنَى|غني'): rec(m: 1, u: 3, a: 3),
          gone('عالي|علو'): rec(n: 'x', u: 7),
          gone('عال|علو'): rec(n: 'y', u: 6, a: 2),
          asStored('عالِي|علو'): rec(n: 'z', u: 8, a: 3),
          asStored('كِتاب|كتب'): rec(u: 2),
          'كلمة|ءءء': {'s': 'l', 'n': 'unknown'},
        };
    Set<String> stays() => {
          for (final key in ['سَوَّى|سوي', 'أَغْنَتْ|غني', 'عالِي|علو', 'كِتاب|كتب', 'كلمة|ءءء'])
            asStored(key),
        };

    setUp(() => disk = MemoryStorage(document(old())));

    test('a start: one entry each, and only keys that stay in what is written', () async {
      final store = await open(disk);
      expect({for (final e in store.entries) e.lemma.key}, stays().difference({'كلمة|ءءء'}));
      expect(store.collectedCount, 4);
      expect(store.entryOf(lemma('سَوَّى|سوي'))!.note, 'only the old one');
      expect(store.markOf(lemma('أَغْنَتْ|غني')).root, isTrue);
      expect(store.markOf(lemma('أَغْنَتْ|غني')).meaning, isTrue);
      // By when each was collected.
      expect(store.entryOf(lemma('عالِي|علو'))!.note, 'x\n\ny\n\nz');
      expect(wordsIn(store.exportJson()).keys.toSet(), stays());
      await store.flush();
      for (final text in [disk.data, disk.backup]) {
        expect(wordsIn(text).keys.toSet(), stays());
      }
      expect(wordsIn(disk.data)['كلمة|ءءء'], {'s': 'l', 'n': 'unknown'});
    });

    test('a damaged record under a key that went is kept as it is', () async {
      disk = MemoryStorage(document({
        gone('أَغْنَى|غني'): 'broken',
        asStored('أَغْنَتْ|غني'): rec(n: 'good'),
      }));
      final store = await open(disk);
      expect(store.entryOf(lemma('أَغْنَتْ|غني'))!.note, 'good');
      await store.flush();
      expect(decode(disk.data)['unreadable'],
          {'words': {gone('أَغْنَى|غني'): 'broken'}});
      expect(store.notice.value!.records, 1);
    });

    test('words read from the backup, because there is no save', () async {
      disk = MemoryStorage()..backup = document(old());
      final store = await open(disk);
      expect(store.collectedCount, 4);
      expect(store.notice.value!.from, DataCopy.backup);
      await store.flush();
      expect(wordsIn(disk.data).keys.toSet(), stays());
      expect(disk.kept.values, contains(document(old())), reason: 'as it was');
    });

    test('a file to import is counted and put together before he says yes', () async {
      final store = await open(MemoryStorage());
      final file = document(old());
      expect(UserStore.inspectBackup(file), 5);
      expect(store.importJson(file), 5);
      expect(wordsIn(store.exportJson()).keys.toSet(), stays());
      expect(store.collectedCount, 4);
      // A file of this kind asks for no copy: the app's own words were not in it.
      expect(store.notice.value, isNull);
    });

    test('an imported file is folded first, then the rules of Import apply', () async {
      final store = await open(MemoryStorage());
      final word = lemma('أَغْنَتْ|غني');
      store.setNote(word, 'mine');
      final file = document({
        gone('أَغْنَى|غني'): rec(r: 1, n: 'old', u: 3),
        asStored('أَغْنَتْ|غني'): rec(m: 1, n: 'new', u: 4, a: 2),
      });
      store.importJson(file);
      // Mine was changed later, so it wins; both notes are kept.
      expect(store.markOf(word).root, isFalse);
      expect(store.entryOf(word)!.note, 'mine\n\nold\n\nnew');
      store.importJson(file, merge: false);
      expect((store.markOf(word).root, store.markOf(word).meaning), (true, true));
      expect(store.entryOf(word)!.note, 'old\n\nnew');
    });

    test('a word of another window, saved under keys that went', () async {
      final other = _OtherWindow();
      final store = await open(other);
      store.collect(lemma('كِتاب|كتب'));
      await store.flush();
      other.theirs = document(old(), savedAt: now.millisecondsSinceEpoch + 5000);
      store.collect(lemma('آمَنَ|أمن'));
      await store.flush();
      expect(wordsIn(other.data).keys.toSet(),
          {...stays(), asStored('آمَنَ|أمن')});
    });

    test('a step of the past that names a key that went finds its word', () async {
      // At the start of an earlier run only أَغْنَتْ was there. Then أَغْنَى was
      // collected, and the backup, written from the first state with one word
      // more, comes now. Had the states been put together before they are
      // built, the earlier one would hold what was added after it, the backup
      // would seem to have taken that away, and it would be lost.
      final stays = asStored('أَغْنَتْ|غني');
      final first = rec(n: 'first', u: 5);
      final added = rec(r: 1, n: 'added', u: 20, a: 2);
      disk = MemoryStorage(document(
        {stays: first, gone('أَغْنَى|غني'): added},
        savedAt: 3000,
        more: {
          'unseen': [
            {
              'savedAt': 2000,
              'missed': true,
              'words': {gone('أَغْنَى|غني'): null},
              'rootNotes': <String, Object?>{},
              'familyNotes': <String, Object?>{},
            },
          ],
        },
      ))
        ..backup = document({stays: first, asStored('كِتاب|كتب'): rec(u: 8)},
            savedAt: 2500, more: {'after': 2000});
      final store = await open(disk);
      await store.flush();
      expect(store.markOf(lemma(stays)).root, isTrue);
      expect(store.entryOf(lemma(stays))!.note, 'first\n\nadded');
      expect(store.entryOf(lemma('كِتاب|كتب')), isNotNull);
    });

    // At an earlier start both records were there. Since then one side removed
    // both, and the other only one of them: none is left, as if they were still
    // two words.
    for (final (who, save, backup) in [
      ('the save removed both, the backup one', false, true),
      ('the backup removed both, the save one', true, false),
    ]) {
      test('$who: the word stays removed', () async {
        final stays = asStored('أَغْنَتْ|غني');
        final both = {
          stays: rec(n: 'one', u: 5),
          gone('أَغْنَى|غني'): rec(n: 'two', u: 6),
        };
        Map<String, Object?> onlyOne(bool has) => {
              if (has) stays: rec(n: 'one', u: 5),
              asStored('كِتاب|كتب'): rec(),
            };
        disk = MemoryStorage(document(onlyOne(save), savedAt: 3000, more: {
          'unseen': [
            {
              'savedAt': 2000,
              'missed': true,
              'words': {...both, if (save) stays: both[stays], asStored('كِتاب|كتب'): null},
              'rootNotes': <String, Object?>{},
              'familyNotes': <String, Object?>{},
            },
          ],
        }))
          ..backup = document(onlyOne(backup), savedAt: 2500);
        final store = await open(disk);
        await store.flush();
        expect(store.entryOf(lemma(stays)), isNull);
        expect(store.collectedCount, 1);
      });
    }

    test('a backup that has one of the two records, as it was, is no news', () async {
      final stays = asStored('أَغْنَتْ|غني');
      final one = rec(r: 1, u: 5);
      disk = MemoryStorage(document(
        {stays: one, gone('أَغْنَى|غني'): rec(m: 1, u: 20)},
        savedAt: 3000,
        more: {
          'unseen': [
            {
              'savedAt': 1000,
              'words': {stays: null, gone('أَغْنَى|غني'): null},
              'rootNotes': <String, Object?>{},
              'familyNotes': <String, Object?>{},
            },
          ],
        },
      ))
        ..backup = document({stays: one}, savedAt: 2000);
      final store = await open(disk);
      await store.flush();
      // Only that the two are one: no word of the backup, and none set aside.
      expect(store.notice.value!.backupAt, isNull);
      expect(store.notice.value!.merged, 1);
      expect(disk.kept.keys, [startsWith('mufradat-before-merging')]);
      expect((store.markOf(lemma(stays)).root, store.markOf(lemma(stays)).meaning), (true, true));
    });

    test('words that only an earlier state has: kept, but nothing said of the pair', () async {
      // The backup has a record that is absorbed, and two words that the save
      // had at an earlier start and has no more. The words cannot be saved, so
      // that start is still in the file when the backup is about to be written.
      final stays = asStored('أَغْنَتْ|غني');
      final b = asStored('كِتاب|كتب'), c = asStored('آمَنَ|أمن');
      final one = rec(r: 1, u: 5);
      disk = _CannotSave(document(
        {stays: one, gone('أَغْنَى|غني'): rec(m: 1, u: 20)},
        savedAt: 3000,
        more: {
          'unseen': [
            {
              'savedAt': 1000,
              'words': {gone('أَغْنَى|غني'): null, b: rec(n: 'b'), c: rec(n: 'c')},
              'rootNotes': <String, Object?>{},
              'familyNotes': <String, Object?>{},
            },
          ],
        },
      ))
        ..backup = document({stays: one, b: rec(n: 'b'), c: rec(n: 'c')}, savedAt: 2000);
      final store = await open(disk);
      await store.flush();
      expect(disk.kept.keys, contains(startsWith('mufradat-backup-')), reason: 'fewer words here');
      expect(store.notice.value!.backupAt, isNull, reason: 'nothing that never was here');
    });

    test('a backup is not set aside for counting both records as words', () async {
      final words = {
        for (final MapEntry(:key, :value) in repo.movedKeys.entries) ...{
          key: rec(u: 2),
          value: rec(u: 1),
        },
      };
      disk = MemoryStorage(document(words))..backup = document(words);
      final store = await open(disk);
      final one = repo.movedKeys.values.toSet().length;
      expect(one, 38);
      expect(store.collectedCount, one);
      await store.flush();
      expect(disk.kept.keys, [startsWith('mufradat-before-merging')]);
      expect(wordsIn(disk.backup), hasLength(one));
    });
  });

  // ------------------------------------------------------- the copy and telling

  group('the copy and the telling', () {
    /// A save with two records of one word, another that needs none, and a word
    /// with a spacing that writing it again would not keep.
    String twice() => ' ${document({
          asStored('أَغْنَتْ|غني'): rec(r: 1, u: 5),
          gone('أَغْنَى|غني'): rec(m: 1, u: 6),
          gone('تُسَوَّى|سوي'): rec(u: 1),
        }).replaceFirst(',"words"', ' ,\n  "words"')}\n';

    group('on a phone', () {
      late Directory root, documents, public;
      late File primary;

      setUp(() {
        root = Directory.systemTemp.createTempSync('mufradat-merged');
        documents = Directory('${root.path}/app')..createSync();
        public = Directory('${root.path}/Documents/Mufradat')..createSync(recursive: true);
        primary = File('${documents.path}/mufradat.json')..writeAsStringSync(twice());
        File('${public.path}/mufradat-backup.json').writeAsStringSync(twice());
      });
      tearDown(() => root.deleteSync(recursive: true));

      Future<UserStore> start() => open(IoStorage(documents: documents, backupFolders: [public]));
      List<String> names(Directory folder) =>
          [for (final f in folder.listSync()) f.uri.pathSegments.last]..sort();

      test('the file is kept as it was, byte for byte, where he can reach it', () async {
        final before = primary.readAsBytesSync();
        final store = await start();
        const name = 'mufradat-before-merging-2026-12-27.json';
        final own = File('${documents.path}/$name');
        expect(own.readAsBytesSync(), before);
        expect(primary.readAsBytesSync(), before, reason: 'nothing is written yet');
        await store.flush();
        expect(primary.readAsBytesSync(), isNot(before));
        final shared = File('${public.path}/$name');
        expect(shared.readAsBytesSync(), before);
        expect(own.readAsBytesSync(), before, reason: 'the private copy stays');
        expect(store.notice.value!.mergedCopy, shared.path);
        expect(names(public), ['mufradat-backup.json', name]);
        expect(documents.listSync().where((f) => f.path.endsWith('.tmp')), isEmpty);
        final again = await start();
        expect(again.notice.value!.mergedCopy, shared.path);
        await again.flush();
        expect(names(public), ['mufradat-backup.json', name], reason: 'no second copy');
      });

      test('a name that is taken is left alone', () async {
        final taken = File('${documents.path}/mufradat-before-merging-2026-12-27.json')
          ..writeAsStringSync('an earlier one');
        await (await start()).flush();
        expect(taken.readAsStringSync(), 'an earlier one');
        expect(File('${documents.path}/mufradat-before-merging-2026-12-27-2.json').readAsStringSync(),
            twice());
      });
    });

    late _Disk disk;
    setUp(() => disk = _Disk(twice()));

    test('nothing is written before the copy, and the telling before the words', () async {
      final store = await open(disk);
      expect(disk.log, ['keep primary']);
      await store.flush();
      expect(disk.log.take(3), ['keep primary', 'settings', 'words']);
    });

    test('it is told until he taps OK, also if the app is closed before', () async {
      var store = await open(disk);
      final notice = store.notice.value!;
      expect((notice.from, notice.merged, notice.records), (DataCopy.primary, 1, 0));
      expect(notice.mergedCopy, 'mufradat-before-merging-2026-12-27.json');
      expect(disk.kept[notice.mergedCopy], twice());
      // Closed as soon as the words are saved, without a word to the store.
      await store.flush();
      store.dispose();
      store = await open(disk);
      // By now the copy is in the folder as well, and that is the one named.
      expect(
        (store.notice.value!.merged, store.notice.value!.mergedCopy),
        (notice.merged, 'folder/${notice.mergedCopy}'),
      );
      store.dismissNotice();
      expect(store.notice.value, isNull);
      await store.flush();
      for (var start = 0; start < 2; start++) {
        final again = await open(disk);
        expect(again.notice.value, isNull);
        await again.flush();
      }
      expect(disk.kept, hasLength(1));
    });

    test('only one of a group: no copy and no telling', () async {
      disk = _Disk(document({gone('أَغْنَى|غني'): rec(), gone('تُسَوَّى|سوي'): rec()}));
      final store = await open(disk);
      await store.flush();
      expect(store.notice.value, isNull);
      expect(disk.kept, isEmpty);
      expect(disk.log, isNot(contains('keep primary')));
      expect(disk.settings ?? '', isNot(contains('merged')));
    });

    test('a copy that cannot be written: put together all the same, told without a place',
        () async {
      disk.noCopy = true;
      final store = await open(disk);
      expect((store.notice.value!.merged, store.notice.value!.mergedCopy), (1, null));
      await store.flush();
      expect(wordsIn(disk.data), hasLength(2));
      final again = await open(disk);
      expect((again.notice.value!.merged, again.notice.value!.mergedCopy), (1, null));
    });

    test('the words could not be saved: the next start finds the same file, and keeps one copy',
        () async {
      disk.full = true;
      await (await open(disk)).flush();
      expect(disk.data, twice());
      disk.full = false;
      final store = await open(disk);
      expect(disk.kept, hasLength(1));
      expect(store.notice.value!.merged, 1);
      await store.flush();
      expect(wordsIn(disk.data), hasLength(2));
      expect(disk.kept, hasLength(1));
    });

    test('a copy that failed is tried again while the file is still there', () async {
      disk
        ..full = true
        ..noCopy = true;
      var store = await open(disk);
      store.dismissNotice();
      await store.flush();
      disk
        ..full = false
        ..noCopy = false;
      store = await open(disk);
      expect(disk.kept.values, [twice()]);
      expect(store.notice.value, isNull, reason: 'he has read it');
    });

    testWidgets('a copy that never ends does not hold up the words for ever', (tester) async {
      disk.copyNeverEnds = true;
      UserStore? store;
      unawaited(open(disk).then((s) => store = s));
      await tester.pump(const Duration(seconds: 11));
      expect((store!.notice.value!.merged, store!.notice.value!.mergedCopy), (1, null));
      expect(store!.collectedCount, 2);
      store!.dispose();
    });

    test('a copy that could not be put into the folder goes there at a later start', () async {
      disk.folderShut = true;
      var store = await open(disk);
      await store.flush();
      expect(store.notice.value!.mergedCopy, 'mufradat-before-merging-2026-12-27.json');
      disk.folderShut = false;
      store = await open(disk);
      await store.flush();
      expect(store.notice.value!.mergedCopy, 'folder/mufradat-before-merging-2026-12-27.json');
      expect((await open(disk)).notice.value!.mergedCopy,
          'folder/mufradat-before-merging-2026-12-27.json');
    });

    test('a damaged record is told first, then this', () async {
      disk = _Disk(document({
        asStored('أَغْنَتْ|غني'): rec(),
        gone('أَغْنَى|غني'): rec(),
        asStored('كِتاب|كتب'): 'broken',
      }));
      var store = await open(disk);
      expect((store.notice.value!.records, store.notice.value!.merged), (1, 0));
      store.dismissNotice();
      expect((store.notice.value!.records, store.notice.value!.merged), (0, 1));
      await store.flush();
      store = await open(disk);
      expect(store.notice.value!.merged, 1);
      store.dismissNotice();
      expect(store.notice.value, isNull);
    });

    test('read in one browser tab, it is read in the other', () async {
      final browser = _Browser(twice());
      final a = await open(_Tab(browser));
      await a.flush();
      final b = await open(_Tab(browser));
      expect((a.notice.value!.merged, b.notice.value!.merged), (1, 1));
      b.dismissNotice();
      await b.flush();
      await Future<void>.delayed(Duration.zero);
      expect(a.notice.value, isNull);
      // Nothing that the first one saves after this brings it back.
      a.updateSettings((s) => s.copyWith(showGloss: true));
      await a.flush();
      expect((await open(_Tab(browser))).notice.value, isNull);
      a.dispose();
      b.dispose();
    });

    test('OK that a tab could not save yet is not undone by the other tab', () async {
      final browser = _Browser(twice());
      final a = await open(_Tab(browser));
      await a.flush();
      final own = _Tab(browser);
      final b = await open(own);
      own.settingsBroken = true;
      b.dismissNotice();
      await b.flush();
      a.updateSettings((s) => s.copyWith(showGloss: true));
      await a.flush();
      await Future<void>.delayed(Duration.zero);
      expect(b.notice.value, isNull);
      own.settingsBroken = false;
      await b.flush();
      expect((await open(_Tab(browser))).notice.value, isNull);
      a.dispose();
      b.dispose();
    });

    test('an import does not put it away: he has not read it', () async {
      final store = await open(disk);
      store.importJson(document({asStored('كِتاب|كتب'): rec()}));
      expect(store.notice.value!.merged, 1);
    });
  });
}

/// Notes the calls that write, can fail to copy and be full.
class _Disk extends MemoryStorage {
  _Disk(super.data);

  final List<String> log = [];
  bool noCopy = false;
  bool full = false;
  bool copyNeverEnds = false;

  /// Nothing can be put into the folder that others can reach.
  bool folderShut = false;

  @override
  Future<String?> keepCopy(DataCopy copy, String name) {
    if (noCopy) throw Exception('no space');
    if (copyNeverEnds) return Completer<String?>().future;
    log.add('keep ${copy.name}');
    return super.keepCopy(copy, name);
  }

  @override
  Future<String> copyReachable(String path) async =>
      folderShut ? path : (path.startsWith('folder/') ? path : 'folder/$path');

  @override
  Future<void> write(String data) {
    if (full) throw Exception('no space');
    log.add('words');
    return super.write(data);
  }

  @override
  Future<void> writeSettings(String data) {
    log.add('settings');
    return super.writeSettings(data);
  }

  @override
  Future<BackupResult?> writeBackup(String data) {
    log.add('backup');
    return super.writeBackup(data);
  }

  @override
  Future<String?> setAside(DataCopy copy, String name) {
    log.add('set aside ${copy.name}');
    return super.setAside(copy, name);
  }
}

/// The words cannot be written.
class _CannotSave extends MemoryStorage {
  _CannotSave(super.data);

  @override
  Future<void> write(String data) => throw Exception('no space');
}

/// Another window writes [theirs] once, between two writes of this one.
class _OtherWindow extends MemoryStorage {
  String? theirs;

  @override
  Future<({String? base, String text})?> takeChanged() async {
    final text = theirs;
    if (text == null) return null;
    theirs = null;
    return (base: data, text: text);
  }
}

/// What the tabs of one browser share.
class _Browser {
  _Browser(this.words);

  String? words;
  String? settings;
  final written = StreamController<(_Tab, ChangedElsewhere)>.broadcast();
}

/// One tab, like the storage of the web build.
class _Tab extends MemoryStorage {
  _Tab(this.browser);

  final _Browser browser;
  String? _seen;
  bool settingsBroken = false;

  @override
  Future<String?> read([DataCopy copy = DataCopy.primary]) async =>
      copy == DataCopy.primary ? _seen = browser.words : null;

  @override
  Future<void> write(String data) async {
    browser.words = _seen = data;
    browser.written.add((this, ChangedElsewhere.words));
  }

  @override
  Future<String?> keepCopy(DataCopy copy, String name) async => '$name.json';

  @override
  Future<String?> readSettings() async => browser.settings;

  @override
  Future<void> writeSettings(String data) async {
    if (settingsBroken) throw Exception('no space');
    browser.settings = data;
    browser.written.add((this, ChangedElsewhere.settings));
  }

  @override
  Future<BackupResult?> writeBackup(String data) async => null;

  @override
  Stream<ChangedElsewhere> get changedElsewhere =>
      browser.written.stream.where((e) => e.$1 != this).map((e) => e.$2);

  @override
  Future<({String? base, String text})?> takeChanged() async {
    final (base, text) = (_seen, browser.words);
    if (text == null || text == base) return null;
    _seen = text;
    return (base: base, text: text);
  }
}
