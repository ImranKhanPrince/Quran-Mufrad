/// How far a word has come in revision, and why it is on a card: both read
/// from the record as it is, never saved (revise spec, section 3).
///
/// A model keeps the kind and the number; the words for them are in `l10n`.
library;

import 'scheduler.dart';
import 'user_store.dart';

/// How firm a word is. "Firm" is earned by reviews, "Remembered" is the
/// user's own word: a word never becomes remembered by itself.
enum WordStage {
  /// Not reviewed yet, or put back by "Back to learning", which starts its
  /// counters again.
  starting,

  /// Steps 0 to 2: it waits 1, 3 or 7 days once it is known.
  fresh,

  /// Steps 3 and 4: 14 or 30 days.
  settling,

  /// Steps 5 to 8: 60 days and more.
  firm,

  /// Marked remembered: it is not asked.
  remembered,
}

/// The number of steps on the ladder: the top step is this one.
int get topStep => intervalDays.length - 1;

/// The stage of [entry]: the first rule that holds.
WordStage stageOf(WordEntry entry) {
  if (entry.status == WordStatus.remembered) return WordStage.remembered;
  final sched = entry.sched;
  if (sched.reviews == 0) return WordStage.starting;
  if (sched.box <= 2) return WordStage.fresh;
  if (sched.box <= 4) return WordStage.settling;
  return WordStage.firm;
}

/// How many days a word on [sched] waits after the next review in which all
/// of it is known; null on the top step, which has no step after it.
int? daysAfterKnown(Sched sched) => sched.box >= topStep ? null : intervalDays[sched.box + 1];

/// Why a word is on the card.
enum CardReason {
  /// Collected and never asked.
  first,

  /// Put back by "Back to learning", and not asked since.
  again,

  /// Not due yet: the user asked for practice.
  practice,

  /// Something that applies was not known the last time.
  retry,

  /// Due again after a gap: "Last seen 3 days ago".
  seen,
}

/// Why a word is on the card, and for [CardReason.seen] the calendar days
/// since it was last reviewed (0 for today); [days] is 0 for the others.
typedef CardWhy = ({CardReason reason, int days});

/// Why [entry] comes up at [nowMs]: the first rule that holds. Take it when
/// the card comes up, as the record changes once it is graded.
CardWhy cardWhy(WordEntry entry, int nowMs) {
  final sched = entry.sched;
  if (sched.reviews == 0) {
    // Collecting gives the due time and the time added the same moment; "Back
    // to learning" gives a later due time.
    final fresh = sched.due <= entry.addedAt + 1000;
    return (reason: fresh ? CardReason.first : CardReason.again, days: 0);
  }
  if (sched.due > nowMs) return (reason: CardReason.practice, days: 0);
  final lemma = entry.lemma;
  final allKnown =
      entry.meaning && (entry.root || !lemma.hasRoot) && (entry.family || !lemma.hasFamily);
  if (!allKnown) return (reason: CardReason.retry, days: 0);
  return (reason: CardReason.seen, days: calendarDays(sched.last, nowMs));
}

/// Calendar days from [fromMs] to [toMs], local time: 0 on the same day, 1
/// from yesterday. Summer time does not change it.
int calendarDays(int fromMs, int toMs) {
  final from = DateTime.fromMillisecondsSinceEpoch(fromMs);
  final to = DateTime.fromMillisecondsSinceEpoch(toMs);
  // In UTC every day has 24 hours.
  final start = DateTime.utc(from.year, from.month, from.day);
  return DateTime.utc(to.year, to.month, to.day).difference(start).inDays;
}
