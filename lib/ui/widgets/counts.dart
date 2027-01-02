import '../../l10n/l10n.dart';

/// [n] with its thousands apart: "1,651", in Bangla "১,৬৫১".
String grouped(int n) => l10n.common.number(n);

/// "14 words", "1 word". [one] is the unit in English, the name by which the
/// other language finds its own: its result is "১৪টি শব্দ". A new caller asks
/// `l10n.common` for the unit itself.
String counted(int count, String one) {
  final common = l10n.common;
  final known = switch (one) {
    'word' => common.words(count),
    'root' => common.roots(count),
    'place' => common.places(count),
    'use' => common.uses(count),
    'ayah' => common.ayahs(count),
    'minute' => common.minutes(count),
    'hour' => common.hours(count),
    'day' => common.days(count),
    'month' => common.months(count),
    _ => null,
  };
  return known?.text ?? '${grouped(count)} ${count == 1 ? one : '${one}s'}';
}
