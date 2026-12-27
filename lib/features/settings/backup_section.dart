import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/widgets.dart';

import '../../core/core.dart';
import '../../ui/shell/shell.dart';
import '../../ui/theme/theme.dart';
import '../../ui/widgets/widgets.dart';
import 'import_flow.dart';
import 'settings_parts.dart';
import 'settings_screen.dart';

/// "Saved 2 minutes ago", for a backup written at [savedAt].
String savedAgo(DateTime savedAt, DateTime now) {
  final age = now.difference(savedAt);
  String ago(int n, String unit) => 'Saved $n $unit${n == 1 ? '' : 's'} ago';
  if (age.inMinutes < 1) return 'Saved just now';
  if (age.inHours < 1) return ago(age.inMinutes, 'minute');
  if (age.inDays < 1) return ago(age.inHours, 'hour');
  return ago(age.inDays, 'day');
}

/// The backup path as a file manager shows it: without the root of Android's
/// shared storage.
String displayPath(String path) => path.replaceFirst(RegExp(r'^/storage/emulated/\d+/'), '');

/// For a file that he may have imported before the app took note of that: a
/// second import cannot know what he has removed in between.
const _importedBefore =
    'If you have imported it before, tap OK: words you removed since would come back.';

/// What [notice] tells the user: what happened, and what he can do.
({String title, String text}) recoveryText(RecoveryNotice notice) {
  if (notice.merged > 0) return _mergedText(notice);
  const missing = 'Your last changes may be missing.';
  final records = switch (notice.records) {
    0 => '',
    1 => '1 record could not be read. It stays in the saved file as it is.',
    final n => '${grouped(n)} records could not be read. They stay in the saved file as they are.',
  };
  // What was set aside may have all his words.
  final useImport = notice.backupAt == null
      ? 'use Import with a copy you exported'
      : 'try Import with the old backup, or with a copy you exported';
  return switch (notice.from) {
    DataCopy.primary when notice.backupUnread => (
      title: 'The backup could not be read',
      text: 'Your words here are safe, and a new backup takes its place. If something is '
          'missing, try Import with the old file.',
    ),
    DataCopy.primary when notice.records == 0 => (
      title: 'The backup has changes that are not here',
      text: 'To add them, tap Import and pick this file. $_importedBefore',
    ),
    DataCopy.primary => (
      title: 'Some of your words or notes are damaged',
      text: '$records Everything else is here. '
          '${notice.backupAt == null ? 'A copy you exported earlier' : 'The backup from before'} '
          'may still have what is missing: use Import.',
    ),
    DataCopy.previous => (
      title: 'Your words were restored',
      text: 'The app could not open the last save, so it opened the one before it. '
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

/// That words the dictionary had twice are one now, so that there are fewer
/// than he collected.
({String title, String text}) _mergedText(RecoveryNotice notice) {
  final one = notice.merged == 1;
  return (
    title: one
        ? 'A word listed more than once is now one'
        : 'Words listed more than once are now one',
    text: '${one ? '1 word was' : '${grouped(notice.merged)} words were'} in the dictionary more '
        'than once and ${one ? 'is one word now. Its' : 'are now one each. Their'} marks and notes '
        'were put together.'
        '${notice.mergedCopy == null ? ' A copy of your words from before could not be kept.' : ''}',
  );
}

/// Where the autosaved copy stands, with export and import.
class BackupSection extends StatefulWidget {
  const BackupSection({super.key, required this.pick, required this.export, required this.clock});

  final BackupPicker pick;
  final BackupExporter export;
  final DateTime Function() clock;

  @override
  State<BackupSection> createState() => _BackupSectionState();
}

class _BackupSectionState extends State<BackupSection> {
  bool _busy = false;

  /// Runs one export or import at a time.
  Future<void> _once(Future<void> Function() action) async {
    if (_busy) return;
    _busy = true;
    try {
      await action();
    } finally {
      _busy = false;
    }
  }

  Future<void> _export(BuildContext button) => _once(() async {
    final store = AppScope.of(context).store;
    // Tablets open the share sheet beside the button that asked for it.
    final box = button.findRenderObject()! as RenderBox;
    try {
      await widget.export(store, shareOrigin: box.localToGlobal(Offset.zero) & box.size);
    } catch (e) {
      debugPrint('Mufradat: export failed: $e');
      if (mounted) {
        await showAppDialog(context, title: 'The copy could not be exported.', confirm: 'OK');
      }
    }
  });

  Future<void> _import() =>
      _once(() => importFlow(context, AppScope.of(context).store, widget.pick));

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context).store;
    return SettingsSection(
      label: 'Backup',
      first: true,
      children: [
        ValueListenableBuilder(
          valueListenable: store.notice,
          builder: (context, notice, _) => notice == null
              ? const SizedBox.shrink()
              : _Notice(notice: notice, onRead: store.dismissNotice),
        ),
        VisibleBuilder(
          listenable: Listenable.merge([
            store.backup,
            store.saveFailed,
            store.changes,
            store.earlierBackup,
          ]),
          builder: (context, _) {
            final earlier = store.earlierBackup.value;
            final status = store.backup.value;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (earlier != null)
                  _EarlierBackup(path: earlier, onRead: store.dismissEarlierBackup),
                _Status(
                  status: status,
                  saveFailed: store.saveFailed.value,
                  empty: store.isEmpty,
                  clock: widget.clock,
                  onRetry: store.backupNow,
                ),
                // What Library and Revise send him here for.
                if (store.collectedCount == 0 && earlier == null)
                  _UsedBefore(inBrowser: !status.supported),
              ],
            );
          },
        ),
        const SizedBox(height: AppSpace.s12),
        Row(
          spacing: AppSpace.s10,
          children: [
            Expanded(
              child: Builder(
                builder: (button) =>
                    AppButton.outlined('Export a copy', height: 46, onTap: () => _export(button)),
              ),
            ),
            Expanded(child: AppButton.outlined('Import', height: 46, onTap: _import)),
          ],
        ),
      ],
    );
  }
}

