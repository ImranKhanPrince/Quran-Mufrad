import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../../core/core.dart';
import '../../l10n/l10n.dart';
import '../theme/theme.dart';
import '../widgets/widgets.dart';
import 'app_nav.dart';

/// Builds the page of a root. A parameter so that the shell can be tested
/// without the real screens.
/// [overPage]: the page stands above another page of its tab, so its way back
/// is the plain one, whatever [back] names.
typedef RootPageBuilder =
    Widget Function(RootInfo root, Lemma? from, String? back, {required bool overPage});

/// Builds the page of all places a word occurs.
typedef OccurrencesPageBuilder = Widget Function(Lemma lemma);

/// One page inside a tab: the tab's own screen, or on top of it the page of
/// a root or of a word's occurrences, or a visit of the reader.
class _ShellPage {
  _ShellPage({this.root, this.occurrencesOf, bool isVisit = false, this.returnTo})
    : isVisit = ValueNotifier(isVisit);

  final RootInfo? root;
  final Lemma? occurrencesOf;
  bool chromeHidden = false;

  final ValueNotifier<WordLoc?> readerTarget = ValueNotifier(null);
  final ValueNotifier<bool> isVisit;

  /// The tab to go back to when this visit is closed, if not Read itself.
  AppTab? returnTo;

  /// Null for the first page of a tab.
  Route<void>? route;

  bool get isTabScreen => root == null && occurrencesOf == null;
}

/// The state behind the shell: which tab is showing, the pages opened inside
/// each, and whether the bottom bar is hidden.
class ShellController extends ChangeNotifier implements AppNav {
  ShellController({required this.rootPage, required this.occurrencesPage});

  final RootPageBuilder rootPage;
  final OccurrencesPageBuilder occurrencesPage;

  /// Builds the screen of a tab. `AppShell` sets it.
  late Widget Function(AppTab tab) screenOf;

  /// The outer navigator, for dialogs over the whole window.
  final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey();

  final Map<AppTab, GlobalKey<NavigatorState>> _navigators = {
    for (final tab in AppTab.values) tab: GlobalKey(debugLabel: 'tab ${tab.name}'),
  };
  final Map<AppTab, List<_ShellPage>> _pages = {
    for (final tab in AppTab.values) tab: [_ShellPage()],
  };
  final Set<AppTab> _visited = {AppTab.read};
  bool _disposed = false;

  @override
  final ValueNotifier<AppTab> tab = ValueNotifier(AppTab.read);

  /// Of the reader on top in Read.
  @override
  ValueNotifier<WordLoc?> get readerTarget =>
      _pages[AppTab.read]!.lastWhere((page) => page.isTabScreen).readerTarget;

  @override
  ValueListenable<bool> get isVisit => _top.isVisit;

  /// Whether [tab] has been shown yet; its screen is built only then.
  bool isVisited(AppTab tab) => _visited.contains(tab);

  GlobalKey<NavigatorState> navigatorKey(AppTab tab) => _navigators[tab]!;

  /// The [AppNav] for the first page of [tab].
  late final Map<AppTab, AppNav> tabNav = {
    for (final tab in AppTab.values) tab: _PageNav(this, _pages[tab]!.first),
  };

  _ShellPage get _top => _pages[tab.value]!.last;

  /// Whether the page on top asked for the bottom bar to go away.
  bool get chromeHidden => _top.chromeHidden;

  /// Whether a page opened inside the current tab covers its screen.
  bool get isPageOpen => _pages[tab.value]!.length > 1;

  /// Whether the page on top is the tab's own screen: its first page, or the
  /// reader on a visit.
  bool get isTabScreen => _top.isTabScreen;

