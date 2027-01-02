import 'dart:math' as math;

import 'package:flutter/painting.dart';

import '../../core/core.dart' show ArabicFont, QuranText;
import '../../l10n/l10n.dart' show AppLanguage;
import '../widgets/balanced_text.dart';
import 'ayah_metrics.dart';

/// Measured widths, kept for as long as the app runs. The same forms return
/// all over the Quran, so most words of a new ayah are already here.
///
/// Sizes are few (the steps of the size slider); only the last [_sizesKept]
/// are remembered. Each font has widths of its own, and the glosses of each
/// language.
const int _sizesKept = 4;

final Map<(ArabicFont, double), Map<String, double>> _words = {};
final Map<(AppLanguage, double), Map<String, GlossSize>> _glosses = {};

final TextPainter _arabic = TextPainter(
  textDirection: TextDirection.rtl,
  textScaler: TextScaler.noScaling,
);

Map<String, T> _tableOf<K, T>(Map<K, Map<String, T>> tables, K size) {
  final table = tables[size];
  if (table != null) return table;
  if (tables.length >= _sizesKept) tables.remove(tables.keys.first);
  return tables[size] = {};
}

/// The width of [text] in its font at [metrics]' size.
double measureWord(QuranText text, AyahMetrics metrics) =>
    _tableOf(_words, (text.font, metrics.q))[text.text] ??= _measureWord(text, metrics);

double _measureWord(QuranText text, AyahMetrics metrics) {
  _arabic
    ..text = TextSpan(text: text.text, style: metrics.arabicStyle(text.font))
    ..layout();
  return _arabic.width;
}

/// How one gloss is set under its word.
class GlossSize {
  GlossSize(this.text, this.width, this.lines);

  /// The gloss with its hyphens tied, so that "for the God-conscious" breaks
  /// at a space.
  final String text;

  /// At most [AyahMetrics.glossMaxWidth], unless a single word of a Bangla gloss
  /// is wider.
  final double width;

  /// 1 to [AyahMetrics.glossMaxLines].
  final int lines;

  /// The width to set the text in so that its lines come out about equally
  /// long. Worked out when first painted.
  double? _balanced;
}

/// The size of [gloss], which must be trimmed.
GlossSize measureGloss(String gloss, AyahMetrics metrics) =>
    _tableOf(_glosses, (metrics.language, metrics.glossScale))[gloss] ??= _measureGloss(
      gloss,
      metrics,
    );

GlossSize _measureGloss(String gloss, AyahMetrics metrics) {
  var max = metrics.glossMaxWidth;
  var text = gloss.replaceAll('-', '-\u2060');
  var painter = _glossPainter(text, metrics, null)..layout();
  if (painter.minIntrinsicWidth > max) {
    // One long word, such as "All-Encompassing": it has to break somewhere.
    // A Bangla word, which cannot be broken at a hyphen, makes the gloss wider.
    painter.dispose();
    text = gloss;
    painter = _glossPainter(text, metrics, null)..layout();
    if (!metrics.breaksGlossWords) max = math.max(max, painter.minIntrinsicWidth.ceilToDouble());
  }
  var size = GlossSize(text, painter.width, 1);
  if (painter.width > max) {
    painter.layout(maxWidth: max);
    size = GlossSize(text, max, painter.computeLineMetrics().length);
  }
  painter.dispose();
  return size;
}

TextPainter _glossPainter(String text, AyahMetrics metrics, Color? color) => TextPainter(
  text: TextSpan(
    text: text,
    style: metrics.glossStyle.copyWith(color: color),
  ),
  textAlign: TextAlign.center,
  textDirection: TextDirection.ltr,
  textScaler: TextScaler.linear(metrics.glossScale),
  maxLines: metrics.glossMaxLines,
  ellipsis: '…',
);

/// [gloss], laid out centred in balanced lines, ready to paint.
TextPainter layoutGloss(String gloss, AyahMetrics metrics, Color color) {
  final size = measureGloss(gloss, metrics);
  final painter = _glossPainter(size.text, metrics, color);
  if (size.lines == 1) return painter..layout();
  final width = size._balanced ??= balancePainter(painter, size.width);
  return painter..layout(minWidth: width, maxWidth: width);
}
