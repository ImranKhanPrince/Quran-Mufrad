import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/l10n/l10n.dart';

/// Every text of the revision touch-up (revise spec, 2.9) in both languages:
/// there, in English as the spec gives it, and in Bangla without a Latin
/// letter or digit, in NFC.
void main() {
  test('each text is there in both languages, and Bangla is clean', () {
    for (final language in AppLanguage.values) {
      final texts = _texts(L10n.of(language));
      expect(texts.length, greaterThan(70));
      for (final MapEntry(key: name, value: text) in texts.entries) {
        expect(text.trim(), isNotEmpty, reason: '$name, ${language.name}');
        expect(text.trim(), text, reason: '$name, ${language.name}: a space too many');
        expect(text, isNot(contains('  ')), reason: '$name, ${language.name}');
        if (language == AppLanguage.bn) {
          expect(_faults(text), isEmpty, reason: '$name: "$text"');
        }
      }
    }
  });

  test('English as the spec gives it', () {
    final texts = _texts(L10n.en);
    expect(texts, containsPair('card.whySeen(0)', 'Last seen today'));
    expect(texts, containsPair('card.whySeen(1)', 'Last seen yesterday'));
    expect(texts, containsPair('card.whySeen(3)', 'Last seen 3 days ago'));
    expect(texts, containsPair('card.whySeen(44)', 'Last seen 1 month ago'));
    expect(texts, containsPair('card.whySeen(75)', 'Last seen 3 months ago'));
    expect(texts, containsPair('revise.stepSpoken', 'Comes back in 7 days. Step 3 of 8.'));
    expect(texts, containsPair('revise.movedUp(1)', '1 word moved up a step.'));
    expect(texts, containsPair('revise.movedUp(3)', '3 words moved up a step.'));
    expect(texts, containsPair('revise.nextWordComesBack', 'The next word comes back in 1 day.'));
    expect(texts, containsPair('word.stageSpoken', 'Settling, step 3 of 8'));
    expect(
      texts,
      containsPair('word.readyWaits', 'Ready to revise. Know all of it, and it waits 14 days.'),
    );
    expect(texts, containsPair('word.readyWaits(null)', 'Ready to revise.'));
    expect(
      texts,
      containsPair(
        'word.backWaits',
        'Comes back in 5 days. Know all of it then, and it waits 14 days.',
      ),
    );
    expect(texts, containsPair('word.backWaits(null)', 'Comes back in 5 days.'));
    expect(texts, containsPair('word.allKnown', 'All known 5 of 6 times.'));
    expect(texts, containsPair('statistics.revisedOn', 'You revised on 9 days'));
    expect(texts, containsPair('statistics.dayReviews', '30 December: 12 reviews'));
    expect(texts, containsPair('statistics.dayReviews(0)', '30 December: none'));
    expect(texts, containsPair('statistics.countedSince', 'Counted since 2 January.'));
    expect(
      texts,
      containsPair(
        'statistics.laterDay',
        'When a word came back on a later day, you knew all of it 17 of 20 times.',
      ),
    );
    expect(
      texts,
      containsPair(
        'statistics.lastWeeksSpoken',
        'You revised on 9 of the last 28 days. 74 reviews.',
      ),
    );
    expect(texts, containsPair('statistics.knownSpoken', 'Root, 25 of 45'));
    expect(texts, containsPair('statistics.stageSpoken', 'Settling, waits 1 or 2 weeks, 11 words'));
    expect(texts, containsPair('statistics.notAll', 'Not all known, 3 of 5 times'));
    // The sentence that was taken out of the start screen reads as before.
    expect(
      L10n.en.revise.nextComesBack(const (kind: WaitKind.days, count: 3)),
      'The next word comes back in 3 days. You can still practise a few words.',
    );
    expect(
      L10n.bn.revise.nextComesBack(const (kind: WaitKind.days, count: 3)),
      'পরের শব্দ ৩ দিন পরে আসবে। চাইলে এখনই কয়েকটি অনুশীলন করতে পারেন।',
    );
  });

  test('the share of the Quran, rounded down', () {
    final en = L10n.en.statistics;
    final bn = L10n.bn.statistics;
    const cases = [
      (0.0, '0%', '০%'),
      (0.0005, 'under 0.1%', '০.১%-এর কম'),
      (0.001, '0.1%', '০.১%'),
      (0.0429, '4.2%', '৪.২%'),
      (0.0601, '6%', '৬%'),
      (0.0999, '9.9%', '৯.৯%'),
      (0.1, '10%', '১০%'),
      (0.29, '29%', '২৯%'),
      (0.2899, '28%', '২৮%'),
      (1.0, '100%', '১০০%'),
    ];
    for (final (share, english, bangla) in cases) {
      expect(en.percentOf(share), english, reason: '$share');
      expect(bn.percentOf(share), bangla, reason: '$share');
    }
    expect(en.percentOf(0 / 0), '0%');
  });
}

const _in7 = (kind: WaitKind.days, count: 7);
const _in5 = (kind: WaitKind.days, count: 5);

