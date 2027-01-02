import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../core/core.dart';
import '../../l10n/l10n.dart';
import '../shell/app_scope.dart';
import '../theme/theme.dart';
import '../widgets/mark_painter.dart';
import 'ayah_layout.dart';
import 'ayah_metrics.dart';
import 'text_widths.dart';

/// One line of Quran text, painted: words, marks, glosses, highlight.
///
/// The widget is exactly `line.width` by `line.height`; put the gutters
/// around it as padding. It paints a few pixels past its edges (the padding
/// of the outer words, a pause sign's highlight), so do not clip it.
///
/// * **Marks** follow the store by themselves: the line listens to
///   `store.watch` for its own lemmas only, animates the mark that changed
///   and repaints nothing else. Do not rebuild it for that.
/// * **[selected]** and the other arguments are plain values. Rebuild the
///   visible lines when they change (a `ListenableBuilder` on the word
///   controller around each row is enough): a line that does not hold the old
///   or the new word does not repaint.
/// * It has its own `RepaintBoundary`, so a list of lines can be made with
///   `addRepaintBoundaries: false`.
///
/// On a flashcard ([AyahMode.flashcard]) [selected] is the word being
/// revised, and there are no marks and no glosses.
class AyahLineView extends StatefulWidget {
  const AyahLineView(
    this.line, {
    super.key,
    this.selected,
    this.focused,
    this.hidesGloss,
    this.onTap,
    this.onLongPress,
  });

  final AyahLine line;

  /// The selected word. Any place in the Quran may be passed: a line without
  /// that word shows nothing. The highlight fades in when this changes and
  /// is there at once when the line is first built.
  final WordLoc? selected;

  /// The word with the keyboard focus, drawn with the focus outline. The
  /// line takes no focus itself: the reader is one tab stop and says where
  /// the focus is.
  final WordLoc? focused;

  /// Whether to show "· · ·" for a word's gloss because its meaning is still
  /// to be guessed (`WordController.hidesGlossOf`). Asked on every build,
  /// also when glosses are off, since screen readers hear the gloss.
  final bool Function(Word word)? hidesGloss;

  /// A tap on a word, or beside or above it: the nearest word gets it. Taps
  /// on the ayah mark and in the empty part of a short line are left to the
  /// widgets around the line.
  final ValueChanged<Word>? onTap;

  /// A press of 450 ms, after a light vibration. It is also the screen
  /// reader's "Collect" action on words that can still be collected.
  final ValueChanged<Word>? onLongPress;

  /// How long a press takes to count as a hold.
  static const Duration holdTime = Duration(milliseconds: 450);

  @override
  State<AyahLineView> createState() => _AyahLineViewState();
}

class _AyahLineViewState extends State<AyahLineView> with TickerProviderStateMixin {
  UserStore? _store;
  late QuranRepo _repo;

  /// The marks of this line, by lemma id. Empty on a flashcard.
  final Map<int, _LiveMark> _marks = {};

  _LineText? _text;

  /// Fades the highlight in. Made when the selection first changes.
  AnimationController? _fade;

  /// By cell: the gloss is still to be guessed.
  List<bool> _hidden = const [];

  /// The same before the last change, and the fade from there. Made when a
  /// gloss of this line is first hidden or revealed.
  List<bool>? _hiddenBefore;
  AnimationController? _reveal;
  int? _hovered;
  int? _pressed;

