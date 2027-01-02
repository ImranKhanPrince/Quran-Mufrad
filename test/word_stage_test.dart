import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';

/// The stages of a word and why it is on a card (revise spec, 3.1 and 3.2).
void main() {
  group('stages', () {
    test('a table over reviews, steps and both statuses', () {
      const expected = {
        0: WordStage.fresh,
        1: WordStage.fresh,
        2: WordStage.fresh,
        3: WordStage.settling,
        4: WordStage.settling,
        5: WordStage.firm,
        6: WordStage.firm,
        7: WordStage.firm,
        8: WordStage.firm,
      };
      for (final status in [WordStatus.learning, WordStatus.remembered]) {
        for (final reviews in [0, 1]) {
          for (var box = 0; box <= 8; box++) {
            final entry = _entry(
              status: status,
              sched: Sched(box: box, reviews: reviews),
            );
            final want = status == WordStatus.remembered
                ? WordStage.remembered
                : reviews == 0
                ? WordStage.starting
                : expected[box];
            expect(stageOf(entry), want, reason: '$status, $reviews reviews, step $box');
          }
        }
      }
    });

    test('eight steps, and the gap after the next known review', () {
      expect(topStep, 8);
      expect(daysAfterKnown(const Sched()), 1);
      expect(daysAfterKnown(const Sched(box: 3)), 14);
      expect(daysAfterKnown(const Sched(box: 7)), 240);
      expect(daysAfterKnown(const Sched(box: 8)), isNull);
    });
  });

  group('why a word is on the card', () {
    final now = DateTime(2027, 1, 10, 15).millisecondsSinceEpoch;
    final added = DateTime(2027, 1, 1, 9).millisecondsSinceEpoch;
    int daysAgo(int days, {int hour = 20}) =>
        DateTime(2027, 1, 10 - days, hour).millisecondsSinceEpoch;

    test('collected and never asked: first time', () {
      final entry = _entry(
        added: added,
        sched: Sched(due: added),
      );
      expect(cardWhy(entry, now), (reason: CardReason.first, days: 0));
    });

    test('put back to learning: starting again', () {
      final entry = _entry(
        added: added,
        sched: Sched(due: daysAgo(2)),
      );
      expect(cardWhy(entry, now), (reason: CardReason.again, days: 0));
    });

    test('not due yet: extra practice', () {
      final entry = _entry(
        added: added,
        sched: Sched(box: 3, reviews: 4, due: now + 1000, last: daysAgo(3)),
      );
      expect(cardWhy(entry, now), (reason: CardReason.practice, days: 0));
    });

    test('something that applies not known: trying again', () {
      // The family does not apply to a noun without a form: only meaning counts.
      final missed = _entry(
        added: added,
        root: true,
        family: true,
        sched: Sched(box: 1, reviews: 2, due: now - 1000, last: daysAgo(1)),
      );
      expect(cardWhy(missed, now), (reason: CardReason.retry, days: 0));
      final noFamily = _entry(
        added: added,
        lemma: _noun,
        root: true,
        meaning: true,
        sched: Sched(box: 1, reviews: 2, due: now - 1000, last: daysAgo(1)),
      );
      expect(cardWhy(noFamily, now).reason, CardReason.seen);
    });

    test('otherwise: last seen, in calendar days', () {
      for (final (days, hour) in [(0, 9), (1, 23), (1, 1), (3, 12), (45, 12)]) {
        final entry = _entry(
          added: added,
          root: true,
          family: true,
          meaning: true,
          sched: Sched(
            box: 2,
            reviews: 3,
            due: now - 1000,
            last: daysAgo(days, hour: hour),
          ),
        );
        expect(cardWhy(entry, now), (reason: CardReason.seen, days: days));
      }
    });

    test('calendar days keep to the date when summer time begins', () {
      // In most zones that have it, summer time begins in the last days of March.
      final before = DateTime(2027, 3, 20, 23, 30).millisecondsSinceEpoch;
      final after = DateTime(2027, 4, 2, 0, 30).millisecondsSinceEpoch;
      expect(calendarDays(before, after), 13);
    });
  });
}

const _verb = Lemma(
  id: 3,
  text: 'آمَنَ',
  rootId: 7,
  form: 4,
  pos: 'V',
  kind: 'V',
  count: 537,
  gloss: 'believed',
  imperfect: '',
  imperfectTag: '',
  imperative: '',
  key: 'آمَنَ|أمن',
);

const _noun = Lemma(
  id: 4,
  text: 'كِتَاب',
  rootId: 8,
  form: 0,
  pos: 'N',
  kind: 'N',
  count: 230,
  gloss: 'book',
  imperfect: '',
  imperfectTag: '',
  imperative: '',
  key: 'كِتَاب|كتب',
);

WordEntry _entry({
  WordStatus status = WordStatus.learning,
  Lemma lemma = _verb,
  bool root = false,
  bool family = false,
  bool meaning = false,
  int added = 0,
  Sched sched = const Sched(),
}) => WordEntry(
  lemma: lemma,
  status: status,
  root: root,
  family: family,
  meaning: meaning,
  note: '',
  sources: const [],
  addedAt: added,
  updatedAt: added,
  sched: sched,
);
