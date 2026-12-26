import 'package:flutter/widgets.dart';

import '../../core/core.dart';

/// Gives every screen the Quran data and the user's words.
///
/// ```dart
/// final store = AppScope.of(context).store;
/// ```
class AppScope extends InheritedWidget {
  const AppScope({super.key, required this.repo, required this.store, required super.child});

  final QuranRepo repo;
  final UserStore store;

  static AppScope of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'No AppScope above this widget. Wrap it in AppFrame in tests.');
    return scope!;
  }

  @override
  bool updateShouldNotify(AppScope old) => old.repo != repo || old.store != store;
}
