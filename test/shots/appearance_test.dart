import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/features/settings/licences_page.dart';
import 'package:mufradat/features/settings/settings_screen.dart';
import 'package:mufradat/ui/shell/shell.dart';

import '../support/font_bundle.dart';
import '../support/shots.dart';

/// Settings and the licences page with both Arabic fonts.
void main() {
  const windows = [
    ('360', ShotSize.phone, Size(360, 1100)),
    ('448', ShotSize.phone, Size(448, 1100)),
    ('tablet', ShotSize.tablet, Size(834, 1194)),
    ('desktop', ShotSize.desktop, Size(1440, 1000)),
  ];

  Future<void> show(
    WidgetTester tester,
    Widget child,
    (String, ShotSize, Size) window, {
    required QuranRepo repo,
    required UserStore store,
    required Brightness brightness,
  }) async {
    await pumpShot(
      tester,
      AppFrame(repo: repo, store: store, brightness: brightness, child: child),
      window.$2,
    );
    tester.view.physicalSize = window.$3 * window.$2.pixelRatio;
    await settle(tester);
    expect(tester.takeException(), isNull);
  }

  for (final brightness in Brightness.values) {
    final suffix = brightness == Brightness.dark ? '-dark' : '';
    for (final window in windows) {
      for (final font in ArabicFont.values) {
        shotTest('settings ${font.name} ${window.$1}$suffix', (tester) async {
          final env = await ShotEnv.load(tester, font: font);
          await show(
            tester,
            SettingsScreen(clock: () => shotNow),
            window,
            repo: env.repo,
            store: env.store,
            brightness: brightness,
          );
          await snap(tester, 'settings-${font.name}-${window.$1}$suffix');
          if (font == ArabicFont.madinah && window.$2 == ShotSize.phone) {
            env.store.updateSettings((s) => s.copyWith(arabicScale: 1.6));
            await settle(tester);
            await snap(tester, 'settings-madinah-${window.$1}-largest$suffix');
          }
        });
      }

      shotTest('licences ${window.$1}$suffix', (tester) async {
        // The bundle keeps each asset's future, which only completes in the
        // test that asked first.
        rootBundle.clear();
        final env = await ShotEnv.load(tester, font: ArabicFont.madinah);
        await show(
          tester,
          const LicencesPage(),
          window,
          repo: env.repo,
          store: env.store,
          brightness: brightness,
        );
        await snap(tester, 'licences-fonts-${window.$1}$suffix');
      });
    }

    shotTest('a font that could not be loaded$suffix', (tester) async {
      late QuranRepo repo;
      late UserStore store;
      await tester.runAsync(() async {
        await loadAppFonts();
        repo = await QuranRepo.load(bundle: FontBundle()..release(broken: true));
        store = await UserStore.open(repo: repo, storage: MemoryStorage(), autosave: false);
      });
      store.updateSettings((s) => s.copyWith(arabicFont: ArabicFont.amiri));
      tester.platformDispatcher.textScaleFactorTestValue = 1;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await show(
        tester,
        SettingsScreen(clock: () => shotNow),
        windows.first,
        repo: repo,
        store: store,
        brightness: brightness,
      );
      await tester.tap(find.text('Madinah'));
      await settle(tester);
      expect(find.text('That font could not be loaded.'), findsOneWidget);
      await snap(tester, 'settings-font-failed$suffix');
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      await settle(tester);
      expect(tester.takeException(), isNull);
      await snap(tester, 'settings-font-failed-large$suffix');
      await tester.pumpWidget(const SizedBox());
      store.dispose();
    });
  }
}
