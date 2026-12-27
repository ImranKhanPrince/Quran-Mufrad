import 'package:flutter/material.dart';

import '../shell/undo_bar.dart' show StandingRoom;
import '../theme/theme.dart';
import 'hit_area.dart';

/// How the user is touching a [Tappable] right now.
@immutable
class TapState {
  const TapState({this.hovered = false, this.pressed = false, this.focused = false});

  final bool hovered;
  final bool pressed;

  /// Focused by keyboard (never after a touch).
  final bool focused;

  /// Hovered or pressed.
  bool get active => hovered || pressed;
}

/// Makes any area tappable with the app's own feedback (design spec,
/// section 5): `sunken` behind it while pressed or hovered, a 2px outline on
/// keyboard focus, Enter and Space, a pointer cursor, a 44px target, and one
/// labelled node for screen readers.
///
/// ```dart
/// Tappable(
///   onTap: () => open(row),
///   radius: AppRadius.row,
///   outset: const EdgeInsets.symmetric(horizontal: 12), // spec 7.8
///   selected: isOpen,
///   child: …)
/// ```
///
/// Controls that draw their own states use [Tappable.builder], which paints
/// only the focus outline.
class Tappable extends StatefulWidget {
  const Tappable({
    super.key,
    required this.onTap,
    required Widget this.child,
    this.onLongPress,
    this.radius = AppRadius.row,
    this.outset = EdgeInsets.zero,
    this.focusOffset = 2,
    this.minSize = const Size.square(AppSpace.minTarget),
    this.selected = false,
    this.showSelectedFill = true,
    this.semanticLabel,
    this.isButton = true,
    this.inGroup = false,
    this.toggled,
    this.mergeSemantics = true,
    this.focusNode,
    this.autofocus = false,
    this.focusColor,
  }) : builder = null,
       fill = true;

  const Tappable.builder({
    super.key,
    required this.onTap,
    required Widget Function(BuildContext context, TapState state) this.builder,
    this.onLongPress,
    this.radius = AppRadius.control,
    this.outset = EdgeInsets.zero,
    this.focusOffset = 2,
    this.minSize = const Size.square(AppSpace.minTarget),
    this.selected = false,
    this.semanticLabel,
    this.isButton = true,
    this.inGroup = false,
    this.toggled,
    this.mergeSemantics = true,
    this.focusNode,
    this.autofocus = false,
    this.focusColor,
  }) : child = null,
       showSelectedFill = false,
       fill = false;

  /// Null turns the area off: no feedback, no focus, no button for screen
  /// readers. The child looks the same.
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Widget? child;
  final Widget Function(BuildContext context, TapState state)? builder;

  /// Corners of the fill and of the focus outline.
  final double radius;

  /// How far the fill and the outline reach past the child. Painted only:
  /// the layout does not change.
  final EdgeInsets outset;

  /// Gap between the area and the focus outline. Use a negative value where
  /// a clip or a neighbour would hide an outline on the outside.
  final double focusOffset;

  final Size minSize;

  /// Keeps the `sunken` fill on, and tells screen readers.
  final bool selected;

  /// Turn off where something else shows what is selected.
  final bool showSelectedFill;

  /// Replaces everything the child would say.
  final String? semanticLabel;
  final bool isButton;

  /// One of several choices of which one is on ([selected]): chips in a
  /// single-choice row, segments.
  final bool inGroup;

  /// For switches and toggles: the state screen readers announce.
  final bool? toggled;

  /// Turn off when the child holds further controls of its own.
  final bool mergeSemantics;

  /// Whether this widget paints the pressed, hover and selected fill.
  final bool fill;

  /// The colour of the focus outline, where gold would not show.
  final Color? focusColor;
  final FocusNode? focusNode;
  final bool autofocus;

  @override
  State<Tappable> createState() => _TappableState();
}

class _TappableState extends State<Tappable> {
  bool _hovered = false;
  bool _pressed = false;
  bool _focused = false;

  bool get _enabled => widget.onTap != null || widget.onLongPress != null;

