import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../core/core.dart';

/// The five places of the app, in the order of the navigation.
enum AppTab { read, revise, library, dictionary, settings }

/// Moves between screens. Every feature navigates through this and never
/// builds another feature's screen itself.
///
/// ```dart
/// AppNav.of(context).openRoot(root, from: lemma);
/// ```
abstract class AppNav {
  /// The navigation of the page around [context]. Safe to keep: it does not
  /// depend on the context afterwards.
  static AppNav of(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<AppNavScope>();
    assert(scope != null, 'No AppNav above this widget. Wrap it in AppFrame in tests.');
    return scope!.nav;
  }

  /// The tab on screen.
  ValueListenable<AppTab> get tab;

  /// Where the reader on this page should jump next, or null. The reader
  /// looks at it when it is first built and listens to it from then on; it
  /// jumps, then sets it to null.
  ValueNotifier<WordLoc?> get readerTarget;

  /// Whether this page is a visit: [openInReader] put it on top of what the
  /// user was looking at, and back leads there. False once he [stay]s.
  ValueListenable<bool> get isVisit;

  /// The user goes on reading from this visit. What it covered is dropped,
  /// and back no longer returns to it. Does nothing on other pages.
  void stay();

  /// Shows [tab] as it was left. On the tab already showing, goes back to
  /// its first page.
  ///
  /// This is the user changing tab: a visit he leaves this way becomes the
  /// place where he reads (see [stay]).
  void go(AppTab tab);

  /// Opens the page of [root] inside the content area. [from] is the word it
  /// was opened from, whose gloss stays hidden while it is being guessed.
  ///
  /// [back] names the view it is opened from, if the tab's name does not say
  /// it well enough. It is asked each time the page is built, so that the name
  /// follows the language.
  void openRoot(RootInfo root, {Lemma? from, String Function()? back});

  /// Opens the list of every place [lemma] occurs, inside the content area.
  void openOccurrences(Lemma lemma);

  /// Shows [loc] in the reader, with its word open, as a visit: a page of
  /// its own on top of the Read tab. Back returns to where the user was, be
  /// it a list of places in Read or another tab, exactly as he left it.
  void openInReader(WordLoc loc);

  /// Hides the phone's bottom bar while this page is on top; the page then
  /// gets the full height, down to the bottom edge of the screen. For the
  /// revision session, and for the word sheet: hide when the sheet starts to
  /// open, show again when it has finished closing. Wider windows ignore it.
  void setChromeHidden(bool hidden);

  /// Shows "The marks", the explanation of the three bars.
  void showMarksKey();
}

/// Provides [AppNav.of]. The shell and `AppFrame` set it up.
class AppNavScope extends InheritedWidget {
  const AppNavScope({super.key, required this.nav, required super.child});

  final AppNav nav;

  @override
  bool updateShouldNotify(AppNavScope old) => old.nav != nav;
}

/// An [AppNav] that goes nowhere and writes down what it was asked, for
/// tests of one screen (see `AppFrame`).
///
/// ```dart
/// final nav = RecordingAppNav();
/// await pumpShot(tester, AppFrame(…, nav: nav, child: const RootPage(…)), ShotSize.phone);
/// …
/// expect(nav.calls, ['openInReader 2:3:2']);
/// ```
class RecordingAppNav implements AppNav {
  RecordingAppNav({AppTab tab = AppTab.read}) : tab = ValueNotifier(tab);

  /// Every call in order: "go library", "openRoot أمن", "openRoot أمن from
  /// آمَنَ", "openOccurrences آمَنَ", "openInReader 2:3:2", "setChromeHidden
  /// true", "stay", "showMarksKey".
  final List<String> calls = [];

  bool chromeHidden = false;

  @override
  final ValueNotifier<AppTab> tab;

  @override
  final ValueNotifier<WordLoc?> readerTarget = ValueNotifier(null);

  @override
  final ValueNotifier<bool> isVisit = ValueNotifier(false);

  @override
  void stay() {
    calls.add('stay');
    isVisit.value = false;
  }

  @override
  void go(AppTab tab) {
    calls.add('go ${tab.name}');
    this.tab.value = tab;
  }

  @override
  void openRoot(RootInfo root, {Lemma? from, String Function()? back}) =>
      calls.add('openRoot ${root.letters}${from == null ? '' : ' from ${from.text}'}');

  @override
  void openOccurrences(Lemma lemma) => calls.add('openOccurrences ${lemma.text}');

  @override
  void openInReader(WordLoc loc) {
    calls.add('openInReader $loc');
    readerTarget.value = loc;
  }

  @override
  void setChromeHidden(bool hidden) {
    calls.add('setChromeHidden $hidden');
    chromeHidden = hidden;
  }

  @override
  void showMarksKey() => calls.add('showMarksKey');
}