  /// Tells the shell to rebuild; after the frame when called while building.
  void _changed() {
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (!_disposed) notifyListeners();
      });
    } else if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void go(AppTab tab) {
    if (tab == this.tab.value) {
      _backToFirstPage(tab);
      return;
    }
    for (final page in _pages[AppTab.read]!.reversed) {
      if (!page.isVisit.value) continue;
      _stay(page);
      break;
    }
    _show(tab);
  }

  void _show(AppTab tab) {
    _visited.add(tab);
    this.tab.value = tab;
    _changed();
  }

  void _backToFirstPage(AppTab tab) {
    for (final page in _pages[tab]!) {
      page.returnTo = null;
    }
    _navigators[tab]!.currentState?.popUntil((route) => route.isFirst);
  }

  @override
  void openRoot(RootInfo root, {Lemma? from, String Function()? back}) {
    if (_top.root?.id == root.id) return; // already on this page
    // Above another page it is the plain way back; also above a page the tab
    // pushed itself, such as Statistics over Revise.
    final overPage = isPageOpen || (_navigators[tab.value]!.currentState?.canPop() ?? false);
    _open(_ShellPage(root: root), (_) => rootPage(root, from, back?.call(), overPage: overPage));
  }

  @override
  void openOccurrences(Lemma lemma) {
    if (_top.occurrencesOf?.id == lemma.id) return; // already on this page
    _open(_ShellPage(occurrencesOf: lemma), (_) => occurrencesPage(lemma));
  }

  void _open(_ShellPage page, WidgetBuilder builder) {
    final pages = _pages[tab.value]!;
    final route = page.route = instantRoute<void>(
      (context) => AppNavScope(nav: _PageNav(this, page), child: builder(context)),
    );
    pages.add(page);
    _changed();
    _navigators[tab.value]!.currentState!.push(route).whenComplete(() {
      pages.remove(page);
      final back = page.returnTo;
      back == null ? _changed() : _show(back);
    });
  }

  @override
  void openInReader(WordLoc loc) {
    final from = tab.value;
    if (from != AppTab.read) _show(AppTab.read);
    // A page of its own, so that the list he came from and the place where
    // he was reading wait below it as they are.
    final visit = _ShellPage(isVisit: true, returnTo: from == AppTab.read ? null : from);
    visit.readerTarget.value = loc;
    _open(visit, (_) => screenOf(AppTab.read));
  }

  @override
  void stay() => _stay(_top);

  /// Makes [visit] the first page of Read.
  void _stay(_ShellPage visit) {
    final route = visit.route;
    if (!visit.isVisit.value || route == null) return;
    final pages = _pages[AppTab.read]!;
    for (final page in pages) {
      page.returnTo = null;
    }
    pages.removeRange(0, pages.indexOf(visit));
    final navigator = _navigators[AppTab.read]!.currentState!;
    while (!route.isFirst) {
      navigator.removeRouteBelow(route);
    }
    visit.isVisit.value = false;
    _changed();
  }

  @override
  void setChromeHidden(bool hidden) => _setChromeHidden(_top, hidden);

  void _setChromeHidden(_ShellPage page, bool hidden) {
    if (page.chromeHidden == hidden) return;
    page.chromeHidden = hidden;
    _changed();
  }

  @override
  void showMarksKey() {
    showAppModal<void>(
      rootNavigatorKey.currentContext!,
      builder: (context) => AppDialog(
        maxWidth: 400,
        content: const MarksKey(),
        actions: [
          AppButton.outlined(
            l10n.common.ok,
            height: 46,
            autofocus: true,
            onTap: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _disposed = true;
    tab.dispose();
    super.dispose();
  }
}

/// The shell's navigation as seen from one page, so that hiding the bottom
/// bar stays tied to the page that asked, whatever is opened above it.
class _PageNav implements AppNav {
  const _PageNav(this._shell, this._page);

  final ShellController _shell;
  final _ShellPage _page;

  @override
  ValueNotifier<AppTab> get tab => _shell.tab;

  @override
  ValueNotifier<WordLoc?> get readerTarget => _page.readerTarget;

  @override
  ValueListenable<bool> get isVisit => _page.isVisit;

  @override
  void stay() => _shell._stay(_page);

  @override
  void go(AppTab tab) => _shell.go(tab);

  @override
  void openRoot(RootInfo root, {Lemma? from, String Function()? back}) =>
      _shell.openRoot(root, from: from, back: back);

  @override
  void openOccurrences(Lemma lemma) => _shell.openOccurrences(lemma);

  @override
  void openInReader(WordLoc loc) => _shell.openInReader(loc);

  @override
  void setChromeHidden(bool hidden) => _shell._setChromeHidden(_page, hidden);

  @override
  void showMarksKey() => _shell.showMarksKey();
}

/// A page that appears at once: the app has no page transitions (spec 6).
/// Use it for a full page inside a tab, such as the phone's surah list:
/// `Navigator.of(context).push(instantRoute((_) => …))`.
Route<T> instantRoute<T>(WidgetBuilder builder) => PageRouteBuilder<T>(
  transitionDuration: Duration.zero,
  reverseTransitionDuration: Duration.zero,
  pageBuilder: (context, _, _) =>
      ColoredBox(color: AppColors.of(context).bg, child: builder(context)),
);
