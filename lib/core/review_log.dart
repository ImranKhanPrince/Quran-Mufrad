import 'dart:math';

import 'package:flutter/foundation.dart' show listEquals;

import 'scheduler.dart';

/// What was reviewed on one study day. [later] counts the words that were last
/// reviewed on an earlier study day, [laterKnown] those of them of which
/// everything was known.
typedef ReviewDay = ({DateTime day, int reviews, int later, int laterKnown});

/// One answer to a word: when, and which of the three were known.
typedef PastAnswer = ({DateTime at, bool root, bool family, bool meaning});

/// The study day that [at] belongs to, as the date at 00:00 local time. It
/// begins at [dueHour], with the words of that day.
DateTime studyDayOf(DateTime at) =>
    DateTime(at.year, at.month, at.day - (at.hour < dueHour ? 1 : 0));

/// How many reviews there were on each study day, and the last answers to
/// every word.
///
/// It only ever grows, so two copies are put together without knowing which
/// is newer or what they come from: [unite] gives the same in any order, and
/// doing it twice changes nothing. Every run of the app counts in a row of its
/// own, which no other run touches: of two copies of one row the higher counts
/// are the later ones, and different rows are different reviews.
class ReviewLog {
  ReviewLog();

  /// Reads what it can of [json]. What is not as [toJson] writes it is left
  /// out: a broken count is no reason to call the words damaged.
  ReviewLog.read(Object? json, String Function(String key) currentKey) {
    if (json is! Map) return;
    if (json['days'] case final Map<String, dynamic> days) {
      for (final MapEntry(key: day, value: rows) in days.entries) {
        if (rows is! Map<String, dynamic> || _dayOf(day) == null) continue;
        for (final MapEntry(key: run, value: row) in rows.entries) {
          if (_row(row) case final sound?) (_days[day] ??= {})[run] = sound;
        }
      }
    }
    if (json['answers'] case final Map<String, dynamic> answers) {
      for (final MapEntry(:key, :value) in answers.entries) {
        if (value is! List) continue;
        _addAnswers(currentKey(key), value.whereType<int>().where(_isAnswer));
      }
    }
    _trim();
  }

  /// Days are a count, not a span of time: one day with a wrong clock does not
  /// push out the others.
  static const int daysKept = 400;
  static const int answersKept = 5;

  /// Names the row of this run.
  late final String _run = Random().nextInt(0x7fffffff).toRadixString(36).padLeft(6, '0');

  /// "2027-01-02" -> run -> [reviews, later, laterKnown].
  final Map<String, Map<String, List<int>>> _days = {};

  /// Word key -> answers, oldest first: seconds since the epoch * 8, plus 1
  /// for the root, 2 for the family and 4 for the meaning. No bit operators
  /// here: in a browser they cut a number down to 32 bits.
  final Map<String, List<int>> _answers = {};

  /// Counts a review of the word [key], which was last reviewed at [last]
  /// (milliseconds, 0 for never).
  void add(
    String key, {
    required DateTime now,
    required int last,
    required bool root,
    required bool family,
    required bool meaning,
    required bool allKnown,
  }) {
    final day = studyDayOf(now);
    final later =
        last > 0 && studyDayOf(DateTime.fromMillisecondsSinceEpoch(last)).isBefore(day);
    final row = (_days[_name(day)] ??= {})[_run] ??= [0, 0, 0];
    row[0]++;
    if (later) row[1]++;
    if (later && allKnown) row[2]++;
    _addAnswers(key, [
      now.millisecondsSinceEpoch ~/ 1000 * 8 + (root ? 1 : 0) + (family ? 2 : 0) + (meaning ? 4 : 0),
    ]);
    _trim();
  }

  /// Takes in what [other] has, or of its answers [only] those to some words.
  /// Returns whether that was anything new.
  bool unite(ReviewLog other, {bool Function(String key)? only}) {
    final news = <String>{};
    for (final MapEntry(key: day, value: rows) in other._days.entries) {
      final own = _days[day] ??= {};
      for (final MapEntry(key: run, value: row) in rows.entries) {
        final mine = own[run] ?? const [0, 0, 0];
        final both = [for (var i = 0; i < 3; i++) max(mine[i], row[i])];
        if (!listEquals(mine, both)) news.add(day);
        own[run] = both;
      }
    }
    _trim();
    // A day from before the ones that are kept is no news.
    var changed = news.any(_days.containsKey);
    for (final MapEntry(:key, :value) in other._answers.entries) {
      if (only != null && !only(key)) continue;
      final mine = _answers[key];
      _addAnswers(key, value);
      changed = changed || !listEquals(mine, _answers[key]);
    }
    return changed;
  }

