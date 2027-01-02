import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../../core/core.dart' show QuranText;
import '../../l10n/l10n.dart';
import '../theme/theme.dart';
import '../widgets/widgets.dart';
import 'breakpoints.dart';

/// The bar that confirms an action and offers to undo it (design spec 7.5).
///
/// ```dart
/// final before = store.entryOf(lemma);
/// store.collect(lemma, at: word.loc);
/// UndoBar.tell(context, () => l10n.common.collectedNow, word: script.plainTextOf(word),
///     onUndo: () => store.restore(lemma, before));
/// ```
abstract final class UndoBar {
  /// Shows [message] for six seconds, replacing a bar that is still up. With
  /// [onUndo] null it is a plain confirmation without "Undo". A [word] of the
  /// Quran or the dictionary comes after the message, in its own font.
  ///
  /// The message is a function, so that it is in the right language also when
  /// that changes while the bar is up.
  static void tell(
    BuildContext context,
    String Function() message, {
    QuranText? word,
    VoidCallback? onUndo,
  }) => _hostOf(context)._show(message, word, onUndo);

  /// [tell] for a message that is the same in every language, or one that is
  /// not in `l10n` yet.
  static void show(BuildContext context, String message, {QuranText? word, VoidCallback? onUndo}) =>
      tell(context, () => message, word: word, onUndo: onUndo);

  /// Takes the bar away early.
  static void hide(BuildContext context) => _hostOf(context)._hide();

  static UndoBarHostState _hostOf(BuildContext context) {
    final host = context.getInheritedWidgetOfExactType<_HostScope>()?.host;
    assert(host != null, 'No UndoBarHost above this widget. Wrap it in AppFrame in tests.');
    return host!;
  }
}

/// Something to tell for as long as it is true, in the place of the undo bar.
/// Make a new one for each occasion: every message is announced to screen
/// readers once, however often it has to make way and come back.
class StandingMessage {
  StandingMessage(String text, {required String action, required VoidCallback onAction})
    : this.live(() => text, action: () => action, onAction: onAction);

  /// With a [text] and an [action] that follow the language.
  StandingMessage.live(this._text, {required String Function() action, required this.onAction})
    : _action = action;

  final String Function() _text;
  final String Function() _action;

  String get text => _text();
  String get action => _action();
  final VoidCallback onAction;

  bool _announced = false;
}

/// Shows the undo bar over [child]. One per window; the shell has it.
class UndoBarHost extends StatefulWidget {
  const UndoBarHost({
    super.key,
    this.bottomBar = 0,
    this.left = 0,
    this.right = 0,
    this.standing,
    this.standingWaits = false,
    required this.child,
  });

  /// Height of the bottom navigation, system inset included; 0 while hidden.
  final double bottomBar;

  /// What stands left and right of the content column, system insets
  /// included. From 600 wide an [UndoBarRegion] on screen takes precedence.
  final double left;
  final double right;

  /// Shown while no undo bar is up; it never replaces one.
  final StandingMessage? standing;

  /// Keeps [standing] back for now: it stays longer than an undo bar, and
  /// must not lie on something the user is busy with.
  final bool standingWaits;
  final Widget child;

  @override
  State<UndoBarHost> createState() => UndoBarHostState();
}

/// Adds what a [StandingMessage] covers at the foot of the page to the bottom
/// inset that [child] sees in its [MediaQuery], from 600 wide: the end of a
/// list and what stands at the foot can then come clear of the bar, which
/// stays as long as it is true. The undo bar goes by itself and takes no room.
///
/// An [UndoBarRegion] does this for the column in it; use this one for a page
/// without a region. On a phone the shell does it for every screen.
class StandingRoom extends StatelessWidget {
  const StandingRoom({super.key, required this.child});

  final Widget child;

  /// How much of the foot of the page the bar takes, 12 above it included and
  /// the system inset left out; 0 without a message.
  static double of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_StandingScope>()?.room ?? 0;

