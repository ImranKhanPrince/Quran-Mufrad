import '../../core/core.dart';

/// What the Revise start screen offers: which words wait, how long a session
/// may be, and how it is put into words (design spec 9.2).
class SessionPlan {
  SessionPlan._({
    required this.due,
    required this.canPractise,
    required this.preview,
    required this.next,
  }) : lengths = lengthsFor(due);

  factory SessionPlan.of(UserStore store) {
    final waiting = store.dueNow();
    return SessionPlan._(
      due: waiting.length,
      canPractise: store.learningCount > 0,
      preview: [for (final entry in waiting.take(_previewed)) entry.lemma],
      next: waiting.isEmpty ? _nextOf(store) : null,
    );
  }

  static String? _nextOf(UserStore store) {
    final due = store.nextDue?.millisecondsSinceEpoch;
    return due == null ? null : Sched(due: due).waitLabel(store.now.millisecondsSinceEpoch);
  }

  /// The words of a session. When nothing is due that is practice, which
  /// leaves the words where they are; so that another round brings other
  /// words, those not reviewed today come first, soonest due, and then the
  /// others, longest ago first.
  static List<Lemma> queue(UserStore store, {required int limit}) {
    if (store.dueCount > 0) {
      return [for (final entry in store.sessionQueue(limit: limit)) entry.lemma];
    }
    final now = store.now;
    final today = DateTime(now.year, now.month, now.day).millisecondsSinceEpoch;
    final words = store.sessionQueue(limit: store.learningCount);
    final fresh = words.where((e) => e.sched.last < today);
    final seen = words.where((e) => e.sched.last >= today).toList()
      ..sort((a, b) => a.sched.last.compareTo(b.sched.last));
    return [for (final entry in fresh.followedBy(seen).take(limit)) entry.lemma];
  }

  /// No session is longer, and no higher number is ever shown.
  static const int maxLength = 20;

  /// How many words a session takes when nothing is due.
  static const int practiceLength = 5;

  static const List<int> _steps = [5, 10, 20];
  static const int _previewed = 9;
  static const int _secondsPerWord = 25;

  /// Words waiting now.
  final int due;

  /// Whether there are learning words at all, due or not.
  final bool canPractise;

  /// The first words that wait, at most nine.
  final List<Lemma> preview;

  /// When nothing is due, how long until the next word is: "in 1 day".
  final String? next;

  /// The choices of the length control, shortest first, with their labels.
  /// Empty when there is nothing to choose.
  final Map<int, String> lengths;

  /// The lengths on offer for [due] waiting words: those below the total, and
  /// all of them. Above [maxLength] the total is not mentioned.
  static Map<int, String> lengthsFor(int due) => {
    if (due > _steps.first)
      for (final step in _steps)
        if (step < due) step: '$step words',
    if (due > _steps.first && due <= maxLength) due: 'All $due',
  };

  /// The length to begin with: the [last] choice, or the nearest shorter one
  /// on offer.
  int lengthFrom(int last) {
    if (lengths.isEmpty) return due;
    return lengths.keys.lastWhere((n) => n <= last, orElse: () => lengths.keys.first);
  }

  /// What to remember when the user picks [length]. "All" stays "all" when
  /// more words wait next time.
  int remembered(int length) => length == due ? maxLength : length;

  /// "9 words are ready"
  String get headline => switch (due) {
    0 => 'Nothing is waiting',
    1 => '1 word is ready',
    > maxLength => 'Some words are ready',
    _ => '$due words are ready',
  };

  /// "About 3 minutes. Stop whenever you like, the rest will wait."
  String explanationFor(int length) {
    if (due == 0) {
      const practise = 'You can still practise a few words.';
      return next == null ? practise : 'The next word comes back $next. $practise';
    }
    final minutes = (length * _secondsPerWord / 60).ceil();
    return 'About $minutes ${minutes == 1 ? 'minute' : 'minutes'}. '
        'Stop whenever you like, the rest will wait.';
  }
}
