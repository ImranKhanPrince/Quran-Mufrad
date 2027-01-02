import 'package:flutter/material.dart';

import '../../core/core.dart';
import '../theme/theme.dart';
import 'app_nav.dart';
import 'app_scope.dart';
import 'language_scope.dart';
import 'undo_bar.dart';

/// One screen by itself, with everything it needs from the app: theme, text
/// scaling, scope, an undo bar, and a navigation that only records calls.
/// For screenshot tests.
///
/// ```dart
/// final nav = RecordingAppNav();
/// await pumpShot(
///   tester,
///   AppFrame(repo: env.repo, store: env.store, nav: nav, child: const LibraryScreen()),
///   ShotSize.phone,
/// );
/// await tester.tap(…);
/// expect(nav.calls, ['openRoot أمن']);
/// ```
///
/// The Arabic font is the one of the store's settings, if [repo] has it in
/// memory, otherwise Amiri: load it first with `repo.script(font)`.
///
/// The language is that of the store's settings too, and follows them.
///
/// There is no navigation bar or rail, so [child] gets the whole window. To
/// see a screen with them, pump `MufradatApp`.
class AppFrame extends StatefulWidget {
  const AppFrame({
    super.key,
    required this.repo,
    required this.store,
    required this.child,
    this.brightness = Brightness.light,
    this.nav,
  });

  final QuranRepo repo;
  final UserStore store;
  final Widget child;
  final Brightness brightness;

  /// Pass one to look at [RecordingAppNav.calls] afterwards.
  final RecordingAppNav? nav;

  @override
  State<AppFrame> createState() => _AppFrameState();
}

class _AppFrameState extends State<AppFrame> {
  late final RecordingAppNav _ownNav = RecordingAppNav();

  @override
  Widget build(BuildContext context) => AppData(
    repo: widget.repo,
    store: widget.store,
    child: AppNavScope(
      nav: widget.nav ?? _ownNav,
      child: LanguageScope(
        data: widget.repo.language,
        builder: (context) => MaterialApp(
          debugShowCheckedModeBanner: false,
          locale: MaterialLanguage.locale,
          supportedLocales: MaterialLanguage.supported,
          localizationsDelegates: MaterialLanguage.delegates,
          theme: AppThemes.of(widget.brightness),
          themeAnimationDuration: Duration.zero,
          // The undo bar is above the navigator here, so that pages the screen
          // opens inside the content area find it, as they do in the shell.
          builder: (context, child) => clampTextScale(
            Material(
              color: AppColors.of(context).bg,
              child: UndoBarHost(child: child!),
            ),
          ),
          home: Material(type: MaterialType.transparency, child: widget.child),
        ),
      ),
    ),
  );
}

/// Lets Latin text follow the system text size up to [maxTextScale].
Widget clampTextScale(Widget child) =>
    MediaQuery.withClampedTextScaling(maxScaleFactor: maxTextScale, child: child);
