import 'dart:async';
import 'dart:convert';

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/features/settings/backup_section.dart';
import 'package:mufradat/features/settings/settings_screen.dart';
import 'package:mufradat/l10n/l10n.dart';
import 'package:mufradat/ui/shell/shell.dart';

import 'support/bangla.dart';
import 'support/shots.dart';

/// The backup section, its messages and the import in Bangla, and the proof
/// that the English of every paragraph is what the old code joined from
/// pieces. Look at the pictures in `test/shots/out`.
void main() {
  group('the English is what it was', () {
    test('every notice after a damaged save', () {
      var cases = 0;
      for (final from in [...DataCopy.values, null]) {
        for (final unread in [false, true]) {
          for (final records in [0, 1, 2, 1234]) {
            for (final backupAt in [null, 'b.json']) {
              for (final merged in [0, 1, 2, 1234]) {
                for (final copy in [null, 'c.json']) {
                  final notice = RecoveryNotice(
                    from: from,
                    backupUnread: unread,
                    records: records,
                    backupAt: backupAt,
                    merged: merged,
                    mergedCopy: copy,
                  );
                  expect(
                    recoveryText(notice),
                    _before(notice),
                    reason: '${notice.toJson()} merged $merged',
                  );
                  cases++;
                }
              }
            }
          }
        }
      }
      expect(cases, 512);
    });

    test('the lines about files, the time, the import', () {
      final en = L10n.en.backup;
      expect(en.damagedFileKept('a.json'), 'The damaged file is kept as a.json');
      expect(en.backupKept('a.json'), 'The backup is kept as a.json');
      for (final web in [false, true]) {
        expect(
          en.wordsBeforeKept('a.json', inBrowser: web),
          'Your words from before are kept ${web ? 'in this browser ' : ''}as a.json',
        );
        expect(
          en.saveFailedText(inBrowser: web),
          '${!web ? 'The storage of this phone may be full.' : 'The browser does '
                    'not allow it, or its storage is full.'} '
          'Export a copy, or they are lost when the app closes.',
        );
        for (final here in [0, 1, 2, 1234]) {
          final place = !web ? 'on this phone' : 'in this browser';
          expect(
            en.replaceText(here, inBrowser: web),
            here == 0
                ? 'Your notes and settings $place will be replaced.'
                : 'The ${_counted(here, 'word')} $place will be deleted.',
          );
        }
      }
      for (final n in [0, 1, 2, 1234]) {
        expect(en.importTitle(n), 'Import ${_counted(n, 'word')}?');
        expect(en.imported(n), 'Imported ${_counted(n, 'word')}');
      }
      final now = DateTime(2026, 5, 5, 12);
      for (final minutes in [0, 1, 2, 59, 60, 61, 119, 120, 1439, 1440, 2880, 1440 * 400]) {
        final age = Duration(minutes: minutes, seconds: 5);
        expect(savedAgo(now.subtract(age), now), _savedAgoBefore(age));
      }
    });
  });

  test('every notice in Bangla has Bangla digits and no Latin letter', () {
    setAppLanguage(AppLanguage.bn);
    addTearDown(() => setAppLanguage(AppLanguage.en));
    for (final from in [...DataCopy.values, null]) {
      for (final (records, merged) in [(0, 0), (1, 0), (1234, 0), (0, 1), (0, 1234)]) {
        for (final backupAt in [null, 'b.json']) {
          final notice = RecoveryNotice(
            from: from,
            records: records,
            merged: merged,
            backupAt: backupAt,
          );
          final (:title, :text) = recoveryText(notice);
          expect('$title $text', isNot(matches(RegExp('[A-Za-z0-9]'))), reason: '$notice');
          if (merged == 1234 || (records == 1234 && from != null && merged == 0)) {
            expect(text, contains('১,২৩৪টি'));
          }
        }
      }
    }
    expect(savedAgo(DateTime(2026), DateTime(2026, 1, 1, 3)), '৩ ঘণ্টা আগে সেভ হয়েছে');
  });

  testWidgets('a standing backup message follows a change of language', (tester) async {
    final env = await ShotEnv.load(tester);
    rootBundle.clear();
    final store = await _open(tester, env, _Phone(_Backup.broken));
    await _pumpSettings(tester, env, store, ShotSize.phone);
    expect(find.text(L10n.en.backup.backupNotWritten), findsOneWidget);
    store.updateSettings((s) => s.copyWith(language: AppLanguage.bn));
    await dataIn(tester, env.repo, AppLanguage.bn);
    await settle(tester);
    expect(find.text(L10n.bn.backup.backupNotWritten), findsOneWidget);
    expect(find.text(L10n.bn.backup.backupFailedTitle), findsOneWidget);
  });

  // ------------------------------------------------------------ the pictures

  final sizes = [
    ('phone', ShotSize.phone, const Size(360, 1100), 1.3, Brightness.light),
    ('tablet', ShotSize.tablet, ShotSize.tablet.size, 1.0, Brightness.light),
    ('desktop-dark', ShotSize.desktop, ShotSize.desktop.size, 1.0, Brightness.dark),
  ];

  /// Each state of the section, with what the storage and the store are like.
  final states = <(String, _Backup, String?, bool)>[
    // name, backup, settings document, with words
    ('empty', _Backup.written, null, false),
    ('saved', _Backup.written, null, true),
    ('web', _Backup.web, null, false),
    ('error', _Backup.broken, null, true),
    ('app-folder', _Backup.appFolder, null, true),
  ];

  for (final (size, shot, view, scale, brightness) in sizes) {
    for (final (name, backup, _, words) in states) {
      shotTest('bn-backup-$name-$size', (tester) async {
        final env = await ShotEnv.load(tester, language: AppLanguage.bn);
        rootBundle.clear();
        final store = await _open(tester, env, _Phone(backup), words: words);
        await _pumpSettings(tester, env, store, shot, view, scale, brightness);
        _expectBangla(tester);
        await snap(tester, 'bn-backup-$name-$size');
      });
    }

    shotTest('bn-backup-slow-$size', (tester) async {
      final env = await ShotEnv.load(tester, language: AppLanguage.bn);
      rootBundle.clear();
      final phone = _Phone(_Backup.written);
      final store = await _open(tester, env, phone);
      await _pumpSettings(tester, env, store, shot, view, scale, brightness);
      // The folder stops answering.
      phone.mode = _Backup.slow;
      store.collect(env.repo.lemmas[40]);
      unawaited(store.backupNow());
      await tester.pump(const Duration(seconds: 11));
      await settle(tester);
      expect(find.text(L10n.bn.backup.backupFolderSlow), findsOneWidget);
      _expectBangla(tester);
      await snap(tester, 'bn-backup-slow-$size');
      phone.answer();
      await settle(tester);
    });

    shotTest('bn-backup-save-failed-$size', (tester) async {
      final env = await ShotEnv.load(tester, language: AppLanguage.bn);
      rootBundle.clear();
      final phone = _Phone(_Backup.written);
      final store = await _open(tester, env, phone);
      phone.full = true;
      store.collect(env.repo.lemmas[40]);
      await tester.runAsync(store.flush);
      await _pumpSettings(tester, env, store, shot, view, scale, brightness);
      expect(find.text(L10n.bn.backup.saveFailedTitle), findsOneWidget);
      _expectBangla(tester);
      await snap(tester, 'bn-backup-save-failed-$size');
    });

    shotTest('bn-backup-earlier-$size', (tester) async {
      final env = await ShotEnv.load(tester, language: AppLanguage.bn);
      rootBundle.clear();
      final phone = _Phone(_Backup.written)..earlier = '${_Phone.folder}/mufradat-backup.json';
      final store = await _open(tester, env, phone, words: false);
      await _pumpSettings(tester, env, store, shot, view, scale, brightness);
      expect(find.text(L10n.bn.backup.earlierBackupTitle), findsOneWidget);
      _expectBangla(tester);
      await snap(tester, 'bn-backup-earlier-$size');
    });
  }

  // Every kind of notice, on the smallest phone with the largest text, and
  // the longest ones wider.
  final notices = <String, Map<String, Object?>>{
    'backup-unread': _notice(DataCopy.primary, unread: true),
    'backup-has-more': _notice(DataCopy.primary, backupAt: true),
    'damaged': _notice(DataCopy.primary, records: 3, backupAt: true, keptAt: true),
    'damaged-one': _notice(DataCopy.primary, records: 1),
    'restored': _notice(DataCopy.previous, records: 1, keptAt: true),
    'restored-backup': _notice(DataCopy.backup, keptAt: true),
    'started-without-backup': _notice(null, unread: true, backupAt: true),
    'started-without-backup-none': _notice(null, unread: true),
    'started-without-words': _notice(null, backupAt: true, keptAt: true),
    'started-without-words-none': _notice(null),
  };
  for (final MapEntry(key: name, value: notice) in notices.entries) {
    shotTest('bn-backup-notice-$name', (tester) async {
      final env = await ShotEnv.load(tester, language: AppLanguage.bn);
      rootBundle.clear();
      final phone = _Phone(_Backup.written)..settings = _settings({'notice': notice});
      // A backup that cannot be read, as the notice says.
      if (notice['backupUnread'] == true) phone.backup = '{"app":"mufr';
      final store = await _open(tester, env, phone);
      expect(store.notice.value, isNotNull);
      await _pumpSettings(tester, env, store, ShotSize.phone, const Size(360, 1100), 1.3);
      _expectBangla(tester);
      await snap(tester, 'bn-backup-notice-$name');
    });
  }
  for (final (name, merged, kept) in [('merged-one', 1, true), ('merged-lost', 14, false)]) {
    shotTest('bn-backup-notice-$name', (tester) async {
      final env = await ShotEnv.load(tester, language: AppLanguage.bn);
      rootBundle.clear();
      final phone = _Phone(_Backup.written)
        ..settings = _settings({
          'merged': {'words': merged, 'of': 1, if (kept) 'kept': '${_Phone.folder}/before.json'},
        });
      final store = await _open(tester, env, phone);
      expect(store.notice.value?.merged, merged);
      await _pumpSettings(tester, env, store, ShotSize.phone, const Size(360, 1100), 1.3);
      _expectBangla(tester);
      await snap(tester, 'bn-backup-notice-$name');
    });
  }
  for (final (size, shot) in [('tablet', ShotSize.tablet), ('desktop', ShotSize.desktop)]) {
    shotTest('bn-backup-notice-damaged-$size', (tester) async {
      final env = await ShotEnv.load(tester, language: AppLanguage.bn);
      rootBundle.clear();
      final phone = _Phone(_Backup.written)..settings = _settings({'notice': notices['damaged']});
      final store = await _open(tester, env, phone);
      await _pumpSettings(tester, env, store, shot, shot.size, 1.0, Brightness.dark);
      _expectBangla(tester);
      await snap(tester, 'bn-backup-notice-damaged-$size-dark');
    });
  }

  // The dialogs of the import, and what is said after it.
  for (final (size, shot, view, scale, brightness) in [
    ('phone', ShotSize.phone, const Size(360, 780), 1.3, Brightness.light),
    ('phone-dark', ShotSize.phone, const Size(360, 780), 1.3, Brightness.dark),
    ('desktop', ShotSize.desktop, ShotSize.desktop.size, 1.0, Brightness.light),
  ]) {
    shotTest('bn-backup-import-$size', (tester) async {
      final env = await ShotEnv.load(tester, language: AppLanguage.bn);
      rootBundle.clear();
      final store = await _open(tester, env, _Phone(_Backup.written));
      final picked = PickedBackup(store.exportJson(), 1651);
      await _pumpSettings(tester, env, store, shot, view, scale, brightness, () async => picked);
      final bn = L10n.bn.backup;
      await tester.tap(find.text(bn.import));
      await settle(tester);
      _expectBangla(tester);
      await snap(tester, 'bn-backup-import-dialog-$size');
      await tester.tap(find.text(bn.replaceInstead));
      await settle(tester);
      expect(find.text(bn.replaceText(store.collectedCount, inBrowser: false)), findsOneWidget);
      _expectBangla(tester);
      await snap(tester, 'bn-backup-replace-dialog-$size');
      await tester.runAsync(() => tester.tap(find.text(bn.replace)));
      await settle(tester);
      expect(find.text(bn.imported(store.collectedCount)), findsOneWidget);
      _expectBangla(tester);
      await snap(tester, 'bn-backup-imported-$size');
      await tester.pump(const Duration(seconds: 7));
      await tester.pump();
    });
  }

  for (final (name, pick) in [
    ('not-a-backup', () async => throw const FormatException('no')),
    ('replace-empty', null),
  ]) {
    shotTest('bn-backup-$name', (tester) async {
      final env = await ShotEnv.load(tester, language: AppLanguage.bn);
      rootBundle.clear();
      final store = await _open(tester, env, _Phone(_Backup.web), words: false);
      final picked = PickedBackup(env.store.exportJson(), 0);
      await _pumpSettings(
        tester,
        env,
        store,
        ShotSize.phone,
        const Size(360, 780),
        1.3,
        Brightness.light,
        pick ?? () async => picked,
      );
      final bn = L10n.bn.backup;
      await tester.tap(find.text(bn.import));
      await settle(tester);
      if (pick == null) {
        await tester.tap(find.text(bn.replaceInstead));
        await settle(tester);
        expect(find.text(bn.replaceText(0, inBrowser: true)), findsOneWidget);
      } else {
        expect(find.text(bn.notABackup), findsOneWidget);
      }
      _expectBangla(tester);
      await snap(tester, 'bn-backup-$name');
    });
  }
}

