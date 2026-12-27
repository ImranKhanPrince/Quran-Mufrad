import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/features/settings/backup_section.dart';
import 'package:mufradat/features/settings/licences_page.dart';
import 'package:mufradat/features/settings/settings_screen.dart';
import 'package:mufradat/ui/shell/shell.dart';
import 'package:mufradat/ui/widgets/widgets.dart';

import 'support/shots.dart';

/// Memory storage that can lose its backup file or have none, like the web.
class _Storage extends MemoryStorage {
  _Storage({this.web = false});

  final bool web;
  bool broken = false;
  bool full = false;

  /// The backup is not written before this completes.
  Completer<void>? answer;

  @override
  Future<void> write(String data) async =>
      full ? throw Exception('no space') : await super.write(data);

  @override
  Future<String?> backupLocation() async => web ? null : '/storage/emulated/0/Documents/a.json';

  @override
  Future<BackupResult?> writeBackup(String data) async {
    if (broken) throw Exception('no space');
    if (answer != null) await answer!.future;
    return web ? null : BackupResult(path: (await backupLocation())!, savedAt: DateTime(2026));
  }
}

late QuranRepo _repo;

/// A store holding the first words of 1:2, as many as [words].
Future<UserStore> _store(WidgetTester tester, {int words = 1, _Storage? storage}) async {
  final env = await ShotEnv.load(tester, empty: true);
  _repo = env.repo;
  late UserStore store;
  await tester.runAsync(() async {
    store = await UserStore.open(repo: _repo, storage: storage ?? _Storage(), autosave: false);
    for (var w = 1; w <= words; w++) {
      store.collect(_repo.lemmaOf(await _repo.wordAt(WordLoc(1, 2, w)))!);
    }
  });
  return store;
}

/// A backup of [words] words, as the picker would hand it over.
Future<PickedBackup> _backup(WidgetTester tester, {int words = 2}) async {
  final text = (await _store(tester, words: words)).exportJson();
  return PickedBackup(text, UserStore.inspectBackup(text));
}

Future<RecordingAppNav> _pump(
  WidgetTester tester,
  UserStore store, {
  BackupPicker? pick,
  BackupExporter? export,
  DateTime Function()? clock,
}) async {
  final nav = RecordingAppNav();
  await pumpShot(
    tester,
    AppFrame(
      repo: _repo,
      store: store,
      nav: nav,
      child: SettingsScreen(
        pick: pick ?? () async => null,
        export: export ?? (_, {shareOrigin}) async => true,
        clock: clock ?? () => DateTime(2026),
      ),
    ),
    ShotSize.phone,
  );
  return nav;
}

Future<void> _tap(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text).last);
  await tester.pump();
  await tester.tap(find.text(text).last);
  await settle(tester);
}

/// Lets the undo bar's timer run out.
Future<void> _dismissBar(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 7));
  await tester.pump();
}

