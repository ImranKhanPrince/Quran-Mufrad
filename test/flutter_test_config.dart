import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/l10n/l10n.dart';

/// Flutter runs every test file through this. The app starts in Bangla; the
/// tests look for English, so here, and nowhere else, English is the language
/// of whoever has not chosen one. A test that is about Bangla chooses it in the
/// settings of its store, or with [setAppLanguage]; the next test starts in
/// English again.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  void english() {
    defaultAppLanguage = AppLanguage.en;
    setAppLanguage(AppLanguage.en);
  }

  english();
  setUp(english);
  await testMain();
}