// ------------------------------------------------------------------ the store

enum _Backup { written, appFolder, broken, slow, web }

/// A phone whose backup does what the test says.
class _Phone extends MemoryStorage {
  _Phone(this.mode);

  static const folder = '/storage/emulated/0/Documents/Mufradat';

  _Backup mode;

  /// The words cannot be saved.
  bool full = false;

  final List<Completer<void>> _waiting = [];

  /// A slow folder answers at last.
  void answer() {
    for (final waiting in _waiting) {
      waiting.complete();
    }
  }

  @override
  Future<void> write(String data) async =>
      full ? throw Exception('no space') : await super.write(data);

  @override
  Future<String?> backupLocation() async =>
      mode == _Backup.web ? null : '$folder/mufradat-backup.json';

  @override
  Future<String?> setAside(DataCopy copy, String name) async {
    await super.setAside(copy, name);
    return '$folder/$name.json';
  }

  @override
  Future<BackupResult?> writeBackup(String data) async {
    final saved = shotNow.subtract(const Duration(hours: 3));
    switch (mode) {
      case _Backup.written:
        return BackupResult(path: '$folder/mufradat-backup.json', savedAt: saved);
      case _Backup.appFolder:
        return BackupResult(
          path: '/storage/emulated/0/Android/data/app/files/backup/mufradat-backup.json',
          savedAt: saved,
          inAppFolder: true,
        );
      case _Backup.broken:
        throw Exception('no space');
      case _Backup.slow:
        final waiting = Completer<void>();
        _waiting.add(waiting);
        await waiting.future;
        return BackupResult(path: '$folder/mufradat-backup.json', savedAt: saved);
      case _Backup.web:
        return null;
    }
  }
}

