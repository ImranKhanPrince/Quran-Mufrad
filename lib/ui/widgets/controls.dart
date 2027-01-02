import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/l10n.dart';
import '../shell/breakpoints.dart';
import '../theme/theme.dart';
import 'app_icon.dart';
import 'tappable.dart';

/// A filter chip, 36 high (design spec 7.5). Put chips in a [Wrap] with
/// `spacing: 7, runSpacing: 8`.
///
/// ```dart
/// AppChip('Learning', count: 9, selected: …, onTap: …, singleChoice: true)
/// AppChip('Root', count: 2, dash: true, selected: …, onTap: …)
/// ```
class AppChip extends StatelessWidget {
  const AppChip(
    this.label, {
    super.key,
    required this.onTap,
    this.count,
    this.selected = false,
    this.dash = false,
    this.singleChoice = false,
    this.dense = false,
  });

  final String label;
  final int? count;
  final bool selected;

  /// Shows the small grey "not yet" mark before the label (library filters
  /// under "Missing").
  final bool dash;

  /// Whether choosing this chip deselects its neighbours.
  final bool singleChoice;

  /// Narrower, for a row that would not fit otherwise.
  final bool dense;
  final VoidCallback? onTap;

  double get _padding => dense ? 9 : 12;
  double get _gap => dense ? 5 : 7;

