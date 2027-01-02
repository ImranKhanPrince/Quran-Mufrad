import 'package:flutter/material.dart';

import 'core/core.dart';
import 'features/dictionary/dictionary_screen.dart';
import 'features/dictionary/occurrences_page.dart';
import 'features/library/library_screen.dart';
import 'features/library/root_page.dart';
import 'features/reader/reader_screen.dart';
import 'features/revise/revise_screen.dart';
import 'features/settings/settings_screen.dart';
import 'l10n/l10n.dart';
import 'ui/shell/shell.dart';
import 'ui/theme/theme.dart';

/// The app, once its data is loaded.
class MufradatApp extends StatefulWidget {
  const MufradatApp({super.key, required this.repo, required this.store});

  final QuranRepo repo;
  final UserStore store;

  @override
  State<MufradatApp> createState() => _MufradatAppState();
}

class _MufradatAppState extends State<MufradatApp> {
  late final ShellController _shell = ShellController(
    rootPage: (root, from, back, {required overPage}) =>
        RootPage(root: root, from: from, back: back, overPage: overPage),
    occurrencesPage: (lemma) => OccurrencesPage(lemma: lemma),
  );
  late AppTheme _theme = widget.store.settings.value.theme;

  @override
  void initState() {
    super.initState();
    widget.store.settings.addListener(_onSettings);
  }

  @override
  void didUpdateWidget(MufradatApp old) {
    super.didUpdateWidget(old);
    if (old.store == widget.store) return;
    old.store.settings.removeListener(_onSettings);
    widget.store.settings.addListener(_onSettings);
    _theme = widget.store.settings.value.theme;
  }

  @override
  void dispose() {
    widget.store.settings.removeListener(_onSettings);
    _shell.dispose();
    super.dispose();
  }

  /// Settings change often (the reading place is one); only the theme, the
  /// Arabic font and the language concern the whole app, and [AppData] sees to
  /// the font and to the language.
  void _onSettings() {
    final theme = widget.store.settings.value.theme;
    if (theme != _theme) setState(() => _theme = theme);
  }

  static Widget _screenOf(AppTab tab) => switch (tab) {
    AppTab.read => const ReaderScreen(),
    AppTab.revise => const ReviseScreen(),
    AppTab.library => const LibraryScreen(),
    AppTab.dictionary => const DictionaryScreen(),
    AppTab.settings => const SettingsScreen(),
  };

  @override
  Widget build(BuildContext context) => AppData(
    repo: widget.repo,
    store: widget.store,
    child: AppNavScope(
      nav: _shell,
      child: LanguageScope(
        data: widget.repo.language,
        builder: (context) => MaterialApp(
          title: l10n.settings.appName,
          debugShowCheckedModeBanner: false,
          locale: MaterialLanguage.locale,
          supportedLocales: MaterialLanguage.supported,
          localizationsDelegates: MaterialLanguage.delegates,
          navigatorKey: _shell.rootNavigatorKey,
          theme: AppThemes.light,
          darkTheme: AppThemes.dark,
          themeMode: switch (_theme) {
            AppTheme.system => ThemeMode.system,
            AppTheme.light => ThemeMode.light,
            AppTheme.dark => ThemeMode.dark,
          },
          themeAnimationDuration: Duration.zero,
          builder: (context, child) => clampTextScale(child!),
          home: AppShell(controller: _shell, screenOf: _screenOf),
        ),
      ),
    ),
  );
}
