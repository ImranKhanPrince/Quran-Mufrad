import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/app.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/features/library/library_screen.dart';
import 'package:mufradat/features/reader/reader_screen.dart';
import 'package:mufradat/ui/shell/shell.dart';

import '../support/shots.dart';

/// A phone that has a backup of its own beside the one of an earlier install.
class _Phone extends MemoryStorage {
  static const _folder = '/storage/emulated/0/Documents/Mufradat';

  @override
  Future<String?> backupLocation() async => '$_folder/mufradat-backup-2.json';

  @override
  Future<BackupResult?> writeBackup(String data) async =>
      BackupResult(path: (await backupLocation())!, savedAt: DateTime.now());

  @override
  Future<String?> setAside(DataCopy copy, String name) async {
    await super.setAside(copy, name);
    return '$_folder/$name.json';
  }
}

/// What the app says after a new install, after damage and when a save fails,
/// in the real app.
void main() {
  for (final (name, shot, size) in [
    ('phone-360', ShotSize.phone, const Size(360, 780)),
    ('phone-390', ShotSize.phone, ShotSize.phone.size),
    ('phone-448', ShotSize.phone, const Size(448, 998)),
    ('tablet', ShotSize.tablet, ShotSize.tablet.size),
    ('landscape', ShotSize.tabletLandscape, ShotSize.tabletLandscape.size),
    ('desktop', ShotSize.desktop, ShotSize.desktop.size),
  ]) {
    for (final dark in [false, true]) {
      final suffix = '$name${dark ? '-dark' : ''}';

      Future<void> open(WidgetTester tester, QuranRepo repo, UserStore store) async {
        store.updateSettings((s) => s.copyWith(theme: dark ? AppTheme.dark : AppTheme.light));
        await pumpShot(tester, MufradatApp(repo: repo, store: store), shot);
        tester.view.physicalSize = size * shot.pixelRatio;
        await settle(tester);
      }

      Future<void> tap(WidgetTester tester, String text) async {
        await tester.tap(find.text(text).hitTestable().last);
        await settle(tester);
      }

      shotTest('nothing collected $suffix', (tester) async {
        final env = await ShotEnv.load(tester, empty: true);
        await open(tester, env.repo, env.store);
        await tap(tester, 'Revise');
        await snap(tester, 'restore-revise-$suffix');
        await tap(tester, 'Import your words in Settings.');
        await snap(tester, 'restore-settings-$suffix');
      });

      shotTest('other backups $suffix', (tester) async {
        // These stores start in the font a new install has.
        final env = await ShotEnv.load(tester, font: ArabicFont.madinah);
        const folder = '/storage/emulated/0/Documents/Mufradat';
        // What Settings says of a backup it cannot use, with words and without.
        for (final (what, data) in [
          ('words', env.store.exportJson()),
          ('empty', null),
          ('note', '{"app":"mufradat","words":{},"rootNotes":{"أمن":"safety"}}'),
        ]) {
          final storage = _Phone()..data = data;
          if (what != 'note') storage.earlier = '$folder/mufradat-backup.json';
          late UserStore store;
          await tester.runAsync(() async {
            store = await UserStore.open(
              repo: env.repo,
              storage: storage,
              clock: () => shotNow,
              autosave: false,
            );
            await store.flush();
          });
          await tester.pumpWidget(const SizedBox());
          await open(tester, env.repo, store);
          await tap(tester, 'Settings');
          await snap(tester, 'restore-earlier-$what-$suffix');
        }

        // A newer backup of unknown origin.
        final before = await tester.runAsync(
          () => UserStore.open(
            repo: env.repo,
            storage: MemoryStorage(),
            clock: () => shotNow.subtract(const Duration(days: 1)),
            autosave: false,
          ),
        );
        env.repo.lemmas.take(5).forEach(before!.collect);
        final storage = _Phone()
          ..data = before.exportJson()
          ..backup = env.store.exportJson();
        late UserStore store;
        await tester.runAsync(() async {
          store = await UserStore.open(
            repo: env.repo,
            storage: storage,
            clock: () => shotNow,
            autosave: false,
          );
          store.collect(env.repo.lemmas[50]);
          await store.flush();
        });
        await tester.pumpWidget(const SizedBox());
        await open(tester, env.repo, store);
        await snap(tester, 'restore-newer-read-$suffix');
        await tap(tester, 'Details');
        await snap(tester, 'restore-newer-settings-$suffix');

        // One that cannot be read.
        final broken = _Phone()
          ..data = env.store.exportJson()
          ..backup = 'nonsense';
        await tester.runAsync(() async {
          store = await UserStore.open(
            repo: env.repo,
            storage: broken,
            clock: () => shotNow,
            autosave: false,
          );
          await store.flush();
        });
        await tester.pumpWidget(const SizedBox());
        await open(tester, env.repo, store);
        await snap(tester, 'restore-unread-read-$suffix');
        await tap(tester, 'Details');
        await snap(tester, 'restore-unread-settings-$suffix');
      });

      shotTest('restored words $suffix', (tester) async {
        final env = await ShotEnv.load(tester);
        final good = env.store.exportJson();
        final storage = MemoryStorage()
          ..data = good.substring(0, 60)
          ..previous = good;
        late UserStore store;
        await tester.runAsync(() async {
          store = await UserStore.open(
            repo: env.repo,
            storage: storage,
            clock: () => shotNow,
            autosave: false,
          );
        });
        await open(tester, env.repo, store);
        await snap(tester, 'restore-message-read-$suffix');
        // The end of every page comes clear of the message.
        final nav = AppNav.of(tester.element(find.byType(ReaderScreen)));
        Future<void> end(String page) async {
          final lists = find
              .byWidgetPredicate((w) => w is Scrollable && w.axis == Axis.vertical)
              .hitTestable();
          for (var i = 0; i < 6; i++) {
            for (final list in tester.stateList<ScrollableState>(lists)) {
              list.position.jumpTo(list.position.maxScrollExtent);
            }
            await settle(tester);
          }
          await snap(tester, 'restore-message-$page-$suffix');
        }

        await end('read-end');
        await tap(tester, 'Library');
        for (var i = 0; i < 24; i++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
        }
        await settle(tester);
        await snap(tester, 'restore-message-tab-$suffix');
        await end('library');
        AppNav.of(tester.element(find.byType(LibraryScreen)))
          ..openOccurrences(env.repo.lemmaByKey('آمَنَ|أمن')!)
          ..openRoot(env.repo.rootByLetters('قول')!);
        await settle(tester);
        await end('root');
        nav.go(AppTab.dictionary);
        await settle(tester);
        await end('dictionary');
        await tap(tester, 'Revise');
        await snap(tester, 'restore-message-revise-$suffix');
        await tap(tester, 'Details');
        await snap(tester, 'restore-message-settings-$suffix');
      });
    }
  }
}