/// A settings document in Bangla with [more] in it.
String _settings(Map<String, Object?> more) => jsonEncode({
  'app': 'mufradat',
  'savedAt': 1,
  'settings': {'language': 'bn'},
  ...more,
});

Map<String, Object?> _notice(
  DataCopy? from, {
  bool unread = false,
  int records = 0,
  bool backupAt = false,
  bool keptAt = false,
}) => RecoveryNotice(
  from: from,
  backupUnread: unread,
  records: records,
  backupAt: backupAt ? '${_Phone.folder}/mufradat-backup-2026-12-20.json' : null,
  keptAt: keptAt ? '${_Phone.folder}/mufradat-damaged-2026-12-26.json' : null,
).toJson();

/// A store on [phone], with the words of [env] unless not [words], and its
/// backup written once.
Future<UserStore> _open(WidgetTester tester, ShotEnv env, _Phone phone, {bool words = true}) async {
  late UserStore store;
  await tester.runAsync(() async {
    if (words) phone.data = env.store.exportJson();
    store = await UserStore.open(
      repo: env.repo,
      storage: phone,
      clock: () => shotNow,
      autosave: false,
    );
    store.updateSettings((s) => s.copyWith(language: env.store.settings.value.language));
    await store.backupNow();
    await store.flush();
  });
  return store;
}