  AyahLine get _line => widget.line;
  bool get _interactive => widget.onTap != null || widget.onLongPress != null;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = AppScope.of(context);
    if (scope.store == _store) return;
    _store = scope.store;
    _repo = scope.repo;
    _follow();
    _followHidden(fades: false);
  }

  void _followHidden({required bool fades}) {
    final hidden = [for (final cell in _line.cells) widget.hidesGloss?.call(cell.word) ?? false];
    if (!_line.metrics.showGloss || !fades) {
      _hiddenBefore = null;
    } else if (!listEquals(hidden, _hidden)) {
      _hiddenBefore = _hidden;
      (_reveal ??= AnimationController(vsync: this))
        ..duration = AppMotion.reveal.of(context)
        ..forward(from: 0);
    }
    _hidden = hidden;
  }

  @override
  void didUpdateWidget(AyahLineView old) {
    super.didUpdateWidget(old);
    if (old.line != _line) {
      _text?.dispose();
      _text = null;
      _hovered = _pressed = null;
      _follow();
    }
    if (!_interactive) _hovered = _pressed = null;
    _followHidden(fades: old.line == _line);
    if (old.selected != widget.selected && _line.contains(widget.selected)) {
      (_fade ??= AnimationController(vsync: this))
        ..duration = AppMotion.select.of(context)
        ..forward(from: 0);
    }
  }

  /// Listens to the lemmas of this line and to no others.
  void _follow() {
    _unfollow();
    if (_line.metrics.isFlashcard) return;
    for (final cell in _line.cells) {
      final lemma = _repo.lemmaOf(cell.word);
      if (lemma == null || _marks.containsKey(lemma.id)) continue;
      _marks[lemma.id] = _LiveMark(_store!.watch(lemma), _onMark);
    }
  }

  void _unfollow() {
    for (final mark in _marks.values) {
      mark.dispose();
    }
    _marks.clear();
  }

  void _onMark(_LiveMark mark) => setState(() => mark.move(this, context));

  @override
  void dispose() {
    _unfollow();
    _text?.dispose();
    _fade?.dispose();
    _reveal?.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------------ pointer

  int? _indexAt(Offset position) {
    final cell = _line.cellAt(position);
    return cell == null ? null : _line.cells.indexOf(cell);
  }

  void _hover(int? index) {
    if (index != _hovered) setState(() => _hovered = index);
  }

  void _press(int? index) {
    if (index != _pressed) setState(() => _pressed = index);
  }

  void _tap(Offset position) {
    final cell = _line.cellAt(position);
    if (cell != null) widget.onTap?.call(cell.word);
  }

  void _hold(Offset position) {
    final cell = _line.cellAt(position);
    if (cell == null) return;
    HapticFeedback.lightImpact();
    widget.onLongPress?.call(cell.word);
  }

  bool _onWord(Offset position) => _line.cellAt(position) != null;

  Widget _withPointer(Widget child) => MouseRegion(
    cursor: _hovered == null ? MouseCursor.defer : SystemMouseCursors.click,
    onEnter: (event) => _hover(_indexAt(event.localPosition)),
    onHover: (event) => _hover(_indexAt(event.localPosition)),
    onExit: (_) => _hover(null),
    child: RawGestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      gestures: {
        if (widget.onTap != null)
          _WordTap: GestureRecognizerFactoryWithHandlers<_WordTap>(
            () => _WordTap(debugOwner: this),
            (tap) => tap
              ..accepts = _onWord
              ..onTapDown = ((details) => _press(_indexAt(details.localPosition)))
              ..onTapCancel = (() => _press(null))
              ..onTapUp = (details) {
                _press(null);
                _tap(details.localPosition);
              },
          ),
        if (widget.onLongPress != null)
          _WordHold: GestureRecognizerFactoryWithHandlers<_WordHold>(
            () => _WordHold(debugOwner: this),
            (hold) => hold
              ..accepts = _onWord
              ..onLongPressStart = (details) => _hold(details.localPosition),
          ),
      },
      child: child,
    ),
  );

  // ------------------------------------------------------------------ building

  List<_WordNode> _semantics(List<bool> hidden) => [
    for (final (i, cell) in _line.cells.indexed)
      _WordNode(
        rect: Rect.fromLTRB(cell.left, 0, cell.right, _line.height),
        label: _label(cell, hidden[i]),
        selected: cell.word.loc == widget.selected,
        focused: cell.word.loc == widget.focused,
        onTap: widget.onTap == null ? null : () => widget.onTap!(cell.word),
        onCollect: widget.onLongPress == null || !_canCollect(cell)
            ? null
            : () => widget.onLongPress!(cell.word),
      ),
  ];

  /// "yu'minūna, believe. Learning. Root known, family known, meaning not
  /// yet." On a flashcard only the word, which is the question.
  String _label(WordCell cell, bool glossHidden) {
    final word = cell.word;
    if (_line.metrics.isFlashcard) return word.translit;
    final mark = _marks[word.lemmaId]?.to;
    return l10n.reader.word(
      word.translit,
      gloss: glossHidden || cell.gloss.isEmpty ? null : cell.gloss,
      mark: mark == null ? null : describeMark(mark),
    );
  }

  bool _canCollect(WordCell cell) => _marks[cell.word.lemmaId]?.to.collected == false;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final selected = _line.contains(widget.selected) ? widget.selected : null;
    var text = _text;
    if (text == null || !text.fits(colors, selected)) {
      text?.dispose();
      text = _text = _LineText(_line, colors, selected);
    }
    Widget child = _LineSemantics(
      words: () => _semantics(_hidden),
      child: CustomPaint(
        size: Size(_line.width, _line.height),
        painter: _LinePainter(
          line: _line,
          text: text,
          colors: colors,
          marks: [for (final cell in _line.cells) _marks[cell.word.lemmaId]?.snapshot],
          hidden: _hidden,
          hiddenBefore: _hiddenBefore,
          reveal: _reveal,
          selected: selected,
          focused: _line.contains(widget.focused) ? widget.focused : null,
          active: _pressed ?? _hovered,
          fade: _fade,
          devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
        ),
      ),
    );
    if (_interactive) child = _withPointer(child);
    return RepaintBoundary(child: child);
  }
}

