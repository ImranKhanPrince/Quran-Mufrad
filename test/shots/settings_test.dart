import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/app.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/features/settings/settings_screen.dart';
import 'package:mufradat/ui/shell/shell.dart';

import '../support/shots.dart';

/// A device whose backup was written two minutes before [shotNow].
class _PhoneStorage extends MemoryStorage {
  static const path = '/storage/emulated/0/Documents/Mufradat/mufradat-backup.json';
  bool broken = false;
  bool full = false;

  @override
  Future<void> write(String data) async =>
      full ? throw Exception('no space') : await super.write(data);

  @override
  Future<String?> setAside(DataCopy copy, String name) async {
    await super.setAside(copy, name);
    return '/storage/emulated/0/Documents/Mufradat/$name.json';
  }

  @override
  Future<String?> backupLocation() async => path;

  @override
  Future<BackupResult?> writeBackup(String data) async {
    if (broken) throw Exception('no space');
    return BackupResult(path: path, savedAt: shotNow.subtract(const Duration(minutes: 2)));
  }
}

Future<(QuranRepo, UserStore, _PhoneStorage)> _load(WidgetTester tester) async {
  final env = await ShotEnv.load(tester);
  // The bundle keeps each asset's future, which only completes in the test
  // that asked first.
  rootBundle.clear();
  final storage = _PhoneStorage();
  late UserStore store;
  await tester.runAsync(() async {
    store = await UserStore.open(
      repo: env.repo,
      storage: storage,
      clock: () => shotNow,
      autosave: false,
    );
    store.importJson(env.store.exportJson(), merge: false);
    await store.backupNow();
  });
  return (env.repo, store, storage);
}

Widget _screen(
  QuranRepo repo,
  UserStore store, {
  Brightness brightness = Brightness.light,
  Future<PickedBackup?> Function()? pick,
}) => AppFrame(
  repo: repo,
  store: store,
  brightness: brightness,
  child: SettingsScreen(pick: pick ?? pickBackup, clock: () => shotNow),
);

/// The status bar and gesture strip of the mockups.
void _phoneInsets(WidgetTester tester) {
  tester.view.padding = const FakeViewPadding(top: 64, bottom: 40);
  tester.view.viewPadding = const FakeViewPadding(top: 64, bottom: 40);
}

