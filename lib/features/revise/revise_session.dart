import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../core/core.dart';
import '../../l10n/l10n.dart';
import 'session_plan.dart';

/// One word of a session: whether its answer is showing and what the user
/// says to have known. Every card starts closed and neutral.
class ReviseCard extends ChangeNotifier {
  ReviseCard(this._store, this.lemma)
    : before = _store.markOf(lemma),
      sched = _schedOf(_store, lemma),
      why = _whyOf(_store, lemma);

  final UserStore _store;
  final Lemma lemma;

  /// The word's mark when the card came up: "Last time".
  WordMark before;

  /// The word's schedule when the card came up. The step line and "Comes
  /// back" read it, not the store: a card that was just graded is still on
  /// screen for a moment, and must not show a second step.
  Sched sched;

  /// Why the word is on the card, taken when the card came up: after "Next
  /// word" the record says something else.
  CardWhy why;

  static Sched _schedOf(UserStore store, Lemma lemma) =>
      store.entryOf(lemma)?.sched ?? const Sched();

  static CardWhy _whyOf(UserStore store, Lemma lemma) => switch (store.entryOf(lemma)) {
    final entry? => cardWhy(entry, store.now.millisecondsSinceEpoch),
    null => (reason: CardReason.first, days: 0),
  };

  /// Asked for the first time: there is no "Last time" to show.
  bool get isFirst => why.reason == CardReason.first;

  bool _revealed = false;
  final Set<Flag> _got = {};

  bool get revealed => _revealed;

  /// The flags that apply to this word, in the fixed order.
  Iterable<Flag> get applicable => Flag.values.where(before.applicable);

  bool got(Flag flag) => _got.contains(flag);

  bool get gotAll => applicable.every(_got.contains);

  /// The word's mark as graded now.
  WordMark get now => WordMark(
    status: WordStatus.learning,
    root: got(Flag.root),
    family: got(Flag.family),
    meaning: got(Flag.meaning),
    rootApplicable: before.rootApplicable,
    familyApplicable: before.familyApplicable,
  );

  void _open() {
    if (_revealed) return;
    before = _store.markOf(lemma);
    sched = _schedOf(_store, lemma);
    why = _whyOf(_store, lemma);
  }

  void reveal() {
    if (_revealed) return;
    _revealed = true;
    notifyListeners();
  }

  /// Switches one grade button. Nothing happens for a flag that does not
  /// apply, or before the answer shows.
  void toggle(Flag flag) {
    if (!_revealed || !before.applicable(flag)) return;
    if (!_got.remove(flag)) _got.add(flag);
    notifyListeners();
  }

  /// The label of the link that switches every button, or null when a single
  /// button makes it pointless.
  String? get allLabel => switch (applicable.length) {
    < 2 => null,
    _ when gotAll => l10n.revise.clearAll,
    2 => l10n.revise.both,
    _ => l10n.revise.allThree,
  };

  void toggleAll() {
    if (!_revealed || allLabel == null) return;
    if (gotAll) {
      _got.clear();
    } else {
      _got.addAll(applicable);
    }
    notifyListeners();
  }

  /// Whether grading like this takes the word one step up: all of it known,
  /// the word due, and not on the top step. Not for extra practice.
  bool get stepsUp => gotAll && _allKnown.box > sched.box;

  /// The schedule after a review in which all of it is known.
  Sched get _allKnown => review(sched, allCorrect: true, nowMs: _store.now.millisecondsSinceEpoch);

  Wait get _wait {
    if (!gotAll) return (kind: WaitKind.soon, count: 0);
    return _allKnown.waitLabel(_store.now.millisecondsSinceEpoch);
  }

  /// When the word returns if it is graded like this.
  String get comesBack => l10n.revise.comesBack(_wait);

  /// The same for screen readers, with the step the word is on then: the next
  /// one when it [stepsUp], else the one it is on now. A step down after a
  /// miss is not said; "Comes back soon" says enough.
  String get comesBackSpoken => l10n.revise.stepSpoken(_wait, stepsUp ? sched.box + 1 : sched.box);
}

/// What became of one graded card.
@immutable
class _Result {
  const _Result(this.card, this.known, {this.movedUp = false});

