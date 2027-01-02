import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/widgets.dart';

import '../../core/core.dart';
import '../../l10n/l10n.dart';
import '../../ui/shell/shell.dart';
import '../../ui/theme/theme.dart';
import '../../ui/widgets/widgets.dart';
import 'import_flow.dart';
import 'settings_parts.dart';
import 'settings_screen.dart';

/// "Saved 2 minutes ago", for a backup written at [savedAt].
String savedAgo(DateTime savedAt, DateTime now) {
  final age = now.difference(savedAt);
  final text = l10n.backup;
  if (age.inMinutes < 1) return text.savedJustNow;
  if (age.inHours < 1) return text.savedMinutesAgo(age.inMinutes);
  if (age.inDays < 1) return text.savedHoursAgo(age.inHours);
  return text.savedDaysAgo(age.inDays);
}

/// The backup path as a file manager shows it: without the root of Android's
/// shared storage.
String displayPath(String path) => path.replaceFirst(RegExp(r'^/storage/emulated/\d+/'), '');

/// What [notice] tells the user: what happened, and what he can do.
({String title, String text}) recoveryText(RecoveryNotice notice) {
  final text = l10n.backup;
  // What was set aside may have all his words.
  final backupKept = notice.backupAt != null;
  if (notice.merged > 0) {
    // Words the dictionary had twice are one now, so that there are fewer
    // than he collected.
    return (
      title: text.mergedTitle(notice.merged),
      text: text.mergedText(notice.merged, copyLost: notice.mergedCopy == null),
    );
  }
  return switch (notice.from) {
    DataCopy.primary when notice.backupUnread => (
      title: text.backupUnreadTitle,
      text: text.backupUnreadHereText,
    ),
    DataCopy.primary when notice.records == 0 => (
      title: text.backupHasMoreTitle,
      text: text.backupHasMoreText,
    ),
    DataCopy.primary => (
      title: text.damagedTitle,
      text: text.damagedText(notice.records, backupKept: backupKept),
    ),
    DataCopy.previous => (title: text.restoredTitle, text: text.restoredText(notice.records)),
    DataCopy.backup => (
      title: text.restoredFromBackupTitle,
      text: text.restoredFromBackupText(notice.records),
    ),
    null when notice.backupUnread => (
      title: text.backupUnreadTitle,
      text: text.startedWithoutBackupText(backupKept: backupKept),
    ),
    null => (
      title: text.wordsUnreadTitle,
      text: text.startedWithoutWordsText(backupKept: backupKept),
    ),
  };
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
        await showAppDialog(context, title: l10n.backup.exportFailed, confirm: l10n.common.ok);
      }
    }
  });

  Future<void> _import() =>
      _once(() => importFlow(context, AppScope.of(context).store, widget.pick));

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context).store;
    return SettingsSection(
      label: l10n.backup.section,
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
                builder: (button) => AppButton.outlined(
                  l10n.backup.exportCopy,
                  height: 46,
                  onTap: () => _export(button),
                ),
              ),
            ),
            Expanded(child: AppButton.outlined(l10n.backup.import, height: 46, onTap: _import)),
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
        if (notice.keptAt case final path?) l10n.backup.damagedFileKept(displayPath(path)),
        if (notice.backupAt case final path?) l10n.backup.backupKept(displayPath(path)),
        if (notice.mergedCopy case final path?)
          // In a browser it is an entry of its storage, no file that he can open.
          l10n.backup.wordsBeforeKept(displayPath(path), inBrowser: kIsWeb),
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
    title: l10n.backup.earlierBackupTitle,
    text: l10n.backup.earlierBackupText,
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
        TextLink(l10n.common.ok, onTap: onRead, semanticLabel: l10n.backup.hideMessage),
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
      return SettingsText(l10n.backup.nothingToSave, subtitle: l10n.backup.savedByThemselves);
    }
    final c = AppColors.of(context);
    final (title, error) = saveFailed
        ? (l10n.backup.saveFailedTitle, l10n.backup.saveFailedText(inBrowser: !status.supported))
        : (l10n.backup.backupFailedTitle, status.error);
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
                : SettingsText(l10n.backup.savedInBrowser, subtitle: l10n.backup.exportToKeepSafe),
          ),
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.s8, bottom: AppSpace.s4),
            child: Align(
              alignment: Alignment.centerLeft,
              child: TextLink(l10n.common.tryAgain, onTap: onRetry),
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
      l10n.backup.usedBefore(inBrowser: inBrowser),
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
      savedAt == null ? l10n.backup.saved : savedAgo(savedAt, widget.clock()),
      subtitle: l10n.backup.savedOnThisPhone,
    );
  }
}
