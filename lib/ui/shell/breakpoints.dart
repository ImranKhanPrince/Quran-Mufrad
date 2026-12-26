import 'package:flutter/widgets.dart';

/// The five layouts, by window width (design spec 9.1).
///
/// Library and the root page lay out by the width of their own column
/// instead: use a `LayoutBuilder` there.
enum WindowClass {
  /// Below 600: bottom bar, one column, word sheet.
  compact(0),

  /// 600 to 759: rail; the word panel is a sheet, at most 560 wide.
  mediumNarrow(600),

  /// 760 to 999: rail, content, word pane 344.
  medium(760),

  /// 1000 to 1279: rail, content, word pane 384, hanging ayah numbers.
  mediumWide(1000),

  /// 1280 and up: rail, list pane 272, content, word pane 404.
  expanded(1280);

  const WindowClass(this.minWidth);

  final double minWidth;

  static WindowClass of(BuildContext context) => forWidth(MediaQuery.widthOf(context));

  static WindowClass forWidth(double width) => values.lastWhere((c) => width >= c.minWidth);

  /// Width of the navigation rail, its divider included.
  static const double railWidth = 72;

  /// Width of the list pane (surah list, library filters) when [hasListPane].
  static const double listPaneWidth = 272;

  bool get isCompact => this == compact;
  bool get hasRail => !isCompact;

  /// Whether the word panel is a side pane and not a sheet.
  bool get hasWordPane => index >= medium.index;

  /// For the reader ask [readerHasListPane] instead.
  bool get hasListPane => this == expanded;

  /// The least room for the text beside the reader's list of surahs.
  static const double readerMinWidth = 600;

  /// Whether Read shows its list of surahs as a pane in a window [width]
  /// wide: from 1280, and only where [readerMinWidth] is left for the text,
  /// which is from 1348. Below that the list slides over the word pane.
  static bool readerHasListPane(double width) {
    final window = forWidth(width);
    return window.hasListPane &&
        width - railWidth - listPaneWidth - window.wordPaneWidth >= readerMinWidth;
  }

  /// Width of the word pane, 0 where there is none.
  double get wordPaneWidth => switch (this) {
    compact || mediumNarrow => 0,
    medium => 344,
    mediumWide => 384,
    expanded => 404,
  };

  /// Side padding of the reader's text. In a wide column there is more, see
  /// `ReaderMetrics.gutterFor`.
  double get readerGutter => switch (this) {
    compact => 20,
    mediumNarrow || medium => 24,
    mediumWide => 36,
    expanded => 40,
  };
}
