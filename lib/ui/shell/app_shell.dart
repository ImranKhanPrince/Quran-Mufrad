import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../../core/core.dart';
import '../theme/theme.dart';
import 'app_nav.dart';
import 'app_scope.dart';
import 'breakpoints.dart';
import 'navigation_bars.dart';
import 'shell_controller.dart';
import 'shell_messages.dart';
import 'undo_bar.dart';

/// The frame around every screen (design spec 7.3 and 9.1): a bottom bar
/// below 600, a rail from 600, the five tabs, and the undo bar.
///
/// Each tab has its own navigator and stays alive once visited, so scroll
/// positions, open words and pages are as the user left them.
class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.controller, required this.screenOf});

  final ShellController controller;

  /// The screen of each tab.
  final Widget Function(AppTab tab) screenOf;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  ShellController get _shell => widget.controller;

  /// Whether the current page of each tab takes the back button (an open
  /// sheet, a running session, a page above the first).
  final Map<AppTab, bool> _takesBack = {};

  /// Each tab with its pages, made once: a new `Navigator` widget would build
  /// every page in it again.
  final Map<AppTab, Widget> _tabs = {};

  @override
  void initState() {
    super.initState();
    _shell.screenOf = widget.screenOf;
  }

  /// What the store has to tell. Null without an [AppScope], in tests of the
  /// shell by itself.
  ShellMessages? _messages;
  UserStore? _store;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final store = context.dependOnInheritedWidgetOfExactType<AppScope>()?.store;
    if (store == _store) return;
    _store = store;
    _messages?.dispose();
    _messages = store == null
        ? null
        : ShellMessages(
            notice: store.notice,
            saveFailed: store.saveFailed,
            onDetails: _openSettings,
          );
  }

  /// Settings itself, not a page that was left open in it.
  void _openSettings() {
    _shell.go(AppTab.settings);
    _shell.go(AppTab.settings);
  }

  @override
  void dispose() {
    _messages?.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(AppShell old) {
    super.didUpdateWidget(old);
    if (old.controller == widget.controller && old.screenOf == widget.screenOf) return;
    _shell.screenOf = widget.screenOf;
    _tabs.clear();
  }

  void _onBack(bool didPop, Object? result) {
    if (didPop) return;
    final tab = _shell.tab.value;
    _shell.navigatorKey(tab).currentState?.maybePop().then((handled) {
      if (!handled && tab != AppTab.read) _shell.go(AppTab.read);
    });
  }

  bool _onNavigation(AppTab tab, NavigationNotification notification) {
    if (_takesBack[tab] != notification.canHandlePop) {
      setState(() => _takesBack[tab] = notification.canHandlePop);
    }
    return true; // the PopScope below speaks for all tabs
  }

  Widget _tab(AppTab tab, {required bool active}) => Offstage(
    key: ValueKey(tab),
    offstage: !active,
    child: TickerMode(
      enabled: active,
      child: ExcludeFocus(
        excluding: !active,
        child: _SleepingTab(
          active: active,
          child: _tabs[tab] ??= NotificationListener<NavigationNotification>(
            onNotification: (n) => _onNavigation(tab, n),
            child: Navigator(
              key: _shell.navigatorKey(tab),
              onGenerateRoute: (_) => instantRoute<void>(
                (_) => AppNavScope(nav: _shell.tabNav[tab]!, child: widget.screenOf(tab)),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppThemes.systemBars(Theme.of(context).brightness),
      child: Material(
        color: AppColors.of(context).bg,
        child: ListenableBuilder(
          listenable: Listenable.merge([_shell, _messages]),
          builder: (context, _) {
            final window = WindowClass.of(context);
            final tab = _shell.tab.value;
            final showBar = window.isCompact && !_shell.chromeHidden;
            final barHeight = showBar ? BottomBar.heightOf(context) : 0.0;
            final reading = tab == AppTab.read && _shell.isTabScreen;
            final listPane = reading
                ? WindowClass.readerHasListPane(MediaQuery.widthOf(context))
                : window.hasListPane &&
                      _shell.isTabScreen &&
                      (tab == AppTab.library || tab == AppTab.dictionary);
            final insets = MediaQuery.paddingOf(context);
            final message = _messages?.current;
            // Settings says it in full. A session and the word sheet have the
            // window to themselves.
            final waits = tab == AppTab.settings || _shell.chromeHidden;

            return PopScope(
              canPop: tab == AppTab.read && _takesBack[tab] != true,
              onPopInvokedWithResult: _onBack,
              child: UndoBarHost(
                bottomBar: barHeight,
                left:
                    insets.left +
                    (window.hasRail ? WindowClass.railWidth : 0) +
                    (listPane ? WindowClass.listPaneWidth : 0),
                right: insets.right + (reading ? window.wordPaneWidth : 0),
                standing: message,
                standingWaits: waits,
                child: Column(
                  children: [
                    Expanded(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (window.hasRail)
                            FocusTraversalGroup(
                              key: const ValueKey('rail'),
                              child: NavRail(
                                tab: tab,
                                onTab: _shell.go,
                                onMark: _shell.showMarksKey,
                              ),
                            ),
                          Expanded(
                            key: const ValueKey('content'),
                            child: _ContentInsets(
                              bottomBar: barHeight,
                              hasRail: window.hasRail,
                              rightColor: reading && window.hasWordPane
                                  ? AppColors.of(context).surface
                                  : null,
                              child: FocusTraversalGroup(
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    for (final t in AppTab.values)
                                      if (_shell.isVisited(t)) _tab(t, active: t == tab),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (showBar)
                      FocusTraversalGroup(
                        child: BottomBar(tab: tab, onTab: _shell.go),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Keeps the content clear of the system areas at the sides (a phone on its
/// side has its buttons or its camera there), and takes these, and what the
/// navigation already covers, out of the insets the screens see. They have to
/// look at the top and the bottom only.
class _ContentInsets extends StatelessWidget {
  const _ContentInsets({
    required this.bottomBar,
    required this.hasRail,
    required this.rightColor,
    required this.child,
  });

  final double bottomBar;
  final bool hasRail;

  /// Of the strip on the right: goes on with the pane beside it.
  final Color? rightColor;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final outside = MediaQuery.of(context);
    var media = outside.removePadding(
      removeLeft: true,
      removeRight: true,
      removeBottom: bottomBar > 0,
    );
    final keyboard = math.max(0.0, media.viewInsets.bottom - bottomBar);
    media = media.copyWith(viewInsets: media.viewInsets.copyWith(bottom: keyboard));
    // Wider windows have it only in the column under the bar.
    if (WindowClass.of(context).isCompact) media = StandingRoom.add(context, media);
    return Padding(
      padding: EdgeInsets.only(left: hasRail ? 0 : outside.padding.left),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: MediaQuery(data: media, child: child),
          ),
          SizedBox(
            width: outside.padding.right,
            child: rightColor == null ? null : ColoredBox(color: rightColor!),
          ),
        ],
      ),
    );
  }
}

/// Lets a tab that is not showing sleep: it keeps the size and the
/// [MediaQuery] it had. So opening the word sheet, which hides the bottom
/// bar, or the keyboard does not lay out screens that nobody sees. They catch
/// up when their tab is shown again.
class _SleepingTab extends StatefulWidget {
  const _SleepingTab({required this.active, required this.child});

  final bool active;
  final Widget child;

  @override
  State<_SleepingTab> createState() => _SleepingTabState();
}

class _SleepingTabState extends State<_SleepingTab> {
  MediaQueryData? _media;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    if (widget.active || _media == null) _media = media;
    return MediaQuery(
      data: _media!,
      child: _SleepingLayout(active: widget.active, child: widget.child),
    );
  }
}

class _SleepingLayout extends SingleChildRenderObjectWidget {
  const _SleepingLayout({required this.active, required super.child});

  final bool active;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderSleepingLayout(active);

  @override
  void updateRenderObject(BuildContext context, _RenderSleepingLayout renderObject) =>
      renderObject.active = active;
}

class _RenderSleepingLayout extends RenderProxyBox {
  _RenderSleepingLayout(this._active);

  bool _active;
  set active(bool value) {
    if (value == _active) return;
    _active = value;
    if (value) markNeedsLayout();
  }

  @override
  bool get sizedByParent => true; // the tabs fill the content area

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void performLayout() {
    if (_active || !child!.hasSize) child!.layout(constraints);
  }
}