  /// [media] with that room as a part of its bottom inset. The bar is not there
  /// while the keyboard is up.
  static MediaQueryData add(BuildContext context, MediaQueryData media) {
    final room = of(context);
    if (room == 0 || media.viewInsets.bottom > 0) return media;
    return media.copyWith(padding: media.padding.copyWith(bottom: media.padding.bottom + room));
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return MediaQuery(
      data: WindowClass.of(context).isCompact ? media : add(context, media),
      child: child,
    );
  }
}

class _StandingScope extends InheritedWidget {
  const _StandingScope({required this.room, required super.child});

  final double room;

  @override
  bool updateShouldNotify(_StandingScope old) => old.room != room;
}

class UndoBarHostState extends State<UndoBarHost> with SingleTickerProviderStateMixin {
  static const double _maxWidth = 420;

  /// Between the bar and what is above or below it.
  static const double _gap = 12;

  /// Below the bar from 600 wide.
  static const double _wideFoot = 24;

  late final AnimationController _fade;
  late final CurvedAnimation _opacity;
  final Set<_UndoBarObstacleState> _obstacles = {};
  final Set<_UndoBarRegionState> _regions = {};
  Timer? _timer;
  _Content? _content;

  /// Of the standing message as laid out, once it has been on screen: with
  /// large text it can take more than two lines.
  double _standingHeight = 0;