/// A tap that begins only where there is a word, so that other places stay
/// free for whatever is around the line.
class _WordTap extends TapGestureRecognizer {
  _WordTap({super.debugOwner});

  bool Function(Offset position)? accepts;

  @override
  bool isPointerAllowed(PointerDownEvent event) =>
      accepts!(event.localPosition) && super.isPointerAllowed(event);
}

class _WordHold extends LongPressGestureRecognizer {
  _WordHold({super.debugOwner}) : super(duration: AyahLineView.holdTime);

  bool Function(Offset position)? accepts;

  @override
  bool isPointerAllowed(PointerDownEvent event) =>
      accepts!(event.localPosition) && super.isPointerAllowed(event);
}

/// The mark of one lemma, and its way from the last state to this one.
class _LiveMark {
  _LiveMark(this._source, this._onChange) : from = _source.value, to = _source.value {
    _source.addListener(_changed);
  }

  final ValueListenable<WordMark> _source;
  final void Function(_LiveMark mark) _onChange;
  WordMark from;
  WordMark to;
  Curve _curve = Curves.linear;
  AnimationController? _progress;

  void _changed() => _onChange(this);

  void move(TickerProvider vsync, BuildContext context) {
    from = to;
    to = _source.value;
    final motion = markMotion(from, to);
    _curve = motion.curve;
    (_progress ??= AnimationController(vsync: vsync))
      ..duration = motion.of(context)
      ..forward(from: 0);
  }

  _MarkMove get snapshot => _MarkMove(from, to, _curve, _progress);

  void dispose() {
    _source.removeListener(_changed);
    _progress?.dispose();
  }
}

/// What the painter needs of a [_LiveMark]. Equal while nothing new happened.
@immutable
class _MarkMove {
  const _MarkMove(this.from, this.to, this.curve, this.progress);

  final WordMark from;
  final WordMark to;
  final Curve curve;
  final Animation<double>? progress;

  bool get moving => progress != null && progress!.value < 1;
  double get t => moving ? curve.transform(progress!.value) : 1;

  @override
  bool operator ==(Object other) =>
      other is _MarkMove && other.from == from && other.to == to && other.progress == progress;

  @override
  int get hashCode => Object.hash(from, to, progress);
}