  /// Whether there is a review here that [other] lacks and would keep. Only
  /// answers to words that are [there] count, as only they are written.
  bool hasMoreThan(ReviewLog other, bool Function(String key) there) =>
      (ReviewLog()..unite(other)).unite(this, only: there);

  /// Null if there is nothing to write. Only answers to words that are [there].
  Map<String, Object?>? toJson(bool Function(String key) there) {
    final answers = {
      for (final MapEntry(:key, :value) in _answers.entries)
        if (there(key)) key: value,
    };
    if (_days.isEmpty && answers.isEmpty) return null;
    return {
      if (_days.isNotEmpty) 'days': _days,
      if (answers.isNotEmpty) 'answers': answers,
    };
  }

  /// The [last] study days up to that of [now], oldest first; only those with
  /// reviews.
  List<ReviewDay> days({required DateTime now, required int last}) {
    final today = studyDayOf(now);
    final first = DateTime(today.year, today.month, today.day - last + 1);
    return [
      for (final name in _days.keys.toList()..sort())
        if (_dayOf(name)! case final day when !day.isBefore(first) && !day.isAfter(today))
          _sum(day, _days[name]!.values),
    ];
  }

  /// The earliest day there is, or null.
  DateTime? get firstDay =>
      _days.isEmpty ? null : _dayOf(_days.keys.reduce((a, b) => a.compareTo(b) < 0 ? a : b));

  List<PastAnswer> answers(String key) => [
        for (final answer in _answers[key] ?? const <int>[])
          (
            at: DateTime.fromMillisecondsSinceEpoch(answer ~/ 8 * 1000),
            root: answer % 2 >= 1,
            family: answer % 4 >= 2,
            meaning: answer % 8 >= 4,
          ),
      ];

  void _addAnswers(String key, Iterable<int> more) {
    final all = {...?_answers[key], ...more}.toList()..sort();
    if (all.isEmpty) return;
    _answers[key] = all.sublist(max(0, all.length - answersKept));
  }

  /// Keeps the latest days. It makes no difference whether copies are cut
  /// before or after they are put together: a day that one of them leaves out
  /// has [daysKept] later ones there, and so in both.
  void _trim() {
    if (_days.length <= daysKept) return;
    final names = _days.keys.toList()..sort();
    names.take(names.length - daysKept).forEach(_days.remove);
  }

  static List<int>? _row(Object? row) => switch (row) {
        // More columns may come from a later build.
        [final int reviews, final int later, final int known, ...]
            when known >= 0 &&
                later >= known &&
                reviews >= later &&
                reviews > 0 &&
                reviews <= _mostInADay =>
          [reviews, later, known],
        _ => null,
      };

  /// More reviews than one run can make in a day: such a row is not a count.
  static const int _mostInADay = 1000000;

  /// The answers of a file are seconds times 8. One that is no time before the
  /// year 2200 (written in milliseconds, or broken) would stay the latest for
  /// good, and could not be shown.
  static const int _lastAnswer = 7258118400 * 8;

  static bool _isAnswer(int answer) => answer > 0 && answer < _lastAnswer;

  static ReviewDay _sum(DateTime day, Iterable<List<int>> rows) => (
        day: day,
        reviews: rows.fold(0, (sum, row) => sum + row[0]),
        later: rows.fold(0, (sum, row) => sum + row[1]),
        laterKnown: rows.fold(0, (sum, row) => sum + row[2]),
      );

  static String _name(DateTime day) => '${day.year.toString().padLeft(4, '0')}-'
      '${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';

  static final _named = RegExp(r'^(\d{4})-(\d\d)-(\d\d)$');

  static DateTime? _dayOf(String name) {
    final match = _named.firstMatch(name);
    if (match == null) return null;
    final day = DateTime(int.parse(match[1]!), int.parse(match[2]!), int.parse(match[3]!));
    return _name(day) == name ? day : null;
  }
}
