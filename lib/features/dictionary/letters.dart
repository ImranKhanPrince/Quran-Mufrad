import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import '../../l10n/l10n.dart';
import '../../ui/theme/theme.dart';
import '../../ui/widgets/widgets.dart';

/// The letters of the dictionary above its list, right to left (design spec
/// 16.2): in two rows where half of them fit side by side, otherwise in one
/// row that scrolls sideways and keeps the current letter in view.
class LetterStrip extends StatefulWidget {
  const LetterStrip({
    super.key,
    required this.letters,
    required this.current,
    required this.onTap,
    required this.sidePadding,
  });

  static const double letterWidth = 40;

  /// A lower window has no room for the second row.
  static const double twoRowsFrom = 560;

  final List<String> letters;

  /// Index of the letter at the top of the list.
  final ValueListenable<int> current;
  final ValueChanged<int> onTap;

  /// Before the first and after the last letter.
  final double sidePadding;

  @override
  State<LetterStrip> createState() => _LetterStripState();
}

class _LetterStripState extends State<LetterStrip> {
  final ScrollController _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    widget.current.addListener(_follow);
    WidgetsBinding.instance.addPostFrameCallback((_) => _follow());
  }

  @override
  void didUpdateWidget(LetterStrip old) {
    super.didUpdateWidget(old);
    if (old.current == widget.current) return;
    old.current.removeListener(_follow);
    widget.current.addListener(_follow);
  }

  @override
  void dispose() {
    widget.current.removeListener(_follow);
    _scroll.dispose();
    super.dispose();
  }

  /// Moves just far enough to show the current letter and its neighbours.
  void _follow() {
    if (!mounted || !_scroll.hasClients || !_scroll.position.hasContentDimensions) return;
    const width = LetterStrip.letterWidth;
    final position = _scroll.position;
    final start = widget.sidePadding + widget.current.value * width;
    final least = start + width * 2 - position.viewportDimension;
    final most = start - width;
    final target = math
        .min(math.max(position.pixels, least), most)
        .clamp(0.0, position.maxScrollExtent);
    if (target != position.pixels) _scroll.jumpTo(target);
  }

  /// The wheel of a mouse turns the row sideways: a list does not do that by
  /// itself, and a mouse has no other way to move it than dragging.
  void _onPointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent || event.scrollDelta.dy == 0) return;
    GestureBinding.instance.pointerSignalResolver.register(event, (_) {
      if (!_scroll.hasClients) return;
      final position = _scroll.position;
      _scroll.jumpTo(
        (position.pixels + event.scrollDelta.dy).clamp(0.0, position.maxScrollExtent),
      );
    });
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final perRow = (widget.letters.length / 2).ceil();
      final room = constraints.maxWidth - widget.sidePadding * 2;
      return room >= perRow * LetterStrip.letterWidth &&
              MediaQuery.heightOf(context) >= LetterStrip.twoRowsFrom
          ? _twoRows(perRow)
          : _oneRow(context);
    },
  );

  List<Widget> _letters(int current, int from, int to) => [
    for (var i = from; i < to; i++)
      _Letter(
        widget.letters[i],
        width: LetterStrip.letterWidth,
        on: i == current,
        onTap: () => widget.onTap(i),
      ),
  ];

  Widget _twoRows(int perRow) => Padding(
    padding: EdgeInsets.symmetric(horizontal: widget.sidePadding),
    child: ValueListenableBuilder(
      valueListenable: widget.current,
      builder: (context, current, _) => Column(
        children: [
          for (var start = 0; start < widget.letters.length; start += perRow)
            Row(
              textDirection: TextDirection.rtl,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: _letters(current, start, math.min(start + perRow, widget.letters.length)),
            ),
        ],
      ),
    ),
  );

  Widget _oneRow(BuildContext context) => SizedBox(
    height: AppSpace.minTarget,
    child: Listener(
      onPointerSignal: _onPointerSignal,
      child: ScrollConfiguration(
        behavior: ScrollConfiguration.of(context).copyWith(
          scrollbars: false,
          dragDevices: {...ScrollConfiguration.of(context).dragDevices, PointerDeviceKind.mouse},
        ),
        child: SingleChildScrollView(
          controller: _scroll,
          scrollDirection: Axis.horizontal,
          reverse: true,
          padding: EdgeInsets.symmetric(horizontal: widget.sidePadding),
          child: ValueListenableBuilder(
            valueListenable: widget.current,
            builder: (context, current, _) => Row(
              textDirection: TextDirection.rtl,
              children: _letters(current, 0, widget.letters.length),
            ),
          ),
        ),
      ),
    ),
  );
}

/// The letters as a grid of seven columns, right to left, for the desktop
/// pane (design spec 16.2).
class LetterGrid extends StatelessWidget {
  const LetterGrid({super.key, required this.letters, required this.current, required this.onTap});

  static const int columns = 7;
  static const double letterWidth = 34;

  final List<String> letters;
  final ValueListenable<int> current;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: current,
    builder: (context, current, _) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var start = 0; start < letters.length; start += columns)
          SizedBox(
            width: letterWidth * columns,
            child: Row(
              textDirection: TextDirection.rtl,
              children: [
                for (var i = start; i < math.min(start + columns, letters.length); i++)
                  _Letter(letters[i], width: letterWidth, on: i == current, onTap: () => onTap(i)),
              ],
            ),
          ),
      ],
    ),
  );
}

/// One letter, 44 high. The current one has a line under it, like a reader
/// toggle that is on.
class _Letter extends StatelessWidget {
  const _Letter(this.letter, {required this.width, required this.on, required this.onTap});

  static const double _size = 21;

  final String letter;
  final double width;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Tappable(
      onTap: onTap,
      selected: on,
      showSelectedFill: false,
      inGroup: true,
      focusOffset: -2,
      minSize: Size(width, AppSpace.minTarget),
      semanticLabel: l10n.dictionary.letterSpoken(letter),
      child: SizedBox(
        width: width,
        height: AppSpace.minTarget,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.topCenter,
          children: [
            Baseline(
              baseline: 25,
              baselineType: TextBaseline.alphabetic,
              child: ArabicText(letter, size: _size, color: on ? c.t1 : c.t2),
            ),
            if (on) Positioned(bottom: 2, width: 20, height: 2, child: ColoredBox(color: c.gold)),
          ],
        ),
      ),
    );
  }
}