  void _onStandingSize(Size size) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && size.height != _standingHeight) setState(() => _standingHeight = size.height);
    });
  }

  /// See [StandingRoom.of]. It stays while an undo bar is up for a moment, so
  /// that nothing moves.
  double _standingRoom(BuildContext context) {
    if (widget.standing == null || widget.standingWaits) return 0;
    final below = WindowClass.of(context).isCompact ? _gap : _wideFoot;
    return below + math.max(_standingHeight, scaled(context, _Bar.height)) + _gap;
  }

  @override
  void initState() {
    super.initState();
    _fade = AnimationController(vsync: this);
    _opacity = CurvedAnimation(parent: _fade, curve: AppMotion.undoBar.curve);
  }

  void _show(String Function() message, QuranText? word, VoidCallback? onUndo) {
    _timer?.cancel();
    _timer = Timer(AppMotion.undoStay, _hide);
    setState(
      () => _enter(_Content(message, word: word, action: () => l10n.common.undo, onAction: onUndo)),
    );
  }

  /// Takes the undo bar away. A standing message is not one.
  void _hide() {
    _timer?.cancel();
    if (mounted && _content != null && _content!.standing == null) _leave();
  }

  void _undo() {
    final undo = _content?.onAction;
    _hide();
    undo?.call();
  }

  void _enter(_Content content) {
    _content = content;
    _fade.duration = AppMotion.undoBar.of(context);
    _fade.forward(from: 0);
    _placeAgain();
  }

  void _leave() {
    _fade.duration = AppMotion.undoBar.of(context);
    _fade.reverse().whenComplete(() {
      if (!mounted || !_fade.isDismissed) return;
      setState(() {
        _content = null;
        _followStanding();
      });
    });
  }

  /// Brings the bar in line with [UndoBarHost.standing], unless an undo bar
  /// is up: the message follows when that has gone.
  void _followStanding() {
    final shown = _content;
    if (shown != null && shown.standing == null) return;
    var next = widget.standing;
    // Above the keyboard it would cover the field.
    if (widget.standingWaits || (next != null && MediaQuery.viewInsetsOf(context).bottom > 0)) {
      next = null;
    }
    if (next == null) {
      if (shown != null && _fade.isForwardOrCompleted) _leave();
    } else if (shown?.standing != next) {
      _enter(_Content.of(next));
    } else if (!_fade.isForwardOrCompleted) {
      _fade.forward();
    }
  }

  /// Obstacles and regions are measured, so look again once this frame is
  /// laid out.
  void _placeAgain() {
    if (_content == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void didUpdateWidget(UndoBarHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    _followStanding();
    _placeAgain();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _followStanding();
    _placeAgain(); // the window may have changed size
  }

  @override
  void dispose() {
    _timer?.cancel();
    _opacity.dispose();
    _fade.dispose();
    super.dispose();
  }

  /// Where the bar goes: left, a width, and its bottom for the height it takes
  /// when laid out, so that a bar of two lines stands right in its first frame.
  ({double left, double width, double Function(double height) bottom}) _place(
    BuildContext context,
  ) {
    final window = WindowClass.of(context);
    final total = MediaQuery.widthOf(context);
    final obstacle = _obstacles
        .where((o) => o.active && o.widget.enabled)
        .fold(0.0, (height, o) => math.max(height, o.height));
    final inset = MediaQuery.viewPaddingOf(context).bottom;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;

    var left = widget.left + window.readerGutter;
    var right = total - widget.right - window.readerGutter;
    double? top;
    final host = this.context.findRenderObject();
    for (final region in _regions) {
      final rect = region.active && host is RenderBox ? _rectIn(region.context, host) : null;
      if (rect == null) continue;
      top = region.widget.atTop ? rect.top : null;
      if (window.isCompact) continue;
      left = rect.left + region.widget.gutter;
      right = rect.right - region.widget.gutter;
    }
    final width = window.isCompact
        ? right - left
        : math.max(0.0, math.min(_maxWidth, right - left));
    if (top != null && host is RenderBox && host.hasSize) {
      final page = host.size.height;
      final below = page - top - _gap;
      return (left: left, width: width, bottom: (height) => below - height);
    }
    if (window.isCompact) {
      final below = [widget.bottomBar, obstacle, inset, keyboard].reduce(math.max);
      return (left: left, width: width, bottom: (_) => below + _gap);
    }
    return (
      left: left,
      width: width,
      bottom: _clearOfObstacles(left, width, math.max(inset + _wideFoot, keyboard + _gap)),
    );
  }

  /// From 600 wide: [bottom], or higher if something pinned stands there, for
  /// a bar of the height given. The action bar of a side pane is beside the
  /// bar and not in its way.
  double Function(double height) _clearOfObstacles(double left, double width, double bottom) {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return (_) => bottom;
    final page = box.size.height;
    // Measured now, from the last layout: the bar's own layout may only do
    // sums with them.
    final rects = <Rect>[
      for (final obstacle in _obstacles)
        if (obstacle.active && obstacle.widget.enabled) ?_settledRect(obstacle, box),
    ]..sort((a, b) => b.bottom.compareTo(a.bottom));
    return (height) {
      var foot = page - bottom;
      for (final rect in rects) {
        final besides = rect.right <= left || rect.left >= left + width;
        if (besides || rect.top >= foot || rect.bottom <= foot - height) continue;
        foot = rect.top - _gap;
      }
      return page - foot;
    };
  }

  /// Where [obstacle] stands, or will once its sheet has slid in from below.
  static Rect? _settledRect(_UndoBarObstacleState obstacle, RenderBox host) {
    final rect = _rectIn(obstacle.context, host);
    if (rect == null || rect.isEmpty) return null;
    return rect.shift(Offset(0, math.min(0, host.size.height - rect.bottom)));
  }

  static Rect? _rectIn(BuildContext context, RenderBox host) {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero, ancestor: host) & box.size;
  }

  @override
  Widget build(BuildContext context) {
    final content = _content;
    final place = content == null ? null : _place(context);
    Widget? bar;
    if (content != null) {
      bar = _Bar(
        content,
        twoLines: place != null && place.width < scaled(context, _Bar.twoLinesBelow),
        onAction: content.standing == null && content.onAction != null ? _undo : content.onAction,
      );
      if (content.standing != null) bar = _SizeReporter(onSize: _onStandingSize, child: bar);
    }
    return _HostScope(
      host: this,
      child: Stack(
        fit: StackFit.expand,
        children: [
          _StandingScope(room: _standingRoom(context), child: widget.child),
          if (bar != null && place != null)
            Positioned.fill(
              child: CustomSingleChildLayout(
                delegate: _BarPlace(left: place.left, width: place.width, bottom: place.bottom),
                child: FadeTransition(opacity: _opacity, child: bar),
              ),
            ),
        ],
      ),
    );
  }
}