/// The painted text of a line, laid out once.
class _LineText {
  _LineText(this.line, this.colors, WordLoc? selected)
    : _target = line.metrics.isFlashcard ? selected : null {
    final metrics = line.metrics;
    TextPainter arabic(QuranText text, Color color) => TextPainter(
      text: TextSpan(
        text: text.text,
        style: metrics.arabicStyle(text.font).copyWith(color: color),
      ),
      textDirection: TextDirection.rtl,
      textScaler: TextScaler.noScaling,
    )..layout();
    for (final cell in line.cells) {
      final quiet = metrics.isFlashcard && cell.word.loc != _target;
      words.add(arabic(cell.text, quiet ? colors.t2 : colors.t1));
      if (metrics.showGloss) {
        glosses.add(layoutGloss(cell.gloss, metrics, colors.t2));
      }
    }
    if (line.ayahMark case final mark?) ayahMark = arabic(mark.text, colors.t3);
    if (metrics.showGloss) hiddenGloss = layoutGloss('· · ·', metrics, colors.t2);
  }

  final AyahLine line;
  final AppColors colors;

  /// The word in `t1` on a flashcard.
  final WordLoc? _target;
  final List<TextPainter> words = [];
  final List<TextPainter> glosses = [];
  TextPainter? ayahMark;
  TextPainter? hiddenGloss;

  bool fits(AppColors colors, WordLoc? selected) =>
      this.colors == colors && (!line.metrics.isFlashcard || _target == selected);

  void dispose() {
    for (final painter in [...words, ...glosses, ?ayahMark, ?hiddenGloss]) {
      painter.dispose();
    }
  }
}

class _LinePainter extends CustomPainter {
  _LinePainter({
    required this.line,
    required this.text,
    required this.colors,
    required this.marks,
    required this.hidden,
    required this.hiddenBefore,
    required this.reveal,
    required this.selected,
    required this.focused,
    required this.active,
    required this.fade,
    required this.devicePixelRatio,
  }) : super(repaint: Listenable.merge([fade, reveal, for (final mark in marks) mark?.progress]));

  final AyahLine line;
  final _LineText text;
  final AppColors colors;

  /// By cell; null for a word without a dictionary form.
  final List<_MarkMove?> marks;

  /// By cell: the gloss is still to be guessed.
  final List<bool> hidden;

  /// What [reveal] fades from; null when nothing has changed.
  final List<bool>? hiddenBefore;
  final Animation<double>? reveal;
  final WordLoc? selected;
  final WordLoc? focused;

  /// Index of the pressed or hovered cell.
  final int? active;
  final Animation<double>? fade;
  final double devicePixelRatio;

  double _snap(double value) => (value * devicePixelRatio).roundToDouble() / devicePixelRatio;