  void _set({bool? hovered, bool? pressed, bool? focused}) {
    if (!mounted) return;
    setState(() {
      _hovered = hovered ?? _hovered;
      _pressed = pressed ?? _pressed;
      _focused = focused ?? _focused;
    });
  }

  void _onFocusHighlight(bool on) {
    _set(focused: on);
    if (on) _clearOfMessage();
  }

  /// The Tab key scrolls a list just far enough to show this area, at its very
  /// foot. While a standing message lies there, it has to come further up.
  void _clearOfMessage() {
    if (StandingRoom.of(context) == 0) return;
    // The scrolling of the Tab key comes first.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_focused || MediaQuery.viewInsetsOf(context).bottom > 0) return;
      final box = context.findRenderObject()! as RenderBox;
      final covered = StandingRoom.of(context) + MediaQuery.viewPaddingOf(context).bottom;
      final area = Offset.zero & box.size;
      box.showOnScreen(rect: area.expandToInclude(area.shift(Offset(0, covered))));
    });
  }

  @override
  void didUpdateWidget(Tappable old) {
    super.didUpdateWidget(old);
    if (!_enabled) _hovered = _pressed = _focused = false;
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final state = TapState(hovered: _hovered, pressed: _pressed, focused: _focused);
    final showFill = widget.fill && (state.active || (widget.selected && widget.showSelectedFill));
    final label = widget.semanticLabel;

    Widget child = widget.child ?? widget.builder!(context, state);
    if (label != null) child = ExcludeSemantics(child: child);
    child = CustomPaint(
      painter: showFill ? _AreaPainter(c.sunken, widget.radius, widget.outset, fill: true) : null,
      foregroundPainter: _focused
          ? _AreaPainter(widget.focusColor ?? c.gold, widget.radius, widget.outset,
              offset: widget.focusOffset)
          : null,
      child: child,
    );
    child = Semantics(
      button: widget.isButton && _enabled ? true : null,
      selected: widget.inGroup || widget.selected ? widget.selected : null,
      inMutuallyExclusiveGroup: widget.inGroup ? true : null,
      toggled: widget.toggled,
      label: label,
      child: child,
    );
    if (_enabled) {
      child = FocusableActionDetector(
        focusNode: widget.focusNode,
        autofocus: widget.autofocus,
        onShowFocusHighlight: _onFocusHighlight,
        actions: {
          if (widget.onTap != null)
            ActivateIntent: CallbackAction<ActivateIntent>(
              onInvoke: (_) {
                widget.onTap?.call();
                return null;
              },
            ),
        },
        // Not the detector's own hover, which on Android stays off until a key
        // is pressed.
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => _set(hovered: true),
          onExit: (_) => _set(hovered: false),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onTap,
            onLongPress: widget.onLongPress,
            onTapDown: (_) => _set(pressed: true),
            onTapUp: (_) => _set(pressed: false),
            onTapCancel: () => _set(pressed: false),
            child: child,
          ),
        ),
      );
    }
    return HitArea(
      minSize: _enabled ? widget.minSize : Size.zero,
      mergeSemantics: widget.mergeSemantics,
      child: child,
    );
  }
}

/// Paints a rounded area around the child: filled, or as a 2px outline.
class _AreaPainter extends CustomPainter {
  const _AreaPainter(this.color, this.radius, this.outset, {this.fill = false, this.offset = 0});

  static const double _line = 2;

  final Color color;
  final double radius;
  final EdgeInsets outset;
  final bool fill;
  final double offset;

  @override
  void paint(Canvas canvas, Size size) {
    final area = outset.inflateRect(Offset.zero & size);
    final paint = Paint()..color = color;
    if (fill) {
      canvas.drawRRect(RRect.fromRectAndRadius(area, Radius.circular(radius)), paint);
      return;
    }
    final grow = offset + _line / 2;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        area.inflate(grow),
        Radius.circular((radius + grow).clamp(0, double.infinity)),
      ),
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = _line,
    );
  }

  @override
  bool shouldRepaint(_AreaPainter old) =>
      old.color != color ||
      old.radius != radius ||
      old.outset != outset ||
      old.fill != fill ||
      old.offset != offset;
}
