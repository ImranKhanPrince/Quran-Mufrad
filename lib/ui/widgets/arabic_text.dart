import 'package:flutter/widgets.dart';

import '../../core/core.dart' show QuranText;
import '../shell/app_scope.dart';
import '../theme/theme.dart';

/// Interface Arabic (design spec 3.2). Reader and flashcard lines come from the
/// line engine instead.
///
/// The plain constructor is for what stays in Amiri: roots, single letters and
/// surah names. Words of the Quran and of the dictionary follow the font the
/// user chose: a word of the Quran is an [ArabicText.quran], a dictionary word,
/// a word piece, a form or a family pattern an [ArabicWord].
///
/// The box is 2.0em high with the baseline 1.482em from its top, see
/// [baselineOf]. The text ignores the system text size and is never clipped.
///
/// ```dart
/// ArabicText(root.spaced, size: 17, color: c.t2)
/// ArabicText.quran(script.plainTextOf(word), size: 44)
/// ArabicWord(lemma.text, size: 26)
/// ```
class ArabicText extends StatelessWidget {
  const ArabicText(this.text, {super.key, required this.size, this.color, this.semanticsLabel})
    : _quran = null;

  /// [text] in its own font. The box and the baseline are the same for every
  /// font.
  ArabicText.quran(QuranText text, {super.key, required this.size, this.color})
    : text = text.text,
      semanticsLabel = text.spoken,
      _quran = text;

  final String text;
  final QuranText? _quran;
  final double size;

  /// `t1` (the default), `t2` or `t3`; nothing else.
  final Color? color;
  final String? semanticsLabel;

  /// Distance from the top of the box to the baseline at [size].
  static double baselineOf(double size) => AppType.arabicBaseline * size;

  TextStyle _styleIn(Color color) => _quran?.style(size, color) ?? AppType.arabic(size, color);

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: _styleIn(color ?? AppColors.of(context).t1),
    strutStyle: _quran?.strut(size),
    textDirection: TextDirection.rtl,
    textScaler: TextScaler.noScaling,
    softWrap: false,
    maxLines: 1,
    overflow: TextOverflow.visible,
    semanticsLabel: semanticsLabel,
  );
}

/// A dictionary word, a word piece, a form or a family pattern, spelled for the
/// font the user chose. [word] is as the data have it: `lemma.text`,
/// `segment.form`, `family.perfect`. To measure one, ask
/// `AppScope.of(context).script.spell(word).width(size)`.
///
/// ```dart
/// ArabicWord(lemma.text, size: 32)
/// ```
class ArabicWord extends StatelessWidget {
  const ArabicWord(this.word, {super.key, required this.size, this.color});

  final String word;
  final double size;

  /// As in [ArabicText].
  final Color? color;

  @override
  Widget build(BuildContext context) =>
      ArabicText.quran(AppScope.of(context).script.spell(word), size: size, color: color);
}

final _arabicRun = RegExp(r'[\u0600-\u06FF][\u0600-\u06FF\s]*[\u0600-\u06FF]|[\u0600-\u06FF]');

/// Whether [text] has Arabic in it.
bool hasArabic(String text) => text.contains(_arabicRun);

/// [text] with its Arabic words set in Amiri Quran at [arabicSize] on the
/// Latin baseline, without making the line taller. For notes, where the Arabic
/// is what the user typed. A [word] of the Quran or the dictionary comes last,
/// in its own font, for messages such as "Collected يُوقِنُونَ".
TextSpan mixedSpan(
  BuildContext context,
  String text,
  TextStyle style, {
  required double arabicSize,
  QuranText? word,
}) {
  // The text around it is scaled, Arabic is not.
  final size = arabicSize / MediaQuery.textScalerOf(context).scale(1);
  final arabic = AppType.arabic(size, style.color).copyWith(height: 0.8);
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
  if (word != null) {
    spans
      ..add(const TextSpan(text: ' \u00A0'))
      ..add(
        TextSpan(
          text: word.text,
          semanticsLabel: word.spoken,
          // Low enough that the line keeps the height of the Latin.
          style: word.style(size, style.color).copyWith(height: 0.6),
        ),
      );
  }
  return TextSpan(style: style, children: spans);
}