void main() {
  for (final (name, size, brightness) in [
    ('settings-phone', ShotSize.phone, Brightness.light),
    ('settings-phone-dark', ShotSize.phone, Brightness.dark),
    ('settings-tablet', ShotSize.tablet, Brightness.light),
    ('settings-tablet-dark', ShotSize.tablet, Brightness.dark),
    ('settings-landscape', ShotSize.tabletLandscape, Brightness.light),
    ('settings-desktop', ShotSize.desktop, Brightness.light),
    ('settings-desktop-dark', ShotSize.desktop, Brightness.dark),
  ]) {
    shotTest(name, (tester) async {
      final (repo, store, _) = await _load(tester);
      await pumpShot(tester, _screen(repo, store, brightness: brightness), size);
      await snap(tester, name);
    });
  }

  // With the navigation, to lay over the mockups.
  for (final (name, size, theme) in [
    ('settings-shell-phone', ShotSize.phone, AppTheme.system),
    ('settings-shell-phone-dark', ShotSize.phone, AppTheme.dark),
    ('settings-shell-tablet', ShotSize.tablet, AppTheme.system),
  ]) {
    shotTest(name, (tester) async {
      final (repo, store, _) = await _load(tester);
      store.updateSettings((s) => s.copyWith(theme: theme));
      if (size == ShotSize.phone) _phoneInsets(tester);
      await pumpShot(tester, MufradatApp(repo: repo, store: store), size);
      await tester.tap(find.text('Settings').last);
      await settle(tester);
      await snap(tester, name);
      if (size == ShotSize.phone) {
        await tester.drag(find.byType(SettingsScreen), const Offset(0, -600));
        await settle(tester);
        await snap(tester, '$name-end');
      }
    });
  }

  for (final (suffix, brightness) in [('', Brightness.light), ('-dark', Brightness.dark)]) {
    shotTest('import dialogs and confirmation$suffix', (tester) async {
      final (repo, store, _) = await _load(tester);
      final words = jsonDecode(store.exportJson()) as Map<String, dynamic>;
      final picked = PickedBackup(jsonEncode(words), 214);
      await pumpShot(
        tester,
        _screen(repo, store, brightness: brightness, pick: () async => picked),
        ShotSize.phone,
      );
      await tester.tap(find.text('Import'));
      await settle(tester);
      await snap(tester, 'settings-import-dialog$suffix');
      await tester.tap(find.text('Replace everything instead'));
      await settle(tester);
      await snap(tester, 'settings-replace-dialog$suffix');
      await tester.runAsync(() => tester.tap(find.text('Replace')));
      await settle(tester);
      await snap(tester, 'settings-imported$suffix');
      await tester.pump(const Duration(seconds: 7));
      await tester.pump();
    });

    shotTest('backup error$suffix', (tester) async {
      final (repo, store, storage) = await _load(tester);
      storage.broken = true;
      await tester.runAsync(store.backupNow);
      await pumpShot(tester, _screen(repo, store, brightness: brightness), ShotSize.phone);
      await snap(tester, 'settings-backup-error$suffix');
    });

    shotTest('a save that failed$suffix', (tester) async {
      final (repo, store, storage) = await _load(tester);
      storage.full = true;
      store.collect(repo.lemmas.first);
      await tester.runAsync(store.flush);
      await pumpShot(tester, _screen(repo, store, brightness: brightness), ShotSize.phone);
      await snap(tester, 'settings-save-failed$suffix');
    });

    shotTest('words restored after damage$suffix', (tester) async {
      final (repo, before, _) = await _load(tester);
      final good = before.exportJson();
      Future<void> shot(String name, _PhoneStorage storage) async {
        late UserStore store;
        await tester.runAsync(() async {
          store = await UserStore.open(
            repo: repo,
            storage: storage,
            clock: () => shotNow,
            autosave: false,
          );
        });
        await pumpShot(
          tester,
          KeyedSubtree(key: ValueKey(name), child: _screen(repo, store, brightness: brightness)),
          ShotSize.phone,
        );
        await snap(tester, 'settings-$name$suffix');
      }

      final cut = good.substring(0, 200);
      await shot('restored', _PhoneStorage()..data = cut..previous = good);
      await shot('unreadable', _PhoneStorage()..data = cut);
      final doc = jsonDecode(good) as Map<String, dynamic>;
      final words = doc['words'] as Map<String, dynamic>;
      for (final key in words.keys.take(2).toList()) {
        words[key] = 'broken';
      }
      await shot('records', _PhoneStorage()..data = jsonEncode(doc));
    });

    shotTest('licences$suffix', (tester) async {
      final (repo, store, _) = await _load(tester);
      await pumpShot(tester, _screen(repo, store, brightness: brightness), ShotSize.phone);
      await tester.scrollUntilVisible(
        find.text('Text, fonts and licences'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Text, fonts and licences'));
      await settle(tester);
      await snap(tester, 'settings-licences$suffix');
      await tester.drag(find.byType(ListView), const Offset(0, -520));
      await settle(tester);
      await snap(tester, 'settings-licences-scrolled$suffix');
    });
  }

  shotTest('licences on a tablet', (tester) async {
    final (repo, store, _) = await _load(tester);
    await pumpShot(tester, _screen(repo, store), ShotSize.tablet);
    await tester.tap(find.text('Text, fonts and licences'));
    await settle(tester);
    await snap(tester, 'settings-licences-tablet');
  });

  shotTest('licences on a desktop', (tester) async {
    final (repo, store, _) = await _load(tester);
    await pumpShot(tester, _screen(repo, store), ShotSize.desktop);
    await tester.tap(find.text('Text, fonts and licences'));
    await settle(tester);
    await snap(tester, 'settings-licences-desktop');
  });

  shotTest('largest sizes on a narrow phone', (tester) async {
    final (repo, store, _) = await _load(tester);
    store.updateSettings((s) => s.copyWith(arabicScale: 1.6));
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpShot(tester, _screen(repo, store), ShotSize.phone);
    tester.view.physicalSize = const Size(320, 1400) * 2;
    await settle(tester);
    await snap(tester, 'settings-large-narrow');
  });
}
