import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/features/statistics/statistics_page.dart';
import 'package:mufradat/features/statistics/study_figures.dart';
import 'package:mufradat/ui/shell/shell.dart';

import '../statistics_test.dart' show freshStore, openInApp, studyHistory;
import '../support/bangla.dart';
import '../support/shots.dart';

/// The Statistics page in English and Bangla, at the widths of the spec, light
/// and dark. Look at the pictures in `test/shots/out`.
void main() {
  Future<void> page(
    WidgetTester tester,
    String name, {
    required AppLanguage language,
    required Size size,
    double scale = 1,
    Brightness brightness = Brightness.light,
    bool first = false,
  }) async {
    final env = await ShotEnv.load(tester, language: language);
    final store = first
        ? await freshStore(tester, env.repo, words: 6)
        : await studyHistory(tester, env.repo);
    store.updateSettings((s) => s.copyWith(language: language));
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpShot(
      tester,
      AppFrame(repo: env.repo, store: store, brightness: brightness, child: const StatisticsPage()),
      ShotSize.phone,
    );
    tester.view.physicalSize = size * tester.view.devicePixelRatio;
    await settle(tester);
    expect(tester.takeException(), isNull);
    expectNothingCut(tester, within: find.byType(StatisticsPage));
    if (language == AppLanguage.bn) {
      expect(latinTexts(tester, within: find.byType(StatisticsPage)), isEmpty);
    }
    await snap(tester, name);
  }

  const en = AppLanguage.en;
  const bn = AppLanguage.bn;
  const dark = Brightness.dark;
  for (final (name, language, size, scale, brightness) in [
    ('stats-phone', en, const Size(390, 1900), 1.0, Brightness.light),
    ('stats-320-large', en, const Size(320, 2300), 1.3, Brightness.light),
    ('stats-tablet', en, const Size(762, 1500), 1.0, Brightness.light),
    ('stats-desktop-dark', en, const Size(1368, 1100), 1.0, dark),
    ('bn-stats-320', bn, const Size(320, 2100), 1.0, Brightness.light),
    ('bn-stats-320-large', bn, const Size(320, 2600), 1.3, Brightness.light),
    ('bn-stats-360', bn, const Size(360, 2000), 1.0, Brightness.light),
    ('bn-stats-360-large', bn, const Size(360, 2400), 1.3, Brightness.light),
    ('bn-stats-360-dark', bn, const Size(360, 2000), 1.0, dark),
    ('bn-stats-tablet', bn, const Size(762, 1600), 1.0, Brightness.light),
    ('bn-stats-tablet-dark', bn, const Size(762, 1600), 1.0, dark),
    ('bn-stats-tablet-large', bn, const Size(762, 1900), 1.3, Brightness.light),
    ('bn-stats-964', bn, const Size(964, 1200), 1.0, Brightness.light),
    ('bn-stats-desktop', bn, const Size(1368, 1100), 1.0, Brightness.light),
    ('bn-stats-desktop-dark', bn, const Size(1368, 1100), 1.0, dark),
    ('bn-stats-desktop-large', bn, const Size(1368, 1300), 1.3, Brightness.light),
  ]) {
    shotTest(name, (tester) async {
      await page(
        tester,
        name,
        language: language,
        size: size,
        scale: scale,
        brightness: brightness,
      );
    });
  }

  shotTest('bn-stats-first', (tester) async {
    await page(tester, 'bn-stats-first', language: bn, size: const Size(360, 900), first: true);
  });

  shotTest('bn-stats-first-desktop', (tester) async {
    await page(
      tester,
      'bn-stats-first-desktop',
      language: bn,
      size: const Size(1368, 900),
      first: true,
    );
  });

  for (final (name, size) in [
    ('bn-stats-sheet', ShotSize.phone),
    ('bn-stats-pane', ShotSize.desktop),
  ]) {
    shotTest(name, (tester) async {
      final env = await ShotEnv.load(tester, language: bn);
      final store = await studyHistory(tester, env.repo);
      store.updateSettings((s) => s.copyWith(language: bn));
      await openInApp(tester, env.repo, store, size);
      final entry = worthAnotherLook(store.entries).first;
      await tester.ensureVisible(find.byKey(ValueKey(entry.lemma.id)));
      await settle(tester);
      await tester.tap(find.byKey(ValueKey(entry.lemma.id)));
      await settle(tester);
      expect(tester.takeException(), isNull);
      expectNothingCut(tester, within: find.byType(StatisticsPage));
      await snap(tester, name);
    });
  }

  shotTest('bn-stats-empty', (tester) async {
    final env = await ShotEnv.load(tester, language: bn);
    final store = await freshStore(tester, env.repo, words: 1);
    store.updateSettings((s) => s.copyWith(language: bn));
    await openInApp(tester, env.repo, store, ShotSize.phone);
    store.remove(store.entries.single.lemma);
    await settle(tester);
    expectNothingCut(tester, within: find.byType(StatisticsPage));
    await snap(tester, 'bn-stats-empty');
  });
}
