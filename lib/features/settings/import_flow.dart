import 'package:flutter/widgets.dart';

import '../../core/core.dart';
import '../../l10n/l10n.dart';
import '../../ui/shell/shell.dart';
import '../../ui/widgets/widgets.dart';
import 'settings_screen.dart';

Future<void> _notABackup(BuildContext context) =>
    showAppDialog(context, title: l10n.backup.notABackup, confirm: l10n.common.ok);

/// Import in two steps (design spec, section 10): the file is chosen and
/// checked, and nothing is written until the user has said how.
Future<void> importFlow(BuildContext context, UserStore store, BackupPicker pick) async {
  final PickedBackup? picked;
  try {
    picked = await pick();
  } catch (e) {
    debugPrint('Mufradat: could not read the backup: $e');
    if (context.mounted) await _notABackup(context);
    return;
  }
  if (picked == null || !context.mounted) return;

  final answer = await showAppDialog(
    context,
    title: l10n.backup.importQuestion(picked.wordCount),
    text: l10n.backup.importExplained,
    link: l10n.backup.replaceInstead,
    cancel: l10n.common.cancel,
    confirm: l10n.backup.import,
  );
  if (answer == DialogAnswer.cancelled || !context.mounted) return;

  final merge = answer == DialogAnswer.confirmed;
  if (!merge) {
    final here = store.collectedCount;
    final inBrowser = !store.backup.value.supported;
    final replace = await showAppDialog(
      context,
      title: l10n.backup.replaceQuestion,
      text: here == 0
          ? l10n.backup.replaceNotes(inBrowser: inBrowser)
          : l10n.backup.replaceWords(here, inBrowser: inBrowser),
      cancel: l10n.common.cancel,
      confirm: l10n.backup.replace,
      danger: true,
    );
    if (replace != DialogAnswer.confirmed || !context.mounted) return;
  }

  // A file can pass the first check and still hold a damaged record. Nothing
  // has changed then.
  final int count;
  try {
    count = await applyBackup(store, picked, merge: merge);
  } catch (e) {
    debugPrint('Mufradat: import failed: $e');
    if (context.mounted) await _notABackup(context);
    return;
  }
  if (context.mounted) UndoBar.tell(context, () => l10n.backup.imported(count));
}
