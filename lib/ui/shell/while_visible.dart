import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// A [ListenableBuilder] for the screens of the tabs: it follows [listenable]
/// only while its page is on screen.
///
/// Every visited tab stays alive, and so does a page with another one on top
/// of it. With a plain [ListenableBuilder] on `store.changes` such a hidden
/// page is built again for every word collected in the reader. This one only
/// remembers that something changed, and builds once when the page comes
/// back; if nothing changed, not even that.
///
/// ```dart
/// VisibleBuilder(
///   listenable: store.changes,
///   builder: (context, _) => _build(context),
/// )
/// ```
class VisibleBuilder extends StatefulWidget {
  const VisibleBuilder({super.key, required this.listenable, required this.builder, this.child});

  final Listenable listenable;
  final TransitionBuilder builder;

  /// Handed to [builder]; not built again when [listenable] changes.
  final Widget? child;

  @override
  State<VisibleBuilder> createState() => _VisibleBuilderState();
}

class _VisibleBuilderState extends State<VisibleBuilder> with WhileVisible {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _listen();
  }

  @override
  void didUpdateWidget(VisibleBuilder old) {
    super.didUpdateWidget(old);
    _listen();
  }

  void _listen() => followWhileVisible(widget.listenable, _changed);

  void _changed() => setState(() {});

  @override
  Widget build(BuildContext context) => widget.builder(context, widget.child);
}

/// The same for a state that wants a call instead of a new build.
///
/// ```dart
/// class _MyState extends State<MyScreen> with WhileVisible {
///   @override
///   void didChangeDependencies() {
///     super.didChangeDependencies();
///     followWhileVisible(AppScope.of(context).store.changes, _onStore);
///   }
/// ```
///
/// There is nothing to remove in `dispose`.
mixin WhileVisible<T extends StatefulWidget> on State<T> {
  Listenable? _source;
  VoidCallback? _onChange;
  ValueListenable<TickerModeData>? _mode;
  bool _missed = false;

  /// Whether this page is on screen: its tab is showing and no other page
  /// covers it. (Hidden pages have their tickers off.)
  bool get isOnScreen => _mode?.value.enabled ?? true;

  /// Calls [onChange] whenever [source] changes while the page is on screen.
  /// If it changed while the page was hidden, [onChange] is called once, as
  /// the page comes back and before it is drawn; that call comes while
  /// widgets are being built, so it may use `setState` but not change the
  /// store.
  ///
  /// One source per state (use [Listenable.merge] for more). Calling it again
  /// replaces the source; with the same one it costs nothing.
  void followWhileVisible(Listenable source, VoidCallback onChange) {
    _onChange = onChange;
    if (source == _source) return;
    _source?.removeListener(_sourceChanged);
    _source = source..addListener(_sourceChanged);
    _followMode();
  }

  void _followMode() {
    final mode = TickerMode.getValuesNotifier(context);
    if (mode == _mode) return;
    _mode?.removeListener(_modeChanged);
    _mode = mode..addListener(_modeChanged);
    _modeChanged();
  }

  void _sourceChanged() => isOnScreen ? _onChange!() : _missed = true;

  void _modeChanged() {
    if (!_missed || !isOnScreen) return;
    _missed = false;
    _onChange!();
  }

  @override
  void activate() {
    super.activate();
    if (_source != null) _followMode(); // it may have moved to another place
  }

  @override
  void dispose() {
    _source?.removeListener(_sourceChanged);
    _mode?.removeListener(_modeChanged);
    super.dispose();
  }
}
