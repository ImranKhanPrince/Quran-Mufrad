import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/theme.dart';
import '../widgets/widgets.dart';

/// Runs [load] once and shows [builder] with its result: until then the
/// paper background with the app's mark, and a plain message if it fails.
/// The user's theme is not known yet, so it follows the system.
class Launch<T> extends StatefulWidget {
  const Launch({super.key, required this.load, required this.builder});

  final Future<T> Function() load;
  final Widget Function(T data) builder;

  @override
  State<Launch<T>> createState() => _LaunchState<T>();
}

class _LaunchState<T> extends State<Launch<T>> {
  late Future<T> _loading = widget.load();

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
    future: _loading,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.done) {
        if (snapshot.hasData) return widget.builder(snapshot.requireData);
        debugPrint('Mufradat: could not start: ${snapshot.error}');
        return _LaunchPage(
          child: EmptyState(
            'The Quran text could not be opened.',
            action: 'Try again',
            onAction: () => setState(() => _loading = widget.load()),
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
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppThemes.of(brightness),
      home: AnnotatedRegion<SystemUiOverlayStyle>(
        value: AppThemes.systemBars(brightness),
        child: Material(
          color: brightness == Brightness.dark ? AppColors.dark.bg : AppColors.light.bg,
          child: child,
        ),
      ),
    );
  }
}