/// Lays the bar out [width] wide, then puts it [left] from the left and its
/// bottom where [bottom] says for the height it took.
class _BarPlace extends SingleChildLayoutDelegate {
  _BarPlace({required this.left, required this.width, required this.bottom});

  final double left;
  final double width;
  final double Function(double height) bottom;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints(minWidth: width, maxWidth: width, maxHeight: constraints.maxHeight);

  @override
  Offset getPositionForChild(Size size, Size childSize) =>
      Offset(left, size.height - bottom(childSize.height) - childSize.height);

  // [bottom] is made anew in every build.
  @override
  bool shouldRelayout(_BarPlace old) => true;
}

/// What the bar shows: an undo bar, or a [standing] message.
class _Content {
  _Content(this.message, {this.word, required this.action, required this.onAction})
    : standing = null,
      announce = true;

  _Content.of(StandingMessage this.standing)
    : message = standing._text,
      word = null,
      action = standing._action,
      onAction = standing.onAction,
      announce = !standing._announced {
    standing!._announced = true;
  }

  final String Function() message;
  final QuranText? word;
  final String Function() action;

  /// Null for a confirmation without a button.
  final VoidCallback? onAction;
  final StandingMessage? standing;

  /// Whether screen readers say it by themselves.
  final bool announce;
}

class _Bar extends StatelessWidget {
  const _Bar(this.content, {required this.twoLines, required this.onAction});

  /// At the normal text size, the least: a message that does not fit in one
  /// line takes two.
  static const double height = 48;

  /// Narrower than this at the normal text size, a message may take two
  /// lines: on a narrow phone, or with large text. Wider, it keeps to one.
  static const double twoLinesBelow = 340;

  /// Above and below a message of two lines. One line stays in the middle of
  /// [height], where it always was.
  static const double _pad = 10;

  /// Of Arabic in the message. At this size the highest and the lowest signs
  /// of the words of the Quran (1.35 above the baseline, 0.95 below it) stay
  /// 4 inside the bar, with all of the text raised by 1.
  static const double _arabicSize = 17;