Future<void> _pumpSettings(
  WidgetTester tester,
  ShotEnv env,
  UserStore store,
  ShotSize shot, [
  Size? view,
  double scale = 1.0,
  Brightness brightness = Brightness.light,
  BackupPicker? pick,
]) async {
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await pumpShot(
    tester,
    AppFrame(
      repo: env.repo,
      store: store,
      brightness: brightness,
      child: SettingsScreen(pick: pick ?? pickBackup, clock: () => shotNow),
    ),
    shot,
  );
  if (view != null) tester.view.physicalSize = view * shot.pixelRatio;
  await settle(tester);
}

/// Nothing cut, and no Latin but the names of files and folders.
void _expectBangla(WidgetTester tester) {
  final screen = find.byType(AppFrame);
  _expectNothingCut(tester, within: screen);
  final names = RegExp(r'Documents/Mufradat|mufradat-backup|Documents|[\w/.-]+\.json');
  expect([
    for (final text in latinTexts(tester, within: screen, except: {languageNames[AppLanguage.en]!}))
      if (RegExp('[A-Za-z]').hasMatch(text.replaceAll(names, ''))) text,
  ], isEmpty);
}

/// [expectNothingCut], but for a path alone on its line: one word with no
/// room to break, which wraps inside itself on a narrow phone in English too.
void _expectNothingCut(WidgetTester tester, {required Finder within}) {
  final path = RegExp(r'^[\w/.-]+$');
  for (final element in find.descendant(of: within, matching: find.byType(RichText)).evaluate()) {
    final box = element.renderObject! as RenderParagraph;
    final text = box.text.toPlainText();
    expect(box.didExceedMaxLines, isFalse, reason: 'cut: "$text"');
    if (path.hasMatch(text)) continue;
    expect(
      box.size.width,
      greaterThanOrEqualTo(
        box.softWrap ? box.getMinIntrinsicWidth(double.infinity) - 1 : box.textSize.width - 1,
      ),
      reason: 'too wide: "$text"',
    );
  }
}

