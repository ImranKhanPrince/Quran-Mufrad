import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/app.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/ui/ayah/ayah.dart';

import 'support/shots.dart';

/// Drives the real app by taps, for the tests that go from one screen to
/// another.
class AppDriver {
  AppDriver._(this.tester, this.env);

  final WidgetTester tester;
  final ShotEnv env;

  /// Starts the app in a window of [size], with a phone's system bars on
  /// [ShotSize.phone]. [prepare] changes the seeded store first.
  static Future<AppDriver> start(
    WidgetTester tester,
    ShotSize size, {
    void Function(ShotEnv env)? prepare,
  }) async {
    final env = await ShotEnv.load(tester);
    prepare?.call(env);
    if (size == ShotSize.phone) {
      tester.view.padding = tester.view.viewPadding = FakeViewPadding(
        top: 32 * size.pixelRatio,
        bottom: 20 * size.pixelRatio,
      );
    }
    await pumpShot(tester, MufradatApp(repo: env.repo, store: env.store), size);
    return AppDriver._(tester, env);
  }

  Future<void> tap(Finder finder) async {
    await tester.tap(finder);
    await settle(tester);
  }

  /// Taps [text], the first on screen from the top of the tree.
  Future<void> tapText(String text) => tap(find.text(text).hitTestable().first);

  Finder lineOf(WordLoc loc) =>
      find.byWidgetPredicate((w) => w is AyahLineView && w.line.contains(loc));

  /// Taps a word of the reader's text.
  Future<void> tapWord(WordLoc loc) async {
    final line = tester.widget<AyahLineView>(lineOf(loc)).line;
    await tester.tapAt(
      tester.getTopLeft(lineOf(loc)) + Offset(line.cellOf(loc)!.centre, line.baseline - 8),
    );
    await settle(tester);
  }

  WordLoc? get selectedWord =>
      tester.widget<AyahLineView>(find.byType(AyahLineView).first).selected;

  Future<void> back() async {
    await tester.binding.handlePopRoute();
    await settle(tester);
  }

  /// Resizes the window, as unfolding a phone or dragging a browser does.
  Future<void> resize(Size size) async {
    tester.view.physicalSize = size * tester.view.devicePixelRatio;
    await settle(tester);
    expect(tester.takeException(), isNull, reason: '$size');
  }

  /// Raises or hides the on-screen keyboard.
  Future<void> keyboard(double height) async {
    tester.view.viewInsets = FakeViewPadding(bottom: height * tester.view.devicePixelRatio);
    await settle(tester);
  }

  /// Lets an undo bar run out: it has a timer.
  Future<void> finish() async {
    await tester.pump(const Duration(seconds: 7));
    await settle(tester);
    expect(tester.takeException(), isNull);
  }
}
