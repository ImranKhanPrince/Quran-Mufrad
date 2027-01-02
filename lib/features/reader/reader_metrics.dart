import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../core/core.dart' show Settings;
import '../../ui/ayah/ayah.dart';
import '../../ui/shell/shell.dart';
import '../../ui/theme/theme.dart';

/// Every measure of the reader's text column (design spec 7.1 and 9.2).
/// Compares by value: rows stay valid as long as this and the width do.
@immutable
class ReaderMetrics {
  const ReaderMetrics({
    required this.ayah,
    required this.gutter,
    required this.top,
    required this.bottom,
    required this.leadTop,
    required this.numberHeight,
    required this.numberColumn,
    required this.translation,
    required this.translationMaxWidth,
    required this.textScaler,
    required this.showTranslation,
    this.linkHeight = 0,
  });

  /// For a page [width] wide.
  factory ReaderMetrics.of(BuildContext context, Settings settings, {required double width}) {
    final window = WindowClass.of(context);
    final hangs = window.index >= WindowClass.mediumWide.index;
    final (top, bottom, lead) = switch (window) {
      WindowClass.compact => (16.0, 22.0, 0.0),
      WindowClass.expanded => (20.0, 28.0, 6.0),
      _ => (18.0, 26.0, 4.0),
    };
    return ReaderMetrics(
      ayah: AyahMetrics.readerOf(context, settings),
      gutter: gutterFor(window, width),
      top: top,
      bottom: bottom,
      leadTop: lead,
      numberHeight: hangs ? 0 : scaled(context, 16).roundToDouble(),
      numberColumn: hangs ? scaled(context, 48).roundToDouble() : 0,
      translation: hangs ? AppType.translationWide : AppType.translation,
      translationMaxWidth: hangs ? 560 : double.infinity,
      textScaler: MediaQuery.textScalerOf(context),
      showTranslation: settings.showTranslation,
      linkHeight: AppSpace.minTarget,
    );
  }

  /// The widest the text gets, the column of hanging numbers included. On a
  /// wide monitor the Arabic would otherwise end far from its translation.
  static const double maxBlockWidth = 760;

  /// Space on each side of the text of a page [width] wide. The bar above it
  /// has the same.
  static double gutterFor(WindowClass window, double width) =>
      math.max(window.readerGutter, ((width - maxBlockWidth) / 2).ceilToDouble());

  /// Between the number and the first line. A number that hangs beside the
  /// line leaves the same space above it.
  static const double numberGap = 2;

  /// The translation starts this far below the last line.
  static const double translationGap = 6;

  final AyahMetrics ayah;
  final double gutter;

  /// Space above and below each ayah.
  final double top;
  final double bottom;

  /// Extra space under the bar when the text starts with the top of an ayah:
  /// above the first of the surah, and above the one the reader opens at.
  final double leadTop;

  /// Height of the ayah number above the lines, 0 when it hangs beside them.
  final double numberHeight;

  /// Width of the column for hanging ayah numbers, 0 below 1000.
  final double numberColumn;
  final TextStyle translation;
  final double translationMaxWidth;
  final TextScaler textScaler;
  final bool showTranslation;

  /// The least height of the foot of an ayah without a translation, where the
  /// link to the tafsir has to have room to be tapped. With one, the foot is
  /// always higher than that, and no more is added.
  final double linkHeight;

  /// [bottom] where the ayah has no translation.
  double get bottomWithoutText => math.max(bottom, linkHeight);

  bool get numberHangs => numberColumn > 0;

  /// From the left edge of the page to the text column.
  double get textLeft => gutter + numberColumn;

  /// Width of the Arabic lines on a page [width] wide.
  double textWidth(double width) => math.max(1, width - 2 * gutter - numberColumn);

  double translationWidth(double width) => math.min(textWidth(width), translationMaxWidth);

  /// Height of one line of translation, which is also the first line of a
  /// veil.
  double get translationLine => textScaler.scale(translation.fontSize!) * translation.height!;

  Object get _values => (
    ayah,
    gutter,
    top,
    bottom,
    leadTop,
    numberHeight,
    numberColumn,
    translation,
    translationMaxWidth,
    textScaler,
    showTranslation,
    linkHeight,
  );

  @override
  bool operator ==(Object other) => other is ReaderMetrics && other._values == _values;

  @override
  int get hashCode => _values.hashCode;
}