  RRect _area(WordCell cell) {
    final rect = line.highlightOf(cell);
    return RRect.fromLTRBR(
      _snap(rect.left),
      _snap(rect.top),
      _snap(rect.right),
      _snap(rect.bottom),
      const Radius.circular(AppRadius.row),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final active = this.active;
    if (active != null) {
      canvas.drawRRect(_area(line.cells[active]), Paint()..color = colors.sunken);
    }
    final chosen = line.cellOf(selected);
    if (chosen != null) {
      final t = fade == null ? 1.0 : AppMotion.select.curve.transform(fade!.value);
      canvas.drawRRect(_area(chosen), Paint()..color = colors.sunken2.withValues(alpha: t));
    }

    final metrics = line.metrics;
    for (final (i, cell) in line.cells.indexed) {
      _paintArabic(canvas, text.words[i], cell.centre);
      final mark = marks[i];
      if (mark != null) {
        paintWordMark(
          canvas,
          Offset(
            cell.centre - MarkSize.sm.width / 2,
            line.baseline + metrics.markTop(deep: cell.deep),
          ),
          mark.to,
          colors,
          from: mark.moving ? mark.from : null,
          t: mark.t,
          devicePixelRatio: devicePixelRatio,
        );
      }
      if (metrics.showGloss) _paintGloss(canvas, i);
    }
    final end = line.ayahMark;
    if (end != null) _paintArabic(canvas, text.ayahMark!, end.left + end.width / 2);

    final outlined = line.cellOf(focused);
    if (outlined != null) {
      // 2 wide, 2 away from the word's own area.
      canvas.drawRRect(
        _area(outlined).inflate(3),
        Paint()
          ..color = colors.t1
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }

  /// The gloss of a cell, or the dots that stand for it. When it has just been
  /// revealed or hidden, one fades out while the other fades in.
  void _paintGloss(Canvas canvas, int index) {
    final cell = line.cells[index];
    final top = _snap(line.baseline + line.metrics.glossTop(deep: cell.deep));
    void paint({required bool dots, double opacity = 1}) {
      final gloss = dots ? text.hiddenGloss! : text.glosses[index];
      final at = Offset(cell.centre - gloss.width / 2, top);
      if (opacity == 1) return gloss.paint(canvas, at);
      canvas.saveLayer(
        (at & gloss.size).inflate(2),
        Paint()..color = Color.fromRGBO(0, 0, 0, opacity),
      );
      gloss.paint(canvas, at);
      canvas.restore();
    }

    final dots = hidden[index];
    final before = hiddenBefore;
    final fading = before != null && before[index] != dots && reveal!.value < 1;
    if (!fading) return paint(dots: dots);
    final t = AppMotion.reveal.curve.transform(reveal!.value);
    paint(dots: !dots, opacity: 1 - t);
    paint(dots: dots, opacity: t);
  }

  void _paintArabic(Canvas canvas, TextPainter painter, double centre) {
    final baseline = painter.computeDistanceToActualBaseline(TextBaseline.alphabetic);
    painter.paint(canvas, Offset(centre - painter.width / 2, _snap(line.baseline) - baseline));
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      old.text != text ||
      old.selected != selected ||
      old.focused != focused ||
      old.active != active ||
      old.fade != fade ||
      old.reveal != reveal ||
      old.devicePixelRatio != devicePixelRatio ||
      !listEquals(old.marks, marks) ||
      (line.metrics.showGloss && !listEquals(old.hidden, hidden));
}

/// What a screen reader finds at one word.
class _WordNode {
  const _WordNode({
    required this.rect,
    required this.label,
    required this.selected,
    required this.focused,
    required this.onTap,
    required this.onCollect,
  });

  static CustomSemanticsAction get _collect => CustomSemanticsAction(label: l10n.reader.collect);

  final Rect rect;
  final String label;
  final bool selected;
  final bool focused;
  final VoidCallback? onTap;
  final VoidCallback? onCollect;

  SemanticsConfiguration configuration(int order) {
    final config = SemanticsConfiguration()
      ..isSemanticBoundary = true
      ..label = label
      ..textDirection = TextDirection.ltr
      // Reading order: the first word is the rightmost.
      ..sortKey = OrdinalSortKey(order.toDouble());
    if (selected) config.isSelected = true;
    if (focused) config.isFocused = true;
    if (onTap != null) {
      config
        ..isButton = true
        ..onTap = onTap;
    }
    if (onCollect != null) config.customSemanticsActions = {_collect: onCollect!};
    return config;
  }
}

/// Gives a line one semantics node per word. (A [CustomPainter] can do that
/// too, but not with custom actions.)
class _LineSemantics extends SingleChildRenderObjectWidget {
  const _LineSemantics({required this.words, super.child});

  /// Asked only when a screen reader is on.
  final List<_WordNode> Function() words;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderLineSemantics(words);

  @override
  void updateRenderObject(BuildContext context, _RenderLineSemantics renderObject) =>
      renderObject.words = words;
}

class _RenderLineSemantics extends RenderProxyBox {
  _RenderLineSemantics(this._words);

  List<_WordNode> Function() _words;
  set words(List<_WordNode> Function() value) {
    _words = value;
    markNeedsSemanticsUpdate();
  }

  List<SemanticsNode> _nodes = [];

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    config
      ..isSemanticBoundary = true
      ..explicitChildNodes = true;
  }

  @override
  void assembleSemanticsNode(
    SemanticsNode node,
    SemanticsConfiguration config,
    Iterable<SemanticsNode> children,
  ) {
    final words = _words();
    _nodes = [
      for (final (i, word) in words.indexed)
        (i < _nodes.length ? _nodes[i] : SemanticsNode())
          ..rect = word.rect
          ..updateWith(config: word.configuration(i)),
    ];
    node.updateWith(config: config, childrenInInversePaintOrder: _nodes);
  }

  @override
  void clearSemantics() {
    super.clearSemantics();
    _nodes = [];
  }
}
