import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/core/review_log.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late QuranRepo repo;
  late Lemma a, b;
  setUpAll(() async {
    repo = await QuranRepo.load();
    a = repo.lemmaByKey('آمَنَ|أمن')!;
    b = repo.lemmaByKey('كِتاب|كتب')!;
  });

  bool all(String _) => true;
  ReviewLog read(Object? json) => ReviewLog.read(jsonDecode(jsonEncode(json)), (key) => key);
  String text(ReviewLog log) {
    final json = jsonDecode(jsonEncode(log.toJson(all))) as Map<String, dynamic>? ?? {};
    Object? sorted(Object? v) => v is Map
        ? {for (final k in v.keys.toList()..sort()) k: sorted(v[k])}
        : v;
    return jsonEncode(sorted(json));
  }

  group('the log', () {
    ReviewLog random(Random r) => read({
          'days': {
            for (var n = r.nextInt(6); n > 0; n--)
              '2027-01-0${1 + r.nextInt(8)}': {
                for (var m = 1 + r.nextInt(3); m > 0; m--)
                  'run${r.nextInt(5)}': () {
                    final known = r.nextInt(4), later = known + r.nextInt(4);
                    return [later + 1 + r.nextInt(4), later, known];
                  }(),
              },
          },
          'answers': {
            for (var n = r.nextInt(4); n > 0; n--)
              'w${r.nextInt(4)}': [for (var m = r.nextInt(7); m > 0; m--) 1 + r.nextInt(40)],
          },
        });

    test('the order never matters, and twice is once', () {
      for (var seed = 0; seed < 5000; seed++) {
        final r = Random(seed);
        final logs = [random(r), random(r), random(r)];
        ReviewLog of(List<int> order) {
          final log = ReviewLog();
          for (final i in order) {
            log.unite(read(logs[i].toJson(all)));
          }
          return log;
        }
        ReviewLog united(ReviewLog x, ReviewLog y) => read(x.toJson(all))..unite(y);

        final one = text(of([0, 1, 2]));
        for (final order in [[2, 1, 0], [1, 0, 2, 1], [0, 0, 2, 1, 2]]) {
          expect(text(of(order)), one, reason: '$seed $order');
        }
        expect(text(united(logs[0], united(logs[1], logs[2]))), one);
        final whole = of([0, 1, 2]);
        expect(whole.unite(logs[1]), isFalse);
        for (final log in logs) {
          expect(log.hasMoreThan(whole, all), isFalse);
          expect(united(log, whole).hasMoreThan(whole, all), isFalse);
        }
      }
    });

    test('cut at its bounds before or after: the same', () {
      for (var seed = 0; seed < 60; seed++) {
        final r = Random(seed);
        Object big() => {
              'days': {
                for (var n = 0; n < 500; n++)
                  DateTime.utc(2026, 1, 1 + r.nextInt(700)).toIso8601String().substring(0, 10): {
                    for (var m = 1 + r.nextInt(seed.isEven ? 3 : 12); m > 0; m--)
                      'r${r.nextInt(99)}': [1 + r.nextInt(9), 0, 0],
                  },
              },
            };
        final logs = [for (var i = 0; i < 3; i++) big()];
        String of(List<int> order) {
          final log = ReviewLog();
          for (final i in order) {
            log.unite(read(logs[i]));
          }
          final days = (log.toJson(all)!['days'] as Map).cast<String, Map<String, Object?>>();
          expect(days.length, lessThanOrEqualTo(400));
          return text(log);
        }

        expect(of([2, 1, 0]), of([0, 1, 2]), reason: '$seed');
        expect(of([1, 2, 0, 1]), of([0, 1, 2]), reason: '$seed');
      }
    });

    test('what is broken is left out, and the rest is there', () {
      for (final junk in [null, 7, 'x', [], {'days': 3, 'answers': []}]) {
        expect(read(junk).toJson(all), isNull);
      }
      final log = read({
        'days': {
          '2027-01-02': {
            'ok': [3, 2, 1],
            'more': [3, 2, 1, 9],
            'less': [1, 2, 0], 'text': ['3', 2, 1], 'short': [3], 'none': null, 'minus': [1, 0, -1],
          },
          '2027-02-31': {'x': [1, 0, 0]}, 'today': {'x': [1, 0, 0]}, '2027-01-03': 4,
        },
        'answers': {'w': [8, 'x', null, -3, 0, 16, 16], 'v': 'x', 'u': []},
        'later': 1,
      });
      expect(log.toJson(all), {
        'days': {'2027-01-02': {'ok': [3, 2, 1], 'more': [3, 2, 1]}},
        'answers': {'w': [8, 16]},
      });
    });

    test('a number that is no time, and a count that is none, are left out', () {
      const at = 1798470360; // seconds
      final log = ReviewLog.read({
        'days': {
          '2027-01-02': {
            'ok': [2, 1, 1],
            'huge': [2000000, 0, 0],
          },
        },
        'answers': {
          // The largest whole number of a browser, a time in milliseconds, a
          // sound answer, and two that are not above nothing.
          'w': [9007199254740991, at * 1000 * 8 + 7, at * 8 + 5, -3, 0],
        },
      }, (key) => key);
      expect(log.answers('w').single, (
        at: DateTime.fromMillisecondsSinceEpoch(at * 1000),
        root: true,
        family: false,
        meaning: true,
      ));
      expect(log.toJson((_) => true), {
        'days': {
          '2027-01-02': {
            'ok': [2, 1, 1],
          },
        },
        'answers': {
          'w': [at * 8 + 5],
        },
      });
    });

    test('a study day begins at four', () {
      expect(studyDayOf(DateTime(2027, 1, 2, 3, 59)), DateTime(2027, 1, 1));
      expect(studyDayOf(DateTime(2027, 1, 2, 4)), DateTime(2027, 1, 2));
      expect(studyDayOf(DateTime(2027, 1, 1, 1)), DateTime(2026, 12, 31));
    });
  });

  group('the store', () {
    var now = DateTime(2027, 1, 2, 10);
    setUp(() => now = DateTime(2027, 1, 2, 10));
    Future<UserStore> open(Storage storage) =>
        UserStore.open(repo: repo, storage: storage, clock: () => now, autosave: false);
    void grade(UserStore s, Lemma l, [bool known = true]) {
      s.grade(l, root: known, family: known, meaning: known);
      now = now.add(const Duration(seconds: 20));
    }
    int count(UserStore s) => s.reviewDays().fold(0, (n, d) => n + d.reviews);

    test('counts only what is graded', () async {
      final s = await open(MemoryStorage());
      s.collect(a);
      s.setRemembered(a, true);
      s.restore(a, null);
      expect(s.exportJson(), isNot(contains('reviewLog')));
      expect([...s.reviewDays(), ?s.firstReviewDay, ...s.lastAnswers(a)], isEmpty);
      grade(s, a, false);
      now = now.add(const Duration(minutes: 11));
      grade(s, a);
      expect(s.reviewDays().single, (day: DateTime(2027, 1, 2), reviews: 2, later: 0, laterKnown: 0));
      now = DateTime(2027, 1, 3, 3, 59);
      grade(s, a);
      expect(s.reviewDays().single.later, 0);
      now = DateTime(2027, 1, 3, 9);
      grade(s, a, false);
      grade(s, a);
      expect(s.reviewDays().last, (day: DateTime(2027, 1, 3), reviews: 2, later: 1, laterKnown: 0));
      grade(s, a);
      final answers = s.lastAnswers(a);
      expect(answers, hasLength(5));
      expect([for (final x in answers) x.meaning], [true, true, false, true, true]);
      s.setRemembered(a, true);
      s.setRemembered(a, false);
      expect(s.lastAnswers(a), answers);
      now = DateTime(2027, 1, 29, 5);
      expect(s.reviewDays(), hasLength(2));
      now = DateTime(2027, 1, 30, 5);
      expect(s.reviewDays(), hasLength(1));
    });

    test('the retry after a miss is never a later day: across 04:00, across midnight', () async {
      final s = await open(MemoryStorage());
      s.collect(a);
      s.collect(b);
      // Both seen the day before, so that a review today would be "later".
      now = DateTime(2027, 1, 1, 20);
      grade(s, a);
      grade(s, b);
      // A miss at 03:55, still the study day of 1 January, and its retry at
      // 04:05, the study day of 2 January.
      now = DateTime(2027, 1, 2, 3, 55);
      grade(s, a, false);
      now = DateTime(2027, 1, 2, 4, 5);
      grade(s, a);
      expect(s.reviewDays().last, (day: DateTime(2027, 1, 2), reviews: 1, later: 0, laterKnown: 0));
      // A miss at 23:55 and its retry at 00:05: one study day, no later one.
      now = DateTime(2027, 1, 2, 23, 55);
      grade(s, b, false);
      now = DateTime(2027, 1, 3, 0, 5);
      grade(s, b);
      expect(s.reviewDays().last, (day: DateTime(2027, 1, 2), reviews: 3, later: 1, laterKnown: 0));
      // A retry missed again, and its next retry: still none.
      now = DateTime(2027, 1, 3, 3, 58);
      grade(s, a, false);
      now = DateTime(2027, 1, 3, 4, 8);
      grade(s, a, false);
      now = DateTime(2027, 1, 3, 4, 19);
      grade(s, a);
      expect(s.reviewDays().last, (day: DateTime(2027, 1, 3), reviews: 2, later: 0, laterKnown: 0));
      // A word missed and left to the next study day comes back on a later day.
      now = DateTime(2027, 1, 3, 21);
      grade(s, b, false);
      now = DateTime(2027, 1, 4, 18);
      grade(s, b);
      expect(s.reviewDays().last, (day: DateTime(2027, 1, 4), reviews: 1, later: 1, laterKnown: 1));
    });

    test('the gap decides: a new sitting after a miss before 04:00 is later, a practice '
        'between a miss and its retry is not', () async {
      final s = await open(MemoryStorage());
      s.collect(a);
      s.collect(b);
      now = DateTime(2027, 1, 1, 20);
      grade(s, a);
      grade(s, b);
      // a: missed at 03:55 on 3 January (study day of 2 January), seen again
      // at 21:00 the same calendar day, 17 hours later: a later study day.
      now = DateTime(2027, 1, 3, 3, 55);
      grade(s, a, false);
      now = DateTime(2027, 1, 3, 21);
      grade(s, a);
      expect(s.reviewDays().last, (day: DateTime(2027, 1, 3), reviews: 1, later: 1, laterKnown: 1));
      // b: missed at 03:55, known in a practice round at 03:57, and its retry
      // at 04:06: neither of the two is later.
      now = DateTime(2027, 1, 4, 3, 55);
      grade(s, b, false);
      now = DateTime(2027, 1, 4, 3, 57);
      grade(s, b);
      now = DateTime(2027, 1, 4, 4, 6);
      grade(s, b);
      expect(s.reviewDays().last, (day: DateTime(2027, 1, 4), reviews: 1, later: 0, laterKnown: 0));
    });

    test('goes with every copy, and no import counts it twice', () async {
      final phone = MemoryStorage();
      final s = await open(phone);
      grade(s, a);
      grade(s, b);
      final early = s.exportJson();
      grade(s, a);
      await s.flush();
      s.importJson(early);
      s.importJson(s.exportJson());
      s.importJson(early, merge: false);
      expect(count(s), 3);
      await s.flush();

      // The same file on another phone, and both go on.
      final other = await open(MemoryStorage(phone.data));
      grade(other, b);
      final again = await open(phone);
      grade(again, b);
      grade(again, b);
      again.importJson(other.exportJson());
      expect(count(again), 6);
      other.importJson(again.exportJson(), merge: false);
      expect(count(other), 6);
      expect(other.lastAnswers(b), again.lastAnswers(b));
    });

    test('answers to a word that is gone are no reason to write the words at a start', () async {
      final phone = MemoryStorage();
      final s = await open(phone);
      grade(s, a);
      await s.flush();
      final backup = phone.backup!; // with the word and the answer to it
      now = now.add(const Duration(minutes: 5));
      s.remove(a);
      await s.flush();
      // The app was closed before the backup followed.
      phone.backup = backup;
      final words = phone.data;
      now = now.add(const Duration(minutes: 5));
      final next = await open(phone);
      var told = 0;
      next.changes.addListener(() => told++);
      await next.flush();
      expect(phone.data, words, reason: 'nothing is new, so the words are not written again');
      expect(told, 0);
      expect(count(next), 1, reason: 'the review of that day is still counted');
      expect(next.entries, isEmpty);
    });

    test('a backup that is not followed gives its reviews before it is written over', () async {
      final phone = MemoryStorage();
      final s = await open(phone);
      grade(s, a);
      await s.flush();
      // As an older build leaves it: saved again without the log.
      final old = jsonDecode(phone.data!) as Map<String, dynamic>..remove('reviewLog');
      old['savedAt'] += 1000;
      phone.data = jsonEncode(old);
      final next = await open(phone);
      expect(count(next), 0);
      await next.flush();
      expect(count(next), 1);
      expect(phone.kept, isEmpty);
      expect(next.notice.value, isNull);
      for (final file in [phone.data!, phone.backup!]) {
        expect(count(await open(MemoryStorage(file))), 1);
      }
    });

    test('a key that went: the answers go with the word', () async {
      final MapEntry(key: went, value: stays) = repo.movedKeys.entries.first;
      final word = {'s': 'l', 'src': <int>[], 'a': 1, 'u': 1};
      final s = await open(MemoryStorage(jsonEncode({
        'app': 'mufradat', 'schema': 1, 'savedAt': 5,
        'words': {went: word, stays: word, 'x|y': word},
        'reviewLog': {
          'answers': {went: [81, 89], stays: [85, 89], 'x|y': [88], 'gone': [96]},
        },
      })));
      expect(s.lastAnswers(repo.lemmaByKey(stays)!), hasLength(3));
      expect(jsonDecode(s.exportJson())['reviewLog'], {
        'answers': {stays: [81, 85, 89], 'x|y': [88]},
      });
    });

    test('settings an older build does not know stay as they are here', () async {
      final s = await open(MemoryStorage());
      // English is the default of the tests (test/flutter_test_config.dart).
      expect((s.settings.value.language, s.settings.value.pieceMeanings), (AppLanguage.en, false));
      s.updateSettings((x) => x.copyWith(language: AppLanguage.bn, pieceMeanings: true));
      s.importJson('{"app":"mufradat","words":{},"settings":{"theme":"dark"}}', merge: false);
      final now = s.settings.value;
      expect((now.language, now.pieceMeanings, now.theme), (AppLanguage.bn, true, AppTheme.dark));
    });
  });
}