  final ReviseCard card;

  /// Whether grading took the word a step up. Never for a word marked
  /// remembered.
  final bool movedUp;

  /// Applicable flags only.
  final Set<Flag> known;

  int get _knownBefore => card.applicable.where(card.before.knows).length;
  bool get improved => known.length > _knownBefore;
}

/// One round of flashcards, from the first card to the summary, without any
/// widgets (design spec 7.6 and 7.7).
///
/// The queue is taken once, at the start. The session notifies when another
/// card comes up or the session ends; what happens on a card is told by the
/// [ReviseCard].
class ReviseSession extends ChangeNotifier {
  ReviseSession(this.store, {required int limit})
    : _last = store.lastSession,
      prompts = store.entries.fold(0, (sum, e) => sum + e.sched.reviews) < promptsBelow {
    _cards.addAll([
      for (final lemma in SessionPlan.queue(store, limit: math.min(limit, SessionPlan.maxLength)))
        ReviseCard(store, lemma),
    ]);
    _finished = _cards.isEmpty;
    store.changes.addListener(_onStoreChange);
  }

  final UserStore store;

  /// Whether the cards ask the user to say the answer to himself first: only
  /// in the first sessions, while there have been fewer than [promptsBelow]
  /// reviews in all. Fixed when the session starts.
  final bool prompts;

  static const int promptsBelow = 10;

  /// The session before this one.
  final SessionStats? _last;
  final List<ReviseCard> _cards = [];
  final List<_Result> _results = [];
  int _index = 0;
  bool _finished = false;
  bool _closed = false;
  bool _acting = false;

  int get total => _cards.length;

  /// 1 for the first card.
  int get position => _index + 1;

  /// Share of the cards that are behind the user, 0 to 1.
  double get progress => _cards.isEmpty ? 1 : _index / _cards.length;

  bool get isLast => _index == _cards.length - 1;

  /// True once the last card is done or the user ended the session.
  bool get isFinished => _finished;

  /// Whether anything was graded, so that there is a summary to show.
  bool get hasSummary => _results.isNotEmpty;

  /// The card on screen. Only while the session is running.
  ReviseCard get card => _cards[_index];

  /// The card after it, to load it ahead.
  ReviseCard? get nextCard => _index + 1 < _cards.length ? _cards[_index + 1] : null;

  /// "Next word": records what is switched on. With nothing on, the word
  /// counts as not known.
  void grade() {
    if (_finished || !card.revealed) return;
    final done = card;
    int step() => store.entryOf(done.lemma)?.sched.box ?? 0;
    final before = step();
    _act(
      () => store.grade(
        done.lemma,
        root: done.got(Flag.root),
        family: done.got(Flag.family),
        meaning: done.got(Flag.meaning),
      ),
    );
    _results.add(_Result(done, done.applicable.where(done.got).toSet(), movedUp: step() > before));
    _advance();
  }

  /// Passes on without touching the word. It stays ready for next time.
  void skip() {
    if (!_finished) _advance();
  }

  /// Retires the word and goes on. The callback undoes both: it puts the
  /// record back and returns to the card as it was, also from the summary.
  VoidCallback markRemembered() {
    if (_finished || !card.revealed) return () {};
    final done = card;
    final record = store.entryOf(done.lemma);
    _act(() => store.setRemembered(done.lemma, true));
    final result = _Result(done, done.applicable.toSet());
    _results.add(result);
    _advance();
    return () {
      _act(() => store.restore(done.lemma, record));
      if (_closed || !_results.remove(result)) return;
      // Just before the card on screen, which comes up again after it. Cards
      // graded in the meantime stay graded.
      _cards
        ..remove(done)
        ..insert(_index - 1, done);
      _index--;
      if (_finished) {
        _finished = false;
        store.saveSession(_last ?? _none);
      }
      notifyListeners();
    };
  }

  /// "End session". The card on screen counts as not graded.
  void end() {
    if (!_finished) _finish();
  }

  void _advance() {
    _index++;
    if (_index >= _cards.length) {
      _finish();
    } else {
      card._open();
      notifyListeners();
    }
  }

