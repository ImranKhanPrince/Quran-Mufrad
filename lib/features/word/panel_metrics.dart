import 'package:flutter/widgets.dart';

import '../../l10n/l10n.dart';
import '../../ui/shell/shell.dart';

/// [style] with a line of [line] logical pixels, where the panel sets it closer
/// or wider than the type scale does. Bangla keeps the line of its own style: a
/// closer one has no room for its signs.
TextStyle onLine(TextStyle style, double line) =>
    appLanguage.value == AppLanguage.bn ? style : style.copyWith(height: line / style.fontSize!);

/// The measures of the word panel that differ between window sizes (design
/// spec 7.4).
@immutable
class PanelMetrics {
  const PanelMetrics._({
    required this.side,
    required this.top,
    required this.bottom,
    required this.wordSize,
    required this.aboveMark,
    required this.belowMark,
    required this.belowMeta,
    required this.headerHeight,
    required this.rowPadding,
    required this.rowHeight,
    required this.sectionTop,
    required this.sectionBottom,
    required this.breakdownTop,
    required this.breakdownBottom,
    required this.lemmaTop,
    required this.lemmaBottom,
    required this.actionsTop,
  });

  static const _phone = PanelMetrics._(
    side: 20,
    top: 0,
    bottom: 24,
    wordSize: 36,
    aboveMark: 7,
    belowMark: 10,
    belowMeta: 12,
    headerHeight: 32,
    rowPadding: 6,
    rowHeight: 60,
    sectionTop: 12,
    sectionBottom: 14,
    breakdownTop: 8,
    breakdownBottom: 10,
    lemmaTop: 6,
    lemmaBottom: 8,
    actionsTop: 10,
  );

  static const _medium = PanelMetrics._(
    side: 24,
    top: 18,
    bottom: 24,
    wordSize: 44,
    aboveMark: 9,
    belowMark: 14,
    belowMeta: 16,
    headerHeight: 38,
    rowPadding: 8,
    rowHeight: 64,
    sectionTop: 12,
    sectionBottom: 14,
    breakdownTop: 8,
    breakdownBottom: 10,
    lemmaTop: 6,
    lemmaBottom: 8,
    actionsTop: 12,
  );

  static const _expanded = PanelMetrics._(
    side: 28,
    top: 10,
    bottom: 16,
    wordSize: 44,
    aboveMark: 8,
    belowMark: 10,
    belowMeta: 10,
    headerHeight: 34,
    rowPadding: 6,
    rowHeight: 60,
    sectionTop: 9,
    sectionBottom: 10,
    breakdownTop: 9,
    breakdownBottom: 10,
    lemmaTop: 0,
    lemmaBottom: 4,
    actionsTop: 12,
  );

  static PanelMetrics of(BuildContext context) => switch (WindowClass.of(context)) {
    WindowClass.compact => _phone,
    WindowClass.expanded => _expanded,
    _ => _medium,
  };

  /// Left and right of everything.
  final double side;

  /// Above the heading in a side pane.
  final double top;

  /// Under the last section.
  final double bottom;

  /// Arabic size of the heading.
  final double wordSize;
  final double aboveMark;
  final double belowMark;
  final double belowMeta;

  /// "Guess, then reveal".
  final double headerHeight;

  /// Above and below the answers.
  final double rowPadding;
  final double rowHeight;
  final double sectionTop;
  final double sectionBottom;
  final double breakdownTop;
  final double breakdownBottom;
  final double lemmaTop;
  final double lemmaBottom;

  /// Above the buttons, and at least this much below them.
  final double actionsTop;
}
