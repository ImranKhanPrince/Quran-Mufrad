import 'package:flutter/widgets.dart';

import '../../core/core.dart';
import '../../ui/shell/shell.dart';
import '../../ui/widgets/widgets.dart';
import 'settings_screen.dart';

Future<void> _notABackup(BuildContext context) =>
    showAppDialog(context, title: 'This file is not a Mufradat backup.', confirm: 'OK');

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
    title: 'Import ${counted(picked.wordCount, 'word')}?',
    text: 'They are added to your words. Where both have a word, the newer one is kept. Where '
        'the notes differ, both are kept.',
    link: 'Replace everything instead',
    cancel: 'Cancel',
    confirm: 'Import',
  );
  if (answer == DialogAnswer.cancelled || !context.mounted) return;

  final merge = answer == DialogAnswer.confirmed;
  if (!merge) {
    final here = store.collectedCount;
    final place = store.backup.value.supported ? 'on this phone' : 'in this browser';
    final replace = await showAppDialog(
      context,
      title: 'Replace all your words?',
      text: here == 0
          ? 'Your notes and settings $place will be replaced.'
          : 'The ${counted(here, 'word')} $place will be deleted.',
      cancel: 'Cancel',
      confirm: 'Replace',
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
  if (context.mounted) UndoBar.show(context, 'Imported ${counted(count, 'word')}');
}