  /// Its width when selected, which is when it is widest.
  double widthIn(BuildContext context) {
    double measure(String text, int weight) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: AppType.action.weight(weight)),
        textDirection: TextDirection.ltr,
        textScaler: MediaQuery.textScalerOf(context),
      )..layout();
      final width = painter.width;
      painter.dispose();
      return width;
    }

    // With the border on both sides.
    return 2 * (_padding + 1) +
        (dash ? 6 + _gap : 0) +
        measure(label, 600) +
        (count == null ? 0 : _gap + measure(l10n.library.filterCount(count!), 400));
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final color = selected ? c.onAccent : c.t1;
    final count = this.count;
    return Tappable.builder(
      onTap: onTap,
      radius: AppRadius.chip,
      selected: selected,
      inGroup: singleChoice,
      toggled: singleChoice ? null : selected,
      builder: (context, state) => Container(
        height: scaled(context, 36),
        padding: EdgeInsets.symmetric(horizontal: _padding),
        decoration: BoxDecoration(
          color: selected
              ? (state.active ? c.accentActive : c.accent)
              : (state.active ? c.sunken : null),
          border: Border.all(color: selected ? Colors.transparent : c.border),
          borderRadius: BorderRadius.circular(AppRadius.chip),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (dash) ...[
              SizedBox(
                width: 6,
                height: 2,
                child: ColoredBox(color: selected ? c.onAccent : c.mark),
              ),
              SizedBox(width: _gap),
            ],
            Text(label, style: AppType.action.weight(selected ? 600 : 500).on(color)),
            if (count != null) ...[
              SizedBox(width: _gap),
              Text(
                l10n.library.filterCount(count),
                style: AppType.action.weight(400).on(selected ? c.onAccent : c.t3),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// One choice out of a few, side by side (design spec 7.5).
///
/// It is as wide as its labels need. Give it [minWidth] (220 on the Revise
/// start screen) or [width] (a filter pane) to make it wider; the segments
/// then share the room.
///
/// ```dart
/// SegmentedControl<AppTheme>(
///   segments: const {AppTheme.system: 'System', AppTheme.light: 'Light', AppTheme.dark: 'Dark'},
///   value: settings.theme,
///   onChanged: (theme) => …)
/// ```
class SegmentedControl<T> extends StatelessWidget {
  const SegmentedControl({
    super.key,
    required this.segments,
    required this.value,
    required this.onChanged,
    this.minWidth = 0,
    this.width,
  });

  /// The choices in order, with their labels.
  final Map<T, String> segments;
  final T value;
  final ValueChanged<T> onChanged;
  final double minWidth;

  /// Exact outer width; overrides [minWidth].
  final double? width;

  static const double _track = 3;
  static const double _padding = 15;

  /// Height of the whole control, 44 at the usual text size.
  static double _heightOf(BuildContext context) => scaled(context, 38) + 2 * _track;

  /// Shares [total] equally, except that no segment gets less than its label
  /// needs. [needs] are the smallest widths.
  static List<double> shareWidth(List<double> needs, double total) {
    final widths = List<double>.of(needs);
    final open = {for (var i = 0; i < needs.length; i++) i};
    var left = total;
    while (open.isNotEmpty) {
      final share = left / open.length;
      final tooWide = open.where((i) => needs[i] > share).toList();
      if (tooWide.isEmpty || tooWide.length == open.length) {
        for (final i in open) {
          widths[i] = tooWide.isEmpty ? share : needs[i];
        }
        break;
      }
      for (final i in tooWide) {
        left -= needs[i];
        open.remove(i);
      }
    }
    return widths;
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    final style = AppType.action.copyWith(height: 1);

    // Measured in the selected weight, so choosing moves nothing.
    final needs = [
      for (final label in segments.values)
        (TextPainter(
              text: TextSpan(text: label, style: style.weight(600)),
              textDirection: TextDirection.ltr,
              textScaler: scaler,
            )..layout()).width.roundToDouble() +
            _padding * 2,
    ];
    final natural = needs.fold(0.0, (sum, w) => sum + w);
    final outer = width ?? minWidth;
    final widths = shareWidth(needs, outer - _track * 2 > natural ? outer - _track * 2 : natural);

    return Container(
      // The track above and below belongs to the segments, so that they can be
      // touched up to its edge.
      height: _heightOf(context),
      padding: const EdgeInsets.symmetric(horizontal: _track),
      decoration: BoxDecoration(
        color: c.sunken,
        borderRadius: BorderRadius.circular(AppRadius.control),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (i, segment) in segments.entries.indexed)
            _Segment(
              label: segment.value,
              width: widths[i],
              selected: segment.key == value,
              style: style,
              onTap: () {
                if (segment.key != value) onChanged(segment.key);
              },
            ),
        ],
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    required this.label,
    required this.width,
    required this.selected,
    required this.style,
    required this.onTap,
  });

  final String label;
  final double width;
  final bool selected;
  final TextStyle style;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Tappable.builder(
      onTap: onTap,
      radius: AppRadius.segment,
      minSize: Size(AppSpace.minTarget, SegmentedControl._heightOf(context)),
      selected: selected,
      inGroup: true,
      builder: (context, state) => Container(
        width: width,
        height: scaled(context, 38),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected
              ? c.selectedSegment
              : state.active
              ? c.sunkenActive
              : null,
          border: selected
              ? Border.all(color: c.border, strokeAlign: BorderSide.strokeAlignOutside)
              : null,
          borderRadius: BorderRadius.circular(AppRadius.segment),
        ),
        child: Text(
          label,
          softWrap: false,
          style: style.weight(selected ? 600 : 500).on(selected ? c.t1 : c.t2),
        ),
      ),
    );
  }
}

/// A search field, 44 high (design spec 7.5). Compare what was typed with
/// `foldForSearch`, so vowel marks and diacritics do not matter.
///
/// ```dart
/// SearchField(controller: query, hint: 'Arabic, meaning or root', onChanged: …)
/// ```
class SearchField extends StatefulWidget {
  const SearchField({
    super.key,
    required this.hint,
    this.controller,
    this.onChanged,
    this.onSubmitted,
    this.onClear,
    this.focusNode,
    this.autofocus = false,
  });

  final String hint;
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  /// Puts a cross at the right end while something is typed. It must clear
  /// [controller].
  final VoidCallback? onClear;
  final FocusNode? focusNode;
  final bool autofocus;

  @override
  State<SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<SearchField> {
  static final _arabic = RegExp('[\u0600-\u06FF]');

  FocusNode? _ownFocus;
  TextEditingController? _ownController;
  FocusNode get _focus => widget.focusNode ?? (_ownFocus ??= FocusNode());
  TextEditingController get _text =>
      widget.controller ?? (_ownController ??= TextEditingController());

  @override
  void dispose() {
    _ownFocus?.dispose();
    _ownController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final style = AppType.body
        .weight(400)
        .copyWith(fontSize: WindowClass.of(context).hasListPane ? 14.5 : 15);
    return ListenableBuilder(
      listenable: Listenable.merge([_text, _focus]),
      builder: (context, _) {
        final clears = widget.onClear != null && _text.text.isNotEmpty;
        final arabic = _arabic.hasMatch(_text.text);
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _focus.requestFocus,
          child: Container(
            height: scaled(context, 44),
            padding: EdgeInsets.only(left: 13, right: clears ? 0 : 13),
            decoration: BoxDecoration(
              color: c.sunken,
              borderRadius: BorderRadius.circular(AppRadius.control),
            ),
            // Always present, so that the ring coming and going never changes
            // the shape of the tree above the TextField: a new parent would
            // give the field a new state, which has focus but no connection
            // to the keyboard, and typing would stop after the first key.
            foregroundDecoration: BoxDecoration(
              border: Border.all(
                color:
                    _focus.hasFocus &&
                        FocusManager.instance.highlightMode == FocusHighlightMode.traditional
                    ? c.gold
                    : const Color(0x00000000),
                width: 2,
              ),
              borderRadius: BorderRadius.circular(AppRadius.control),
            ),
            child: Row(
              children: [
                AppIcon(AppIcons.search, color: c.t3),
                const SizedBox(width: 9),
                Expanded(
                  child: TextField(
                    controller: _text,
                    focusNode: _focus,
                    autofocus: widget.autofocus,
                    onChanged: widget.onChanged,
                    onSubmitted: widget.onSubmitted,
                    textInputAction: TextInputAction.search,
                    autocorrect: false,
                    enableSuggestions: false,
                    cursorColor: c.t1,
                    cursorWidth: 1.5,
                    cursorHeight: scaled(context, 20),
                    // One line height for both scripts, with room for the
                    // tall Arabic letters.
                    strutStyle: StrutStyle(
                      fontFamily: AppType.sans,
                      fontSize: style.fontSize,
                      height: 38 / style.fontSize!,
                      leadingDistribution: TextLeadingDistribution.even,
                      forceStrutHeight: true,
                    ),
                    style: arabic
                        ? style.copyWith(fontFamily: AppType.arabicFamily, fontSize: 19).on(c.t1)
                        : style.on(c.t1),
                    decoration: InputDecoration.collapsed(
                      hintText: widget.hint,
                      hintStyle: style.on(c.t3),
                    ),
                  ),
                ),
                if (clears)
                  Tappable(
                    onTap: widget.onClear,
                    semanticLabel: l10n.common.clearSearch,
                    focusOffset: -4,
                    child: SizedBox.square(
                      dimension: AppSpace.minTarget,
                      child: Center(child: AppIcon(AppIcons.cross, color: c.t2)),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// A switch, 48 x 28 (design spec 7.5).
///
/// With [onChanged] null it only shows [value]: put it at the end of a row
/// that is itself the [Tappable], so the whole row is the target.
class AppSwitch extends StatelessWidget {
  const AppSwitch({super.key, required this.value, this.onChanged, this.semanticLabel});

  final bool value;
  final ValueChanged<bool>? onChanged;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final drawing = TweenAnimationBuilder<double>(
      tween: Tween(end: value ? 1 : 0),
      duration: AppMotion.control.of(context),
      curve: AppMotion.control.curve,
      builder: (context, t, _) =>
          CustomPaint(size: const Size(48, 28), painter: _SwitchPainter(t, c)),
    );
    final onChanged = this.onChanged;
    if (onChanged == null) return drawing;
    return Tappable.builder(
      onTap: () => onChanged(!value),
      radius: 14,
      isButton: false,
      toggled: value,
      semanticLabel: semanticLabel,
      builder: (_, _) => drawing,
    );
  }
}

class _SwitchPainter extends CustomPainter {
  const _SwitchPainter(this.t, this.colors);

  /// 0 off, 1 on.
  final double t;
  final AppColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    const ring = 1.5;
    final track = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(14));
    canvas
      ..drawRRect(track, Paint()..color = colors.accent.withValues(alpha: t))
      ..drawRRect(
        track.deflate(ring / 2),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = ring
          ..color = Color.lerp(colors.outline, colors.accent, t)!,
      )
      ..drawCircle(
        Offset(13.5 + 20 * t, 14),
        8 + 2 * t,
        Paint()..color = Color.lerp(colors.outline, colors.onAccent, t)!,
      );
  }

  @override
  bool shouldRepaint(_SwitchPainter old) => old.t != t || old.colors != colors;
}

/// A slider with fixed steps (design spec 7.5), 44 high. Drag, tap, or use
/// the arrow keys. The knob's centre runs the full width.
///
/// ```dart
/// AppSlider(
///   value: settings.arabicScale, min: 0.8, max: 1.6, step: 0.05,
///   semanticLabel: 'Arabic size',
///   format: (v) => '${(v * 100).round()}%',
///   onChanged: …)
/// ```
class AppSlider extends StatefulWidget {
  const AppSlider({
    super.key,
    required this.value,
    required this.min,
    required this.max,
    required this.step,
    required this.onChanged,
    required this.semanticLabel,
    required this.format,
  });

  final double value;
  final double min;
  final double max;
  final double step;

  /// Called with a value on a step, only when it changes.
  final ValueChanged<double> onChanged;
  final String semanticLabel;

  /// The value as screen readers say it.
  final String Function(double value) format;

  @override
  State<AppSlider> createState() => _AppSliderState();
}

class _AppSliderState extends State<AppSlider> {
  bool _focused = false;

  double _onStep(double value) {
    final steps = ((value - widget.min) / widget.step).round();
    // Two decimals, so 0.8 + 5 x 0.05 is 1.05 and not 1.0500000000000003.
    return ((widget.min + steps * widget.step) * 100).round().clamp(
          (widget.min * 100).round(),
          (widget.max * 100).round(),
        ) /
        100;
  }

  void _set(double value) {
    final next = _onStep(value);
    if (next != widget.value) widget.onChanged(next);
  }

  void _move(int steps) => _set(widget.value + steps * widget.step);

  void _toPosition(double x, double width) =>
      _set(widget.min + (x / width).clamp(0, 1) * (widget.max - widget.min));

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Semantics(
      container: true,
      slider: true,
      label: widget.semanticLabel,
      value: widget.format(widget.value),
      increasedValue: widget.format(_onStep(widget.value + widget.step)),
      decreasedValue: widget.format(_onStep(widget.value - widget.step)),
      onIncrease: () => _move(1),
      onDecrease: () => _move(-1),
      child: FocusableActionDetector(
        mouseCursor: SystemMouseCursors.click,
        onShowFocusHighlight: (on) => setState(() => _focused = on),
        shortcuts: const {
          SingleActivator(LogicalKeyboardKey.arrowRight): _StepIntent(1),
          SingleActivator(LogicalKeyboardKey.arrowUp): _StepIntent(1),
          SingleActivator(LogicalKeyboardKey.arrowLeft): _StepIntent(-1),
          SingleActivator(LogicalKeyboardKey.arrowDown): _StepIntent(-1),
        },
        actions: {
          _StepIntent: CallbackAction<_StepIntent>(
            onInvoke: (i) {
              _move(i.steps);
              return null;
            },
          ),
        },
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTapUp: (d) => _toPosition(d.localPosition.dx, width),
              onHorizontalDragStart: (d) => _toPosition(d.localPosition.dx, width),
              onHorizontalDragUpdate: (d) => _toPosition(d.localPosition.dx, width),
              child: CustomPaint(
                size: Size(width, AppSpace.minTarget),
                painter: _SliderPainter(
                  ((widget.value - widget.min) / (widget.max - widget.min)).clamp(0, 1),
                  c,
                  focused: _focused,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _StepIntent extends Intent {
  const _StepIntent(this.steps);
  final int steps;
}

class _SliderPainter extends CustomPainter {
  const _SliderPainter(this.at, this.colors, {required this.focused});

  final double at;
  final AppColors colors;
  final bool focused;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final x = size.width * at;
    canvas
      ..drawRect(Rect.fromLTRB(0, y - 1, size.width, y + 1), Paint()..color = colors.border)
      ..drawRect(Rect.fromLTRB(0, y - 1, x, y + 1), Paint()..color = colors.accent)
      ..drawCircle(Offset(x, y), 11, Paint()..color = colors.accent);
    if (focused) {
      canvas.drawCircle(
        Offset(x, y),
        14,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = colors.gold,
      );
    }
  }

  @override
  bool shouldRepaint(_SliderPainter old) =>
      old.at != at || old.colors != colors || old.focused != focused;
}

/// A hidden answer: "Tap to reveal", 44 high and as wide as its parent
/// (design spec 7.4).
class Veil extends StatelessWidget {
  const Veil({super.key, required this.onTap, this.metBefore = false, this.semanticLabel});

  final VoidCallback onTap;

  /// Adds the line "Met before" (a root the user already knows from another
  /// word).
  final bool metBefore;

  /// What is behind it, e.g. "Reveal root".
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Tappable.builder(
      onTap: onTap,
      semanticLabel: semanticLabel,
      builder: (context, state) => Container(
        width: double.infinity,
        height: scaled(context, 44),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: state.active ? c.sunkenActive : c.sunken,
          borderRadius: BorderRadius.circular(AppRadius.control),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.library.tapToReveal,
              softWrap: false,
              style: AppType.action.copyWith(height: 18 / 14).on(c.t2),
            ),
            if (metBefore)
              Text(l10n.library.metBefore, softWrap: false, style: AppType.gloss.on(c.t3)),
          ],
        ),
      ),
    );
  }
}
