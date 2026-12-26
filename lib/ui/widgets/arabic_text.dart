import 'package:flutter/widgets.dart';

import '../theme/theme.dart';

/// Interface Arabic (design spec 3.2): lemmas, root letters, patterns, surah
/// names. Reader and flashcard lines come from the line engine instead.
///
/// The box is 2.0em high with the baseline 1.482em from its top, see
/// [baselineOf]. The text ignores the system text size and is never clipped.
///
/// ```dart
/// ArabicText(lemma.text, size: 26)
/// ArabicText(root.spaced, size: 17, color: c.t2)
/// ```
class ArabicText extends StatelessWidget {
  const ArabicText(this.text, {super.key, required this.size, this.color, this.semanticsLabel});

  final String text;
  final double size;

  /// `t1` (the default), `t2` or `t3`; nothing else.
  final Color? color;
  final String? semanticsLabel;

  /// Distance from the top of the box to the baseline at [size].
  static double baselineOf(double size) => AppType.arabicBaseline * size;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: AppType.arabic(size, color ?? AppColors.of(context).t1),
    textDirection: TextDirection.rtl,
    textScaler: TextScaler.noScaling,
    softWrap: false,
    maxLines: 1,
    overflow: TextOverflow.visible,
    semanticsLabel: semanticsLabel,
  );
}

final _arabicRun = RegExp(r'[\u0600-\u06FF][\u0600-\u06FF\s]*[\u0600-\u06FF]|[\u0600-\u06FF]');

/// Whether [text] has Arabic in it.
bool hasArabic(String text) => text.contains(_arabicRun);

/// [text] with its Arabic words set in Amiri Quran at [arabicSize] on the
/// Latin baseline, without making the line taller. For short interface
/// messages such as "Collected يُوقِنُونَ".
TextSpan mixedSpan(
  BuildContext context,
  String text,
  TextStyle style, {
  required double arabicSize,
}) {
  final arabic = AppType.arabic(
    arabicSize / MediaQuery.textScalerOf(context).scale(1),
    style.color,
  ).copyWith(height: 0.8);
  final spans = <TextSpan>[];
  var end = 0;
  for (final m in _arabicRun.allMatches(text)) {
    if (m.start > end) {
      // One more space, since the Arabic looks closer to the Latin than it is.
      spans.add(TextSpan(text: '${text.substring(end, m.start)}\u00A0'));
    }
    spans.add(TextSpan(text: m.group(0), style: arabic));
    end = m.end;
  }
  if (end < text.length) spans.add(TextSpan(text: text.substring(end)));
  return TextSpan(style: style, children: spans);
}