/// Every new text, with values in it.
Map<String, String> _texts(L10n l) {
  final day = DateTime(2026, 12, 30);
  final january = DateTime(2027, 1, 2);
  return {
    for (final stage in WordStage.values) ...{
      'common.stage(${stage.name})': l.common.stage(stage),
      'statistics.stageNote(${stage.name})': l.statistics.stageNote(stage),
    },
    'common.reviews(1)': l.common.reviews(1).text,
    'common.reviews(74)': l.common.reviews(74).text,
    'common.dayMonth': l.common.dayMonth(day),
    for (final reason in CardReason.values)
      'card.why(${reason.name})': l.card.why((reason: reason, days: 3)),
    'card.whyFirst': l.card.whyFirst,
    'card.whyAgain': l.card.whyAgain,
    'card.whyPractice': l.card.whyPractice,
    'card.whyRetry': l.card.whyRetry,
    for (final days in [0, 1, 3, 29, 30, 44, 75, 400]) 'card.whySeen($days)': l.card.whySeen(days),
    'card.prompt': l.card.prompt,
    'revise.stepSpoken': l.revise.stepSpoken(_in7, 3),
    for (final kind in WaitKind.values)
      'revise.stepSpoken(${kind.name})': l.revise.stepSpoken((kind: kind, count: 2), 0),
    'revise.movedUp(1)': l.revise.movedUp(1),
    'revise.movedUp(3)': l.revise.movedUp(3),
    'revise.nextWordComesBack': l.revise.nextWordComesBack((kind: WaitKind.days, count: 1)),
    'word.yourRevision': l.word.yourRevision,
    'word.stageSpoken': l.word.stageSpoken(WordStage.settling, 3),
    'word.ready': l.word.ready,
    'word.readyWaits': l.word.readyWaits(14),
    'word.readyWaits(1)': l.word.readyWaits(1),
    'word.readyWaits(null)': l.word.readyWaits(null),
    'word.backWaits': l.word.backWaits(_in5, 14),
    'word.backWaits(null)': l.word.backWaits(_in5, null),
    'word.backWaits(soon)': l.word.backWaits((kind: WaitKind.soon, count: 0), 1),
    'word.notAsked': l.word.notAsked,
    'word.allKnown': l.word.allKnown(5, 6),
    'word.allKnown(0)': l.word.allKnown(0, 3),
    'word.allKnown(1)': l.word.allKnown(1, 1),
    'word.lastAnswers': l.word.lastAnswers,
    'word.answerSpoken': l.word.answerSpoken(
      day,
      l.library.spokenLearning([(Flag.root, true), (Flag.meaning, false)]),
    ),
    'statistics.title': l.statistics.title,
    'statistics.ownMarks': l.statistics.ownMarks,
    'statistics.statsEmpty': l.statistics.statsEmpty,
    'statistics.statsFirst': l.statistics.statsFirst,
    'statistics.inQuran': l.statistics.inQuran,
    'statistics.share': l.statistics.share,
    'statistics.shareAll': l.statistics.shareAll(l.statistics.percentOf(0.06)),
    'statistics.shareAll(small)': l.statistics.shareAll(l.statistics.percentOf(0.0001)),
    'statistics.lastWeeks': l.statistics.lastWeeks,
    'statistics.revisedOn': l.statistics.revisedOn(9),
    'statistics.revisedOn(0)': l.statistics.revisedOn(0),
    'statistics.revisedOn(1)': l.statistics.revisedOn(1),
    'statistics.dayReviews': l.statistics.dayReviews(day, 12),
    'statistics.dayReviews(0)': l.statistics.dayReviews(day, 0),
    'statistics.countedSince': l.statistics.countedSince(january),
    'statistics.countsFromNext': l.statistics.countsFromNext,
    'statistics.laterDay': l.statistics.laterDay(17, 20),
    'statistics.lastWeeksSpoken': l.statistics.lastWeeksSpoken(9, 74),
    'statistics.knownSpoken': l.statistics.knownSpoken(Flag.root, 25, 45),
    'statistics.howFirm': l.statistics.howFirm,
    'statistics.stageSpoken': l.statistics.stageSpoken(WordStage.settling, 11),
    'statistics.stageSpoken(0)': l.statistics.stageSpoken(WordStage.firm, 0),
    'statistics.anotherLook': l.statistics.anotherLook,
    'statistics.notAll': l.statistics.notAll(3, 5),
  };
}

/// What is wrong with a Bangla [text]: a Latin letter, an ASCII digit, a
/// straight quote, a full stop after a word, or a letter that is not in NFC.
List<String> _faults(String text) => [
  if (RegExp('[A-Za-z0-9\'"`]').firstMatch(text) case final m?) 'the sign "${m[0]}"',
  if (RegExp('[\u0980-\u09FF]\\.(?![\u09E6-\u09EF])').hasMatch(text)) 'a full stop after a word',
  if (BanglaText.normal(text) != text || RegExp('[^\u09A1\u09A2\u09AF]\u09BC').hasMatch(text))
    'not NFC',
];