/// What was wrong or changed when the app started, until the user has read it.
class _Notice extends StatelessWidget {
  const _Notice({required this.notice, required this.onRead});

  final RecoveryNotice notice;
  final VoidCallback onRead;

  @override
  Widget build(BuildContext context) {
    final (:title, :text) = recoveryText(notice);
    return _Message(
      title: title,
      text: text,
      files: [
        if (notice.keptAt case final path?) 'The damaged file is kept as ${displayPath(path)}',
        if (notice.backupAt case final path?) 'The backup is kept as ${displayPath(path)}',
        if (notice.mergedCopy case final path?)
          // In a browser it is an entry of its storage, no file that he can open.
          'Your words from before are kept ${kIsWeb ? 'in this browser ' : ''}as ${displayPath(path)}',
      ],
      onRead: onRead,
    );
  }
}

/// A backup that this install cannot use. The words may have come back another
/// way, from Android's own backup, and be older: so it is told whether or not
/// there are any.
class _EarlierBackup extends StatelessWidget {
  const _EarlierBackup({required this.path, required this.onRead});

  final String path;
  final VoidCallback onRead;

  @override
  Widget build(BuildContext context) => _Message(
    title: 'There is a backup from an earlier install',
    text: 'The app cannot open it by itself. To add its words, tap Import and pick this file. '
        '$_importedBefore',
    files: [displayPath(path)],
    onRead: onRead,
  );
}

/// Something the user should know, until he taps OK.
class _Message extends StatelessWidget {
  const _Message({
    required this.title,
    required this.text,
    required this.files,
    required this.onRead,
  });

  final String title;
  final String text;

  /// Lines about where files are.
  final List<String> files;
  final VoidCallback onRead;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpace.s16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SettingsText(title, subtitle: text),
        for (final file in files) ...[
          const SizedBox(height: AppSpace.s8),
          Text(file, style: AppType.meta.on(AppColors.of(context).t3)),
        ],
        const SizedBox(height: AppSpace.s8),
        TextLink('OK', onTap: onRead, semanticLabel: 'OK, hide this message'),
      ],
    ),
  );
}

class _Status extends StatelessWidget {
  const _Status({
    required this.status,
    required this.saveFailed,
    required this.empty,
    required this.clock,
    required this.onRetry,
  });

  final BackupStatus status;

  /// The last changes are not saved, which matters more than the backup.
  final bool saveFailed;

  /// There are no words and no notes yet.
  final bool empty;
  final DateTime Function() clock;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    if (empty && !saveFailed) {
      return const SettingsText(
        'Nothing to save yet',
        subtitle: 'Words you collect are saved by themselves.',
      );
    }
    final c = AppColors.of(context);
    final (title, error) = saveFailed
        ? (
            'Your last changes could not be saved',
            '${status.supported ? 'The storage of this phone may be full.' : 'The browser does '
                      'not allow it, or its storage is full.'} '
                'Export a copy, or they are lost when the app closes.',
          )
        : ('The last backup did not work', status.error);
    final path = status.path;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ConstrainedBox(
          constraints: BoxConstraints(minHeight: scaled(context, 44)),
          child: Align(
            alignment: Alignment.centerLeft,
            heightFactor: 1,
            child: error != null
                ? SettingsText(title, subtitle: error)
                : status.supported
                ? _SavedLine(savedAt: status.savedAt, clock: clock)
                : const SettingsText(
                    'Saved in this browser',
                    subtitle: 'Export a copy to keep it safe',
                  ),
          ),
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.s8, bottom: AppSpace.s4),
            child: Align(
              alignment: Alignment.centerLeft,
              child: TextLink('Try again', onTap: onRetry),
            ),
          ),
        if (status.supported && status.written && path != null) ...[
          const SizedBox(height: AppSpace.s4),
          Text(displayPath(path), style: AppType.meta.on(c.t3)),
        ],
      ],
    );
  }
}

/// How to import, while no word is collected: after a new install Android does
/// not let the app read the backup of the earlier one by itself.
class _UsedBefore extends StatelessWidget {
  const _UsedBefore({required this.inBrowser});

  final bool inBrowser;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpace.s8),
    child: Text(
      inBrowser
          ? 'Used Iqra before? Tap Import and pick the file you exported.'
          : 'Used Iqra before? Tap Import and pick the newest mufradat-backup file. It is '
                'usually in Documents/Mufradat.',
      style: AppType.meta.on(AppColors.of(context).t3),
    ),
  );
}

/// The time since the backup was written, kept up to date.
class _SavedLine extends StatefulWidget {
  const _SavedLine({required this.savedAt, required this.clock});

  /// Null when nothing has changed since the app started.
  final DateTime? savedAt;
  final DateTime Function() clock;

  @override
  State<_SavedLine> createState() => _SavedLineState();
}

class _SavedLineState extends State<_SavedLine> {
  late final Timer _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 15), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _tick.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final savedAt = widget.savedAt;
    return SettingsText(
      savedAt == null ? 'Saved' : savedAgo(savedAt, widget.clock()),
      subtitle: 'Every change is saved on this phone by itself',
    );
  }
}