void main() {
  test('the time since the backup', () {
    final now = DateTime(2026, 12, 26, 12);
    String after(Duration age) => savedAgo(now.subtract(age), now);
    expect(after(Duration.zero), 'Saved just now');
    expect(after(const Duration(seconds: 59)), 'Saved just now');
    expect(after(const Duration(minutes: 1)), 'Saved 1 minute ago');
    expect(after(const Duration(minutes: 59)), 'Saved 59 minutes ago');
    expect(after(const Duration(hours: 1)), 'Saved 1 hour ago');
    expect(after(const Duration(hours: 23)), 'Saved 23 hours ago');
    expect(after(const Duration(days: 1)), 'Saved 1 day ago');
    expect(after(const Duration(days: 3)), 'Saved 3 days ago');
    expect(after(const Duration(minutes: -5)), 'Saved just now');
  });

  test('the path starts below the shared storage', () {
    expect(displayPath('/storage/emulated/0/Documents/M/b.json'), 'Documents/M/b.json');
    expect(displayPath('/data/user/0/app/b.json'), '/data/user/0/app/b.json');
  });

  test('licence lines are joined into paragraphs', () {
    expect(licenceParagraphs('one\ntwo\n\n----\nPREAMBLE\nthree\n'), [
      'one two',
      'PREAMBLE',
      'three',
    ]);
  });

  testWidgets('each switch writes its setting', (tester) async {
    final store = await _store(tester);
    await _pump(tester, store);
    final switches = <String, bool Function(Settings)>{
      'Collect on tap': (s) => s.collectOnTap,
      'Translation': (s) => s.showTranslation,
      'Gloss under each word': (s) => s.showGloss,
      'Guess first': (s) => s.selfTest,
    };
    for (final MapEntry(key: title, value: read) in switches.entries) {
      final before = read(store.settings.value);
      await _tap(tester, title);
      expect(read(store.settings.value), !before, reason: title);
      await _tap(tester, title);
      expect(read(store.settings.value), before, reason: title);
    }
  });

  testWidgets('theme and Arabic size', (tester) async {
    final store = await _store(tester);
    await _pump(tester, store);
    for (final (label, theme) in [
      ('Dark', AppTheme.dark),
      ('Light', AppTheme.light),
      ('System', AppTheme.system),
    ]) {
      await _tap(tester, label);
      expect(store.settings.value.theme, theme);
    }

    await tester.ensureVisible(find.byType(AppSlider));
    await tester.pump();
    final slider = tester.getRect(find.byType(AppSlider));
    await tester.tapAt(Offset(slider.right - 1, slider.center.dy));
    await settle(tester);
    expect(store.settings.value.arabicScale, 1.6);
    expect(find.text('160%'), findsOneWidget);
    await tester.tapAt(Offset(slider.left + 1, slider.center.dy));
    await settle(tester);
    expect(store.settings.value.arabicScale, 0.8);
  });

  testWidgets('the saved line keeps time', (tester) async {
    final store = await _store(tester);
    await tester.runAsync(store.backupNow);
    var now = DateTime(2026);
    await _pump(tester, store, clock: () => now);
    expect(find.text('Saved just now'), findsOneWidget);
    expect(find.text('Documents/a.json'), findsOneWidget);
    now = DateTime(2026, 1, 1, 0, 2);
    await tester.pump(const Duration(seconds: 15));
    expect(find.text('Saved 2 minutes ago'), findsOneWidget);
  });

  testWidgets('a failed backup can be tried again', (tester) async {
    final storage = _Storage()..broken = true;
    final store = await _store(tester, storage: storage);
    await tester.runAsync(store.backupNow);
    await _pump(tester, store);
    expect(find.text('The last backup did not work'), findsOneWidget);
    expect(find.text('Documents/a.json'), findsNothing);
    storage.broken = false;
    await _tap(tester, 'Try again');
    expect(find.text('The last backup did not work'), findsNothing);
    expect(find.text('Saved just now'), findsOneWidget);
  });

  testWidgets('changes that could not be saved are told, and saved again', (tester) async {
    for (final (web, reason) in [
      (false, 'The storage of this phone may be full.'),
      (true, 'The browser does not allow it, or its storage is full.'),
    ]) {
      final storage = _Storage(web: web)..full = true;
      final store = await _store(tester, storage: storage);
      await tester.runAsync(store.flush);
      await _pump(tester, store);
      expect(find.text('Your last changes could not be saved'), findsOneWidget);
      expect(find.textContaining(reason), findsOneWidget);
      expect(find.textContaining('Saved'), findsNothing);
      storage.full = false;
      await _tap(tester, 'Try again');
      expect(storage.data, isNotNull);
      expect(find.text('Your last changes could not be saved'), findsNothing);
      expect(find.textContaining('Saved'), findsOneWidget);
    }
  });

  testWidgets('a restored save is told until he has read it', (tester) async {
    final good = (await _store(tester, words: 2)).exportJson();
    final storage = _Storage()
      ..data = good.substring(0, 60)
      ..previous = good;
    final store = await _store(tester, words: 0, storage: storage);
    await _pump(tester, store);
    expect(store.collectedCount, 2);
    expect(find.text('Your words were restored'), findsOneWidget);
    expect(find.textContaining('The damaged file is kept as mufradat-damaged-'), findsOneWidget);
    await _tap(tester, 'OK');
    expect(find.text('Your words were restored'), findsNothing);
    expect(store.notice.value, isNull);
  });

  test('what the user is told about damage', () {
    ({String title, String text}) tell(DataCopy? from, [int records = 0]) =>
        recoveryText(RecoveryNotice(from: from, records: records));
    expect(tell(DataCopy.previous), (
      title: 'Your words were restored',
      text:
          'The app could not open the last save, so it opened the one before it. '
          'Your last changes may be missing.',
    ));
    expect(tell(DataCopy.backup), (
      title: 'Your words were restored from the backup',
      text:
          'The app could not open the last save, so it opened the backup. '
          'Your last changes may be missing.',
    ));
    expect(tell(DataCopy.backup, 1).text, contains('1 record could not be read. It stays'));
    expect(tell(DataCopy.primary, 2).text, startsWith('2 records could not be read. They stay'));
    expect(tell(DataCopy.primary, 2).text, contains('A copy you exported earlier may still'));
    final kept = const RecoveryNotice(from: DataCopy.primary, records: 2).withBackupAt('kept.json');
    expect(recoveryText(kept).text, contains('The backup from before may still have what is'));
    expect(tell(DataCopy.primary), (
      title: 'The backup has changes that are not here',
      text:
          'To add them, tap Import and pick this file. '
          'If you have imported it before, tap OK: words you removed since would come back.',
    ));
    for (final (from, text) in [
      (
        DataCopy.primary,
        'Your words here are safe, and a new backup takes its place. If something is missing, '
            'try Import with the old file.',
      ),
      (
        null,
        'The app started without it. If words are missing, use Import with a copy you exported.',
      ),
    ]) {
      expect(recoveryText(RecoveryNotice(from: from, backupUnread: true)), (
        title: 'The backup could not be read',
        text: text,
      ));
    }
    expect(tell(null), (
      title: 'Your saved words could not be read',
      text:
          'The app started without them. To bring them back, use Import with a copy you exported.',
    ));
    // The backup beside them may be the only file that has them.
    for (final (unread, start) in [
      (false, 'The app started without them. To bring them back, '),
      (true, 'The app started without it. If words are missing, '),
    ]) {
      final kept = RecoveryNotice(from: null, backupUnread: unread).withBackupAt('kept.json');
      expect(
        recoveryText(kept).text,
        '${start}try Import with the old backup, or with a copy you exported.',
      );
    }
  });

  test('what the user is told of words that were listed twice', () {
    ({String title, String text}) tell(int merged, [String? copy = 'a.json']) => recoveryText(
      RecoveryNotice(from: DataCopy.primary, merged: merged, mergedCopy: copy),
    );
    expect(tell(1), (
      title: 'A word listed more than once is now one',
      text:
          '1 word was in the dictionary more than once and is one word now. '
          'Its marks and notes were put together.',
    ));
    expect(tell(3), (
      title: 'Words listed more than once are now one',
      text:
          '3 words were in the dictionary more than once and are now one each. '
          'Their marks and notes were put together.',
    ));
    for (final merged in [1, 3]) {
      expect(
        tell(merged, null).text,
        endsWith(' put together. A copy of your words from before could not be kept.'),
      );
    }
  });

  testWidgets('words that were listed twice are told, with where the old file is, until OK', (
    tester,
  ) async {
    final twice = jsonEncode({
      'app': 'mufradat',
      'schema': 1,
      'savedAt': 1000,
      'words': {
        for (final key in ['أَغْنَتْ|غني', 'أَغْنَى|غني']) key: {'s': 'l', 'src': <int>[]},
      },
    });
    final storage = _Storage()..data = twice;
    final store = await _store(tester, words: 0, storage: storage);
    await _pump(tester, store);
    expect(store.collectedCount, 1);
    expect(find.text('A word listed more than once is now one'), findsOneWidget);
    expect(
      find.textContaining('Your words from before are kept as mufradat-before-merging-'),
      findsOneWidget,
    );
    expect(storage.kept.values, [twice]);
    await _tap(tester, 'OK');
    expect(find.text('A word listed more than once is now one'), findsNothing);
    expect(find.textContaining('kept as'), findsNothing);
    expect(store.notice.value, isNull);
  });

  testWidgets('from 600 wide the column is centred, and the licences line up', (tester) async {
    // The bundle keeps each asset's future, which only completes in the test
    // that asked first.
    addTearDown(rootBundle.clear);
    final store = await _store(tester);
    await _pump(tester, store);
    expect(tester.getTopLeft(find.text('Settings')), const Offset(20, 10));
    for (final size in [ShotSize.tablet, ShotSize.desktop]) {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size.size;
      await settle(tester);
      final left = (size.size.width - 560) / 2;
      expect(tester.getTopLeft(find.text('Settings')), Offset(left, 20));
      await _tap(tester, 'Text, fonts and licences');
      expect(tester.getTopLeft(find.text('Text, fonts and licences').last).dx, left);
      expect(tester.getTopLeft(find.text('Text')).dx, left);
      await _tap(tester, 'Settings');
    }
  });

  testWidgets('with nothing collected it points to Import, until there are words', (tester) async {
    for (final (web, way) in [
      (
        false,
        'Used Iqra before? Tap Import and pick the newest mufradat-backup file. '
            'It is usually in Documents/Mufradat.',
      ),
      (true, 'Used Iqra before? Tap Import and pick the file you exported.'),
    ]) {
      final picked = await _backup(tester, words: 2);
      final store = await _store(tester, words: 0, storage: _Storage(web: web));
      await _pump(tester, store, pick: () async => picked);
      expect(find.text('Nothing to save yet'), findsOneWidget);
      expect(find.text('Words you collect are saved by themselves.'), findsOneWidget);
      expect(find.text(way), findsOneWidget);
      expect(find.textContaining('Saved'), findsNothing);
      expect(find.textContaining('.json'), findsNothing);
      await _tap(tester, 'Import');
      await _tap(tester, 'Import');
      expect(store.collectedCount, 2);
      expect(find.text('Nothing to save yet'), findsNothing);
      expect(find.textContaining('Used Iqra'), findsNothing);
      expect(find.textContaining('Saved'), findsOneWidget);
      await _dismissBar(tester);
    }
  });

  testWidgets('it explains Import until a word is collected, whatever else there is', (
    tester,
  ) async {
    const way = 'Used Iqra before? Tap Import and pick';
    for (final (what, rest) in [
      ('a note', '"words":{},"rootNotes":{"أمن":"safety"}'),
      ('a word this version does not know', '"words":{"لا|ءءء":{}}'),
      ('a damaged record', '"words":{"كِتاب|كتب":"broken"}'),
    ]) {
      final storage = _Storage()..data = '{"app":"mufradat",$rest}';
      final store = await _store(tester, words: 0, storage: storage);
      await _pump(tester, store);
      expect(store.isEmpty, isFalse, reason: what);
      expect(find.text('Saved'), findsOneWidget, reason: what);
      expect(find.textContaining(way), findsOneWidget, reason: what);
      store.collect(_repo.lemmas.first);
      await settle(tester);
      expect(find.textContaining(way), findsNothing, reason: what);
    }
  });

  testWidgets('a backup of an earlier install is told until OK or an import', (tester) async {
    const title = 'There is a backup from an earlier install';
    final picked = await _backup(tester, words: 2);
    for (final words in [0, 1]) {
      for (final import in [false, true]) {
        final storage = _Storage()
          ..earlier = '/storage/emulated/0/Documents/Mufradat/mufradat-backup.json';
        final store = await _store(tester, words: words, storage: storage);
        await _pump(tester, store, pick: () async => picked);
        expect(find.text(title), findsNothing, reason: 'the start does not look for it');
        await tester.runAsync(store.flush);
        await settle(tester);
        expect(find.text(title), findsOneWidget);
        expect(find.text('Documents/Mufradat/mufradat-backup.json'), findsOneWidget);
        expect(
          find.text(
            'The app cannot open it by itself. To add its words, tap Import and pick this file. '
            'If you have imported it before, tap OK: words you removed since would come back.',
          ),
          findsOneWidget,
        );
        expect(find.textContaining('Used Iqra before?'), findsNothing, reason: 'said already');
        if (import) {
          await _tap(tester, 'Import');
          await _tap(tester, 'Import');
          await _dismissBar(tester);
        } else {
          await _tap(tester, 'OK');
        }
        expect(find.text(title), findsNothing);
        await tester.runAsync(store.flush);
        expect(storage.settings, contains('earlierDone'));
      }
    }
  });

  testWidgets('a backup that cannot be read is told, with where it is kept', (tester) async {
    final storage = _Storage()
      ..data = (await _backup(tester)).text
      ..backup = 'nonsense';
    final store = await _store(tester, words: 0, storage: storage);
    await _pump(tester, store);
    expect(find.text('The backup could not be read'), findsNothing);
    await tester.runAsync(store.flush);
    await settle(tester);
    expect(find.text('The backup could not be read'), findsOneWidget);
    expect(find.textContaining('The backup is kept as mufradat-backup-'), findsOneWidget);
    await _tap(tester, 'OK');
    expect(find.text('The backup could not be read'), findsNothing);
    expect(storage.kept.values, ['nonsense']);
  });

  testWidgets('a backup folder that does not answer is told', (tester) async {
    final storage = _Storage()..answer = Completer();
    final store = await _store(tester, storage: storage);
    await _pump(tester, store);
    unawaited(store.flush());
    await tester.pump(const Duration(seconds: 9));
    expect(find.text('Saved'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await settle(tester);
    expect(find.text('The last backup did not work'), findsOneWidget);
    expect(
      find.text('The backup folder does not answer. Use Export to save a copy.'),
      findsOneWidget,
    );
    expect(storage.data, isNotNull, reason: 'the words do not wait for it');
    await _tap(tester, 'Try again');
    expect(find.text('The last backup did not work'), findsOneWidget);
    storage.answer!.complete();
    await tester.pump(const Duration(seconds: 5));
    await settle(tester);
    expect(find.text('Saved just now'), findsOneWidget);
  });

  testWidgets('the path is shown only while a backup is there', (tester) async {
    final storage = _Storage()..broken = true;
    final store = await _store(tester, storage: storage);
    await _pump(tester, store);
    await tester.runAsync(store.flush);
    await settle(tester);
    expect(find.text('The last backup did not work'), findsOneWidget);
    expect(find.text('Documents/a.json'), findsNothing);
    // The next start knows nothing of the failure, but sees that none is there.
    final next = await _store(tester, words: 0, storage: storage);
    await _pump(tester, next);
    expect(find.text('Saved'), findsOneWidget);
    expect(find.text('Documents/a.json'), findsNothing);
    storage.broken = false;
    await tester.runAsync(next.flush);
    await settle(tester);
    expect(find.text('Documents/a.json'), findsOneWidget);
  });

  testWidgets('an import answers the notice that nothing could be read', (tester) async {
    final picked = await _backup(tester, words: 2);
    final storage = _Storage()..data = '{"app":"mufr';
    final store = await _store(tester, words: 0, storage: storage);
    await _pump(tester, store, pick: () async => picked);
    expect(find.text('Your saved words could not be read'), findsOneWidget);
    await _tap(tester, 'Import');
    await _tap(tester, 'Import');
    expect(find.text('Your saved words could not be read'), findsNothing);
    await _dismissBar(tester);
  });

  testWidgets('a note is something to save, and a failed save is still told', (tester) async {
    final storage = _Storage();
    final store = await _store(tester, words: 0, storage: storage);
    await _pump(tester, store);
    expect(store.isEmpty, isTrue);
    store.setRootNote(_repo.rootByLetters('أمن')!, 'safety');
    await settle(tester);
    expect(store.isEmpty, isFalse);
    expect(find.text('Nothing to save yet'), findsNothing);
    store.setRootNote(_repo.rootByLetters('أمن')!, '');
    store.setFamilyNote(4, 'to cause');
    expect(store.isEmpty, isFalse);
    store.setFamilyNote(4, '');
    await settle(tester);
    expect(find.text('Nothing to save yet'), findsOneWidget);
    storage.full = true;
    await tester.runAsync(store.flush);
    await settle(tester);
    expect(find.text('Your last changes could not be saved'), findsOneWidget);
    expect(find.text('Nothing to save yet'), findsNothing);
  });

  testWidgets('coming to Settings with something to tell starts at the top', (tester) async {
    final storage = _Storage();
    final store = await _store(tester, storage: storage);
    final nav = await _pump(tester, store);
    final position = tester.state<ScrollableState>(find.byType(Scrollable).first).position;
    void leaveAndReturn() {
      position.jumpTo(100);
      nav.go(AppTab.read);
      nav.go(AppTab.settings);
    }

    leaveAndReturn();
    expect(position.pixels, 100, reason: 'nothing to tell');
    storage.full = true;
    await tester.runAsync(store.flush);
    leaveAndReturn();
    expect(position.pixels, 0);
  });

  testWidgets('in a browser there is no path', (tester) async {
    final store = await _store(tester, storage: _Storage(web: true));
    await _pump(tester, store);
    expect(find.text('Saved in this browser'), findsOneWidget);
    expect(find.text('Export a copy to keep it safe'), findsOneWidget);
    expect(find.textContaining('.json'), findsNothing);
  });

  testWidgets('export, and an export that fails', (tester) async {
    final store = await _store(tester);
    var calls = 0;
    await _pump(
      tester,
      store,
      export: (_, {shareOrigin}) async {
        expect(shareOrigin, isNotNull);
        if (++calls > 1) throw Exception('no share sheet');
        return true;
      },
    );
    await _tap(tester, 'Export a copy');
    expect(find.text('OK'), findsNothing);
    await _tap(tester, 'Export a copy');
    expect(find.text('The copy could not be exported.'), findsOneWidget);
    await _tap(tester, 'OK');
  });

  testWidgets('import merges after the dialog', (tester) async {
    final picked = await _backup(tester, words: 2);
    final store = await _store(tester);
    await _pump(tester, store, pick: () async => picked);
    await _tap(tester, 'Import');
    expect(find.text('Import 2 words?'), findsOneWidget);
    expect(
      find.text(
        'They are added to your words. Where both have a word, the newer one is kept. Where the '
        'notes differ, both are kept.',
      ),
      findsOneWidget,
    );
    expect(store.collectedCount, 1, reason: 'nothing is written before the answer');
    await _tap(tester, 'Import');
    expect(store.collectedCount, 2);
    expect(find.text('Imported 2 words'), findsOneWidget);
    await _dismissBar(tester);
  });

  testWidgets('cancelling writes nothing', (tester) async {
    final picked = await _backup(tester, words: 2);
    final store = await _store(tester);
    final before = store.entries.single.lemma;
    await _pump(tester, store, pick: () async => picked);
    await _tap(tester, 'Import');
    await _tap(tester, 'Cancel');
    await _tap(tester, 'Import');
    await _tap(tester, 'Replace everything instead');
    expect(find.text('The 1 word on this phone will be deleted.'), findsOneWidget);
    await _tap(tester, 'Cancel');
    expect(store.entries.single.lemma, before);
    expect(find.textContaining('Imported'), findsNothing);
  });

  testWidgets('replace deletes what was there', (tester) async {
    final picked = await _backup(tester, words: 1);
    final store = await _store(tester, words: 3);
    await _pump(tester, store, pick: () async => picked);
    await _tap(tester, 'Import');
    await _tap(tester, 'Replace everything instead');
    expect(find.text('Replace all your words?'), findsOneWidget);
    await _tap(tester, 'Replace');
    expect(store.collectedCount, 1);
    expect(find.text('Imported 1 word'), findsOneWidget);
    await _dismissBar(tester);
  });

  testWidgets('a cancelled picker shows nothing', (tester) async {
    final store = await _store(tester);
    await _pump(tester, store);
    await _tap(tester, 'Import');
    expect(find.text('OK'), findsNothing);
    expect(find.text('Cancel'), findsNothing);
  });

  testWidgets('a file that is not a backup', (tester) async {
    final store = await _store(tester);
    await _pump(tester, store, pick: () async => throw const FormatException('no'));
    await _tap(tester, 'Import');
    expect(find.text('This file is not an Iqra backup.'), findsOneWidget);
    await _tap(tester, 'OK');
    expect(store.collectedCount, 1);
  });

  testWidgets('a damaged record leaves the words as they were', (tester) async {
    final store = await _store(tester);
    final before = store.entries.single.lemma;
    const damaged = PickedBackup('{"app":"mufradat","words":{"x":1},"rootNotes":{"a":1}}', 1);
    await _pump(tester, store, pick: () async => damaged);
    await _tap(tester, 'Import');
    await _tap(tester, 'Replace everything instead');
    await _tap(tester, 'Replace');
    expect(find.text('This file is not an Iqra backup.'), findsOneWidget);
    await _tap(tester, 'OK');
    expect(store.entries.single.lemma, before);
  });

  testWidgets('the marks key', (tester) async {
    final store = await _store(tester);
    final nav = await _pump(tester, store);
    await _tap(tester, 'The marks');
    expect(nav.calls, ['showMarksKey']);
  });

  testWidgets('the licences page opens, closes and opens again', (tester) async {
    final store = await _store(tester);
    await _pump(tester, store);
    for (var visit = 1; visit <= 2; visit++) {
      await _tap(tester, 'Text, fonts and licences');
      expect(find.text('Saheeh International'), findsOneWidget);
      expect(
        find.textContaining('King Fahd Glorious Quran Printing Complex (KFGQPC)'),
        findsOneWidget,
        reason: 'visit $visit',
      );
      await _tap(tester, 'Settings');
      expect(find.byType(LicencesPage), findsNothing);
    }
  });
}