  void _finish() {
    _finished = true;
    if (hasSummary) store.saveSession(summary.stats);
    notifyListeners();
  }

  void _act(VoidCallback change) {
    _acting = true;
    change();
    _acting = false;
  }

  /// Drops cards whose word was removed or retired somewhere else (the root
  /// page, the Library) while the session was open.
  void _onStoreChange() {
    if (_acting || _finished) return;
    final current = card;
    final before = _cards.length;
    for (var i = _cards.length - 1; i >= _index; i--) {
      if (!store.markOf(_cards[i].lemma).learning) _cards.removeAt(i);
    }
    if (_cards.length == before) return;
    if (_index >= _cards.length) {
      _finish();
    } else {
      if (card != current) card._open();
      notifyListeners();
    }
  }

  /// Everything the summary shows.
  ReviseSummary get summary => ReviseSummary._(_results, _last, store.now);

  /// Stands for "no session yet" where one has to be written back.
  static const SessionStats _none = SessionStats(
    words: 0,
    rootKnown: 0,
    rootOf: 0,
    familyKnown: 0,
    familyOf: 0,
    meaningKnown: 0,
    meaningOf: 0,
    at: 0,
  );

  @override
  void dispose() {
    _closed = true;
    store.changes.removeListener(_onStoreChange);
    super.dispose();
  }
}

/// The numbers and sentences after a session. Skipped words are not in it;
/// words marked remembered count as fully known.
class ReviseSummary {
  factory ReviseSummary._(List<_Result> results, SessionStats? last, DateTime at) {
    int of(Flag flag) => results.where((r) => r.card.before.applicable(flag)).length;
    int known(Flag flag) => results.where((r) => r.known.contains(flag)).length;
    return ReviseSummary(
      stats: SessionStats(
        words: results.length,
        rootKnown: known(Flag.root),
        rootOf: of(Flag.root),
        familyKnown: known(Flag.family),
        familyOf: of(Flag.family),
        meaningKnown: known(Flag.meaning),
        meaningOf: of(Flag.meaning),
        at: at.millisecondsSinceEpoch,
      ),
      last: last,
      improvedWords: results.where((r) => r.improved).length,
      movedUp: results.where((r) => r.movedUp).length,
      gains: [
        for (final r in results)
          if (r.known.any((f) => !r.card.before.knows(f)))
            (
              lemma: r.card.lemma,
              flags: [
                for (final f in Flag.values)
                  if (r.known.contains(f) && !r.card.before.knows(f)) f,
              ],
            ),
      ].take(_maxGains).toList(),
    );
  }

  const ReviseSummary({
    required this.stats,
    required this.last,
    required this.improvedWords,
    required this.gains,
    this.movedUp = 0,
  });

  static const int _maxGains = 4;

  final SessionStats stats;
  final SessionStats? last;

  /// Words of which the user knew more than the last time they came up.
  final int improvedWords;

  /// Graded words that went one step up the ladder. Words marked remembered
  /// do not count.
  final int movedUp;

  /// Up to four words that gained a flag, in the order of the session.
  final List<({Lemma lemma, List<Flag> flags})> gains;

  int knownOf(Flag flag) => switch (flag) {
    Flag.root => stats.rootKnown,
    Flag.family => stats.familyKnown,
    Flag.meaning => stats.meaningKnown,
  };

  int outOf(Flag flag) => switch (flag) {
    Flag.root => stats.rootOf,
    Flag.family => stats.familyOf,
    Flag.meaning => stats.meaningOf,
  };

  /// "9 words revised"
  String get headline => l10n.revise.wordsRevised(stats.words);

  /// "You knew more than last time on two of them.", or null when nothing got
  /// better or there was no last time.
  String? get comparison {
    final last = this.last;
    if (last == null || last.words == 0) return null;
    final plain = l10n.revise.knewMore;
    if (improvedWords == 0) return stats.score > last.score ? plain : null;
    if (stats.words == 1) return plain;
    return improvedWords == stats.words
        ? l10n.revise.knewMoreOnAll
        : l10n.revise.knewMoreOn(improvedWords);
  }

  /// "meaning, new today", "root and meaning, new today"
  static String describeGain(List<Flag> flags) => l10n.revise.newToday(flags);
}
