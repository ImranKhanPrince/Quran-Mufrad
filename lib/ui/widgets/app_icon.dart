import 'package:flutter/widgets.dart';

import '../theme/theme.dart';
import 'svg_path.dart';

/// One line icon: SVG path data on a square grid.
@immutable
class AppIconData {
  const AppIconData(this.path, {required this.grid, required this.size, required this.stroke});

  final String path;

  /// Side of the square the path is drawn on.
  final double grid;

  /// Size the icon is normally shown at.
  final double size;

  /// Stroke width in grid units.
  final double stroke;
}

/// Every icon of the app (design spec 7.3 and 16.1).
abstract final class AppIcons {
  static const read = AppIconData(
    'M12 6.8C10 5.3 7 4.8 3.5 5.2v12.6c3.5-.4 6.5.1 8.5 1.6 2-1.5 5-2 8.5-1.6V5.2'
    'C17 4.8 14 5.3 12 6.8zM12 6.8v12.6',
    grid: 24,
    size: 22,
    stroke: 1.6,
  );
  static const revise = AppIconData(
    'M6 7.5h9a2 2 0 0 1 2 2v8a2 2 0 0 1 -2 2h-9a2 2 0 0 1 -2 -2v-8a2 2 0 0 1 2 -2z'
    'M8 4.5h10a2 2 0 0 1 2 2v9M8 15.5h5',
    grid: 24,
    size: 22,
    stroke: 1.6,
  );
  static const library = AppIconData(
    'M5 4.5v15M9.5 4.5v15M14 5l4.5 14.2',
    grid: 24,
    size: 22,
    stroke: 1.6,
  );
  static const dictionary = AppIconData(
    'M6 4.5h10.5A1.5 1.5 0 0 1 18 6v13.5H7.5A1.5 1.5 0 0 1 6 18z'
    'M6 18a1.5 1.5 0 0 1 1.5-1.5H18M9.5 8.5h5M9.5 11.5h3',
    grid: 24,
    size: 22,
    stroke: 1.6,
  );
  static const settings = AppIconData(
    'M4 8h8.5M17.5 8H20M4 16h2.5M11.5 16H20'
    'M12.5 8a2.5 2.5 0 1 0 5 0a2.5 2.5 0 1 0 -5 0z'
    'M6.5 16a2.5 2.5 0 1 0 5 0a2.5 2.5 0 1 0 -5 0z',
    grid: 24,
    size: 22,
    stroke: 1.6,
  );

  static const chevronDown = AppIconData('M4 6.5 8 10.5l4-4', grid: 16, size: 14, stroke: 1.5);
  static const chevronRight = AppIconData('M6.5 4 10.5 8l-4 4', grid: 16, size: 14, stroke: 1.5);

  /// The back arrow.
  static const chevronLeft = AppIconData('M9.5 4 5.5 8l4 4', grid: 16, size: 16, stroke: 1.5);
  static const check = AppIconData('M3.5 8.5 6.5 11.5 12.5 4.5', grid: 16, size: 15, stroke: 1.8);
  static const plus = AppIconData('M8 3.5v9M3.5 8h9', grid: 16, size: 16, stroke: 1.5);
  static const cross = AppIconData(
    'M4.5 4.5 11.5 11.5M11.5 4.5 4.5 11.5',
    grid: 16,
    size: 16,
    stroke: 1.5,
  );
  static const search = AppIconData(
    'M2.75 7a4.25 4.25 0 1 0 8.5 0a4.25 4.25 0 1 0 -8.5 0zM10.2 10.2 13.5 13.5',
    grid: 16,
    size: 16,
    stroke: 1.5,
  );
  static const pencil = AppIconData(
    'M3 13l.7-2.8L10.9 3a1.3 1.3 0 0 1 1.9 0l.2.2a1.3 1.3 0 0 1 0 1.9L5.8 12.3z',
    grid: 16,
    size: 14,
    stroke: 1.3,
  );

  static const values = [
    read, revise, library, dictionary, settings, //
    chevronDown, chevronRight, chevronLeft, check, plus, cross, search, pencil,
  ];
}

/// Draws an [AppIconData]. Decorative: the control around it carries the
/// label for screen readers.
class AppIcon extends StatelessWidget {
  const AppIcon(this.icon, {super.key, this.color, this.size});

  final AppIconData icon;

  /// Defaults to the colour of the surrounding text.
  final Color? color;

  /// Defaults to the icon's own size.
  final double? size;

  @override
  Widget build(BuildContext context) {
    final color =
        this.color ?? DefaultTextStyle.of(context).style.color ?? AppColors.of(context).t1;
    return CustomPaint(size: Size.square(size ?? icon.size), painter: _IconPainter(icon, color));
  }
}

class _IconPainter extends CustomPainter {
  const _IconPainter(this.icon, this.color);

  final AppIconData icon;
  final Color color;

  static final Map<String, Path> _paths = {};

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width / icon.grid)
      ..drawPath(
        _paths[icon.path] ??= parseSvgPath(icon.path),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = icon.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = color,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_IconPainter old) => old.icon != icon || old.color != color;
}