// ------------------------------------ the English of the old code, as it was

String _counted(int count, String one) => '${_grouped(count)} ${count == 1 ? one : '${one}s'}';

String _grouped(int n) => '$n'.replaceAll(RegExp(r'\B(?=(\d{3})+$)'), ',');

String _savedAgoBefore(Duration age) {
  String ago(int n, String unit) => 'Saved $n $unit${n == 1 ? '' : 's'} ago';
  if (age.inMinutes < 1) return 'Saved just now';
  if (age.inHours < 1) return ago(age.inMinutes, 'minute');
  if (age.inDays < 1) return ago(age.inHours, 'hour');
  return ago(age.inDays, 'day');
}

const _importedBefore =
    'If you have imported it before, tap OK: words you removed since would come back.';

({String title, String text}) _before(RecoveryNotice notice) {
  if (notice.merged > 0) return _mergedBefore(notice);
  const missing = 'Your last changes may be missing.';
  final records = switch (notice.records) {
    0 => '',
    1 => '1 record could not be read. It stays in the saved file as it is.',
    final n => '${_grouped(n)} records could not be read. They stay in the saved file as they are.',
  };
  final useImport = notice.backupAt == null
      ? 'use Import with a copy you exported'
      : 'try Import with the old backup, or with a copy you exported';
  return switch (notice.from) {
    DataCopy.primary when notice.backupUnread => (
      title: 'The backup could not be read',
      text:
          'Your words here are safe, and a new backup takes its place. If something is '
          'missing, try Import with the old file.',
    ),
    DataCopy.primary when notice.records == 0 => (
      title: 'The backup has changes that are not here',
      text: 'To add them, tap Import and pick this file. $_importedBefore',
    ),
    DataCopy.primary => (
      title: 'Some of your words or notes are damaged',
      text:
          '$records Everything else is here. '
          '${notice.backupAt == null ? 'A copy you exported earlier' : 'The backup from before'} '
          'may still have what is missing: use Import.',
    ),
    DataCopy.previous => (
      title: 'Your words were restored',
      text:
          'The app could not open the last save, so it opened the one before it. '
                  '$missing $records'
              .trimRight(),
    ),
    DataCopy.backup => (
      title: 'Your words were restored from the backup',
      text: 'The app could not open the last save, so it opened the backup. $missing $records'
          .trimRight(),
    ),
    null when notice.backupUnread => (
      title: 'The backup could not be read',
      text: 'The app started without it. If words are missing, $useImport.',
    ),
    null => (
      title: 'Your saved words could not be read',
      text: 'The app started without them. To bring them back, $useImport.',
    ),
  };
}

({String title, String text}) _mergedBefore(RecoveryNotice notice) {
  final one = notice.merged == 1;
  return (
    title: one
        ? 'A word listed more than once is now one'
        : 'Words listed more than once are now one',
    text:
        '${one ? '1 word was' : '${_grouped(notice.merged)} words were'} in the dictionary more '
        'than once and ${one ? 'is one word now. Its' : 'are now one each. Their'} marks and notes '
        'were put together.'
        '${notice.mergedCopy == null ? ' A copy of your words from before could not be kept.' : ''}',
  );
}