  final _Content content;
  final bool twoLines;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final style = AppType.barAction.on(c.onAccent);
    final message = content.message();
    final standing = content.standing != null;
    return Semantics(
      container: true,
      liveRegion: content.announce,
      explicitChildNodes: true,
      child: Container(
        // A standing message is read whole: on a phone it takes two lines. So
        // may an undo bar where the room is narrow.
        constraints: BoxConstraints(minHeight: scaled(context, height)),
        padding: standing
            ? const EdgeInsets.symmetric(horizontal: 16, vertical: 4)
            : EdgeInsets.fromLTRB(
                16,
                _pad,
                16,
                _pad + (content.word != null || hasArabic(message) ? 2 : 0),
              ),
        decoration: BoxDecoration(
          color: c.accent,
          borderRadius: BorderRadius.circular(AppRadius.control),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text.rich(
                mixedSpan(context, message, style, arabicSize: _arabicSize, word: content.word),
                maxLines: standing ? null : (twoLines ? 2 : 1),
                overflow: standing ? null : TextOverflow.ellipsis,
              ),
            ),
            if (onAction != null) ...[
              const SizedBox(width: 16),
              Tappable.builder(
                onTap: onAction,
                radius: 4,
                focusColor: c.onAccent,
                builder: (context, _) => Underlined(
                  color: c.onAccent,
                  child: Text(content.action(), style: style.weight(600)),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _HostScope extends InheritedWidget {
  const _HostScope({required this.host, required super.child});

  final UndoBarHostState host;

  @override
  bool updateShouldNotify(_HostScope old) => old.host != host;
}

/// Wrap anything pinned to the bottom of the window that the undo bar must
/// stand clear of: the word panel's action bar, the flashcard's buttons. The
/// bar then sits 12 above it; from 600 wide only if it would cover it.
class UndoBarObstacle extends StatefulWidget {
  const UndoBarObstacle({super.key, this.enabled = true, required this.child});

  /// Off while [child] keeps its room but is not shown.
  final bool enabled;
  final Widget child;

  @override
  State<UndoBarObstacle> createState() => _UndoBarObstacleState();
}

class _UndoBarObstacleState extends State<UndoBarObstacle> with _Registered<UndoBarObstacle> {
  double height = 0;

  void _resized(Size size) {
    if (size.height == height) return;
    height = size.height;
    _host?._placeAgain();
  }

  @override
  void didUpdateWidget(UndoBarObstacle old) {
    super.didUpdateWidget(old);
    if (old.enabled != widget.enabled) _host?._placeAgain();
  }

  @override
  void register(UndoBarHostState host) => host._obstacles.add(this);

  @override
  void unregister(UndoBarHostState host) => host._obstacles.remove(this);

  @override
  Widget build(BuildContext context) => _SizeReporter(onSize: _resized, child: widget.child);
}

/// Wrap a screen's main column to tell the undo bar where its text begins,
/// from 600 wide: the bar lines up [gutter] inside the left edge and stays
/// inside the column. Without one the bar stands [WindowClass.readerGutter]
/// inside the content area.
///
/// It also makes room for a standing message, see [StandingRoom]: look at the
/// bottom inset with a context from inside [child].
class UndoBarRegion extends StatefulWidget {
  const UndoBarRegion({super.key, required this.gutter, this.atTop = false, required this.child});

  final double gutter;

  /// Puts the bar 12 below the top of [child], at every width, for as long as
  /// this is set. For a screen whose lower part must not be covered, such as
  /// the answers of a flashcard. Obstacles do not count then.
  final bool atTop;
  final Widget child;

  @override
  State<UndoBarRegion> createState() => _UndoBarRegionState();
}

class _UndoBarRegionState extends State<UndoBarRegion> with _Registered<UndoBarRegion> {
  @override
  void didUpdateWidget(UndoBarRegion old) {
    super.didUpdateWidget(old);
    if (old.gutter != widget.gutter || old.atTop != widget.atTop) _host?._placeAgain();
  }

  @override
  void register(UndoBarHostState host) => host._regions.add(this);

  @override
  void unregister(UndoBarHostState host) => host._regions.remove(this);

  @override
  Widget build(BuildContext context) => _SizeReporter(
    onSize: (_) => _host?._placeAgain(),
    child: StandingRoom(child: widget.child),
  );
}

/// Adds a state to the nearest host while it is on screen.
mixin _Registered<T extends StatefulWidget> on State<T> {
  UndoBarHostState? _host;

  /// False in a tab or page that is covered by another.
  bool active = true;

  void register(UndoBarHostState host);
  void unregister(UndoBarHostState host);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    active = TickerMode.valuesOf(context).enabled;
    final host = context.dependOnInheritedWidgetOfExactType<_HostScope>()?.host;
    if (host != _host) {
      if (_host != null) unregister(_host!);
      _host = host;
      if (host != null) register(host);
    }
    host?._placeAgain();
  }

  @override
  void dispose() {
    final host = _host;
    if (host != null) {
      unregister(host);
      if (host.mounted) host._placeAgain();
    }
    super.dispose();
  }
}

class _SizeReporter extends SingleChildRenderObjectWidget {
  const _SizeReporter({required this.onSize, required super.child});

  final ValueChanged<Size> onSize;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderSizeReporter(onSize);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderSizeReporter).onSize = onSize;
}

class _RenderSizeReporter extends RenderProxyBox {
  _RenderSizeReporter(this.onSize);

  ValueChanged<Size> onSize;
  Size? _last;

  @override
  void performLayout() {
    super.performLayout();
    if (size == _last) return;
    _last = size;
    onSize(size);
  }
}
