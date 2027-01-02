import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/features/library/library_filter.dart' show isMissing;
import 'package:mufradat/features/statistics/study_figures.dart';
import 'package:mufradat/l10n/l10n.dart';

/// The numbers of the Statistics page (revise spec, section 4 and 7.1).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('the share of the Quran', () {
    String shown(QuranShare share) => L10n.en.statistics.percentOf(share.known);

    test('0, 0.05%, 4.2%, 28% and 100% with made-up words', () {
      expect(shown(quranShare(const [])), '0%');
      expect(shown(quranShare([_entry(count: 39, meaning: true)])), 'under 0.1%');
      expect(shown(quranShare([_entry(count: 3260, meaning: true)])), '4.2%');
      expect(
        shown(
          quranShare([_entry(count: 20000, meaning: true), _entry(count: 1700, meaning: true)]),
        ),
        '28%',
      );
      expect(shown(quranShare([_entry(count: quranWords, meaning: true)])), '100%');
      expect(
        L10n.bn.statistics.percentOf(quranShare([_entry(count: 3260, meaning: true)]).known),
        '৪.২%',
      );
    });

    test('known is the meaning on, or remembered; whole is every collected word', () {
      final share = quranShare([
        _entry(count: 1000, meaning: true),
        _entry(count: 2000, status: WordStatus.remembered),
        _entry(count: 4000, root: true, family: true),
      ]);
      expect(share.known, closeTo(3000 / quranWords, 1e-12));
      expect(share.whole, closeTo(7000 / quranWords, 1e-12));
    });

    test('squares: one for each percent, the last one partly', () {
      const share = 0.042;
      expect(
        [for (var i = 0; i < 6; i++) squareFill(share, i)],
        [1, 1, 1, 1, closeTo(0.2, 1e-9), 0],
      );
      expect(squaresReached(0), 0);
      expect(squaresReached(0.0001), 1);
      expect(squaresReached(0.06), 6);
      expect(squaresReached(0.061), 7);
      expect(squaresReached(1), 100);
      expect(squareFill(0 / 0, 0), 0);
    });

    test('77,429 are the words counted in the surah files', () async {
      final repo = await QuranRepo.load();
      var words = 0;
      for (final surah in repo.surahs) {
        for (final ayah in (await repo.surah(surah.number)).ayahs) {
          words += ayah.words.length;
        }
      }
      expect(words, quranWords);
    });
  });

  group('last 4 weeks', () {
    late QuranRepo repo;
    late DateTime now;
    late UserStore store;
    late List<Lemma> lemmas;

    setUpAll(() async {
      repo = await QuranRepo.load();
      lemmas = [
        for (final key in ['آمَنَ|أمن', 'كِتاب|كتب', 'قالَ|قول']) repo.lemmaByKey(key)!,
      ];
    });

    setUp(() async {
      now = DateTime(2027, 1, 10, 12);
      store = await UserStore.open(
        repo: repo,
        storage: MemoryStorage(),
        clock: () => now,
        autosave: false,
      );
    });

    LastWeeks weeks() => LastWeeks.of(
      now: store.now,
      days: store.reviewDays(last: weekDays),
      firstDay: store.firstReviewDay,
    );

    void grade(Lemma lemma, {bool all = true}) =>
        store.grade(lemma, root: all, family: all, meaning: all);

    test('nothing counted before the first review', () {
      store.collect(lemmas[0]);
      final w = weeks();
      expect(w.counting, isFalse);
      expect(w.days, 0);
      expect(w.total, 0);
      expect(w.countedSince, isNull);
      expect(w.nearestCounted(10), isNull);
    });

    test('a review at 03:59 belongs to the day before', () {
      store.collect(lemmas[0]);
      now = DateTime(2027, 1, 10, 3, 59);
      grade(lemmas[0]);
      now = DateTime(2027, 1, 10, 4);
      grade(lemmas[0]);
      now = DateTime(2027, 1, 10, 12);
      final w = weeks();
      expect(w.today, DateTime(2027, 1, 10));
      expect(w.reviews.sublist(26), [1, 1]);
      expect(w.dayAt(26), DateTime(2027, 1, 9));
      expect(w.days, 2);
      expect(w.total, 2);
      expect(w.countedSince, DateTime(2027, 1, 9));
    });

    test('a retry after ten minutes is not a later day, also from step 5', () {
      final lemma = lemmas[0];
      now = DateTime(2026, 9, 1, 10);
      store.collect(lemma);
      // Known every time it comes back, up to step 5.
      while (store.entryOf(lemma)!.sched.box < 5) {
        grade(lemma);
        now = DateTime.fromMillisecondsSinceEpoch(
          store.entryOf(lemma)!.sched.due,
        ).add(const Duration(hours: 6));
      }
      expect(store.entryOf(lemma)!.sched.box, 5);
      // Back on a later day, and not all known.
      grade(lemma, all: false);
      expect(store.entryOf(lemma)!.sched.box, 3);
      now = now.add(const Duration(minutes: 10));
      grade(lemma);
      final day = store.reviewDays(last: 1).single;
      expect((day.reviews, day.later, day.laterKnown), (2, 1, 0));
    });

    test('day 29 is not shown; "Counted since" goes after 28 days', () {
      store.collect(lemmas[0]);
      now = DateTime(2026, 12, 13, 20); // 28 days before 10 January
      grade(lemmas[0]);
      now = DateTime(2026, 12, 14, 20); // 27 days before
      grade(lemmas[0]);
      grade(lemmas[0]);
      now = DateTime(2027, 1, 10, 12);
      final w = weeks();
      expect(w.total, 2);
      expect(w.reviews.first, 2);
      expect(w.dayAt(0), DateTime(2026, 12, 14));
      expect(w.firstCounted, 0);
      expect(w.countedSince, isNull, reason: 'counting began 28 days ago or more');
    });

    test('"Counted since" while counting began less than 28 days ago', () {
      store.collect(lemmas[0]);
      now = DateTime(2026, 12, 15, 20); // 26 days before
      grade(lemmas[0]);
      now = DateTime(2027, 1, 10, 12);
      final w = weeks();
      expect(w.firstCounted, 1);
      expect(w.countedSince, DateTime(2026, 12, 15));
      // A tap before it goes to the first counted day.
      expect(w.nearestCounted(0), 1);
      expect(w.nearestCounted(27), 27);
    });

    test('the later-day sentence: absent at 9, there at 10', () {
      List<ReviewDay> days(int later) => [
        (day: DateTime(2027, 1, 8), reviews: 12, later: later - 1, laterKnown: 3),
        (day: DateTime(2027, 1, 9), reviews: 4, later: 1, laterKnown: 1),
      ];
      final nine = LastWeeks.of(now: now, days: days(9), firstDay: DateTime(2027, 1, 8));
      final ten = LastWeeks.of(now: now, days: days(10), firstDay: DateTime(2027, 1, 8));
      expect(nine.showsLaterDay, isFalse);
      expect(ten.showsLaterDay, isTrue);
      expect((ten.later, ten.laterKnown), (10, 4));
      expect(
        L10n.en.statistics.laterDay(ten.laterKnown, ten.later),
        'When a word came back on a later day, you knew all of it 4 of 10 times.',
      );
    });

    test('summer time: every day has its own slot', () {
      // The clocks change in Europe on 28 March and 31 October 2027; run this
      // file with TZ=Europe/Berlin to see it.
      for (final today in [DateTime(2027, 4, 10, 12), DateTime(2027, 11, 12, 12)]) {
        final first = DateTime(today.year, today.month, today.day - 27);
        final days = [
          for (var i = 0; i < weekDays; i++)
            (
              day: DateTime(first.year, first.month, first.day + i),
              reviews: i + 1,
              later: 0,
              laterKnown: 0,
            ),
        ];
        final w = LastWeeks.of(now: today, days: days, firstDay: first);
        expect(w.reviews, [for (var i = 0; i < weekDays; i++) i + 1], reason: '$today');
        for (var i = 0; i < weekDays; i++) {
          expect(w.dayAt(i), days[i].day, reason: '$today, day $i');
          expect(w.dayAt(i).hour, 0);
        }
      }
      expect(calendarDaysBetween(DateTime(2027, 3, 27, 23), DateTime(2027, 3, 29, 1)), 2);
    });

    test('bars: 56 at most, at least 3, a tenth of the chart for one review', () {
      final w = LastWeeks.of(
        now: now,
        days: [
          (day: DateTime(2027, 1, 9), reviews: 1, later: 0, laterKnown: 0),
          (day: DateTime(2027, 1, 10), reviews: 5, later: 0, laterKnown: 0),
        ],
        firstDay: DateTime(2027, 1, 9),
      );
      expect(w.barHeight(26, 56), closeTo(5.6, 1e-9));
      expect(w.barHeight(27, 56), closeTo(28, 1e-9));
      expect(w.barHeight(25, 56), 0);
      final many = LastWeeks.of(
        now: now,
        days: [
          (day: DateTime(2027, 1, 9), reviews: 1, later: 0, laterKnown: 0),
          (day: DateTime(2027, 1, 10), reviews: 40, later: 0, laterKnown: 0),
        ],
        firstDay: DateTime(2027, 1, 9),
      );
      expect(many.barHeight(27, 56), 56);
      expect(many.barHeight(26, 56), 3);
    });
  });

  group('what you know, how firm, worth another look', () {
    test('rows: of are the words a flag applies to, known those with it, remembered included', () {
      final entries = [
        _entry(root: true, meaning: true),
        _entry(family: true),
        _entry(lemma: _particle, meaning: true),
        _entry(status: WordStatus.remembered, root: true, family: true, meaning: true),
        _entry(lemma: _noun),
      ];
      expect(flagTallies(entries), [
        (flag: Flag.root, known: 2, of: 4),
        (flag: Flag.family, known: 2, of: 3),
        (flag: Flag.meaning, known: 3, of: 5),
      ]);
      // Of minus known is what the Library finds under "Missing".
      for (final tally in flagTallies(entries)) {
        expect(tally.of - tally.known, entries.where((e) => isMissing(e, tally.flag)).length);
      }
    });

    test('a flag that applies to no word has no row', () {
      expect(flagTallies([_entry(lemma: _particle)]).map((t) => t.flag), [Flag.meaning]);
    });

    test('the five stages add up to the words collected', () {
      final entries = [
        _entry(),
        _entry(sched: const Sched(reviews: 1, box: 1)),
        _entry(sched: const Sched(reviews: 3, box: 3)),
        _entry(sched: const Sched(reviews: 4, box: 4)),
        _entry(sched: const Sched(reviews: 9, box: 8)),
        _entry(status: WordStatus.remembered),
      ];
      final counts = stageCounts(entries);
      expect(counts.keys, WordStage.values);
      expect(counts.values, [1, 1, 2, 1, 1]);
      expect(counts.values.fold(0, (a, b) => a + b), entries.length);
      expect(stageCounts(const []).values, [0, 0, 0, 0, 0]);
    });

    test('worth another look: twice not known, step 4 or below, most often first', () {
      WordEntry e(int id, int lapses, int reviews, {int box = 1, bool remembered = false}) =>
          _entry(
            lemma: _lemma(id),
            status: remembered ? WordStatus.remembered : WordStatus.learning,
            sched: Sched(lapses: lapses, reviews: reviews, box: box),
          );
      final found = worthAnotherLook([
        e(1, 2, 8),
        e(2, 3, 5),
        e(3, 1, 2), // once only
        e(4, 3, 3, box: 5), // above step 4
        e(5, 4, 4, remembered: true),
        e(6, 2, 4),
        e(7, 4, 8),
        e(8, 2, 4),
        e(9, 2, 3),
        e(10, 2, 2, box: 4),
      ]);
      expect(found.map((x) => x.lemma.id), [10, 9, 2, 7, 6]);
    });

    test('what the page shows', () {
      expect(statisticsState(const [], logEmpty: true), StatisticsState.empty);
      expect(statisticsState([_entry()], logEmpty: true), StatisticsState.firstDays);
      expect(
        statisticsState([_entry(sched: const Sched(reviews: 2))], logEmpty: true),
        StatisticsState.full,
      );
      expect(statisticsState([_entry()], logEmpty: false), StatisticsState.full);
    });
  });
}

Lemma _lemma(int id, {int count = 10, int rootId = 7, int form = 4}) => Lemma(
  id: id,
  text: 'آمَنَ',
  rootId: rootId,
  form: form,
  pos: 'V',
  kind: 'V',
  count: count,
  gloss: 'believed',
  imperfect: '',
  imperfectTag: '',
  imperative: '',
  key: 'word $id',
);

final _noun = _lemma(100, form: 0);
final _particle = _lemma(101, rootId: -1, form: 0);

WordEntry _entry({
  WordStatus status = WordStatus.learning,
  Lemma? lemma,
  int? count,
  bool root = false,
  bool family = false,
  bool meaning = false,
  Sched sched = const Sched(),
}) => WordEntry(
  lemma: lemma ?? _lemma(0, count: count ?? 10),
  status: status,
  root: root,
  family: family,
  meaning: meaning,
  note: '',
  sources: const [],
  addedAt: 0,
  updatedAt: 0,
  sched: sched,
);
