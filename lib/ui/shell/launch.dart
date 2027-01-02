import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/l10n.dart';
import '../theme/theme.dart';
import '../widgets/widgets.dart';
import 'language_scope.dart';

/// Runs [load] once and shows [builder] with its result: until then the
/// paper background with the app's mark, and a plain message if it fails.
/// The user's theme is not known yet, so it follows the system. His language
/// is known as soon as [load] has read it, before it can fail.
class Launch<T> extends StatefulWidget {
  const Launch({super.key, required this.load, required this.builder});

  final Future<T> Function() load;
  final Widget Function(T data) builder;

  @override
  State<Launch<T>> createState() => _LaunchState<T>();
}

class _LaunchState<T> extends State<Launch<T>> {
  late Future<T> _loading = widget.load();

  void _tryAgain() => setState(() {
    // The next frame listens to it; it may fail before.
    _loading = widget.load()..ignore();
  });

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
    future: _loading,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.done) {
        if (snapshot.hasData) return widget.builder(snapshot.requireData);
        debugPrint('Mufradat: could not start: ${snapshot.error}');
        return _LaunchPage(
          child: Builder(
            builder: (_) => EmptyState(
              l10n.settings.quranNotOpened,
              action: l10n.common.tryAgain,
              onAction: _tryAgain,
            ),
          ),
        );
      }
      return const _LaunchPage(
        child: Center(child: FlagMark(FlagMark.allKnown, size: MarkSize.lg, semantics: false)),
      );
    },
  );
}

class _LaunchPage extends StatelessWidget {
  const _LaunchPage({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final brightness = MediaQuery.platformBrightnessOf(context);
    return LanguageScope(
      builder: (context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        locale: MaterialLanguage.locale,
        supportedLocales: MaterialLanguage.supported,
        localizationsDelegates: MaterialLanguage.delegates,
        theme: AppThemes.of(brightness),
        home: AnnotatedRegion<SystemUiOverlayStyle>(
          value: AppThemes.systemBars(brightness),
          child: Material(
            color: brightness == Brightness.dark ? AppColors.dark.bg : AppColors.light.bg,
            child: child,
          ),
        ),
      ),
    );
  }
}
