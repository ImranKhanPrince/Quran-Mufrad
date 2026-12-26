import 'dart:ui';

final _token = RegExp(r'([A-Za-z])|(-?(?:\d+\.\d*|\.\d+|\d+))');

/// Turns SVG path data into a [Path]. Covers the commands the app's icons
/// use: M, L, H, V, C, A and Z, absolute and relative, with repeats.
Path parseSvgPath(String data) {
  final tokens = [for (final m in _token.allMatches(data)) m.group(0)!];
  final path = Path();
  var i = 0;
  var at = Offset.zero;
  var start = Offset.zero;
  var command = '';

  bool isCommand(String t) => t.length == 1 && RegExp('[A-Za-z]').hasMatch(t);
  double number() => double.parse(tokens[i++]);

  while (i < tokens.length) {
    if (isCommand(tokens[i])) {
      command = tokens[i++];
    } else if (command == 'M') {
      command = 'L'; // further pairs after a move are lines
    } else if (command == 'm') {
      command = 'l';
    }
    final origin = command == command.toLowerCase() ? at : Offset.zero;
    Offset point() => origin + Offset(number(), number());
    switch (command.toUpperCase()) {
      case 'M':
        at = start = point();
        path.moveTo(at.dx, at.dy);
      case 'L':
        at = point();
        path.lineTo(at.dx, at.dy);
      case 'H':
        at = Offset(origin.dx + number(), at.dy);
        path.lineTo(at.dx, at.dy);
      case 'V':
        at = Offset(at.dx, origin.dy + number());
        path.lineTo(at.dx, at.dy);
      case 'C':
        final a = point();
        final b = point();
        at = point();
        path.cubicTo(a.dx, a.dy, b.dx, b.dy, at.dx, at.dy);
      case 'A':
        final radius = Radius.elliptical(number(), number());
        final rotation = number();
        final large = number() == 1;
        final sweep = number() == 1;
        at = point();
        path.arcToPoint(at, radius: radius, rotation: rotation, largeArc: large, clockwise: sweep);
      case 'Z':
        path.close();
        at = start;
      default:
        throw FormatException('Unsupported path command "$command"', data);
    }
  }
  return path;
}
