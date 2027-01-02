import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/widgets.dart';
import 'package:share_plus/share_plus.dart';

import '../l10n/l10n.dart';
import 'user_store.dart';

/// Hands the user's data to the system share sheet as a JSON file (in a
/// browser this downloads the file). Returns false if the user dismissed it.
Future<bool> exportBackup(UserStore store, {Rect? shareOrigin}) async {
  final stamp = DateTime.now().toIso8601String().substring(0, 10);
  final name = 'mufradat-$stamp.json';
  final bytes = utf8.encode(store.exportJson());
  final result = await SharePlus.instance.share(ShareParams(
    files: [XFile.fromData(bytes, mimeType: 'application/json', name: name)],
    fileNameOverrides: [name],
    subject: l10n.backup.shareSubject,
    sharePositionOrigin: shareOrigin,
  ));
  return result.status != ShareResultStatus.dismissed;
}

/// A backup file the user chose, already checked but not yet imported.
class PickedBackup {
  const PickedBackup(this.text, this.wordCount);

  /// The file's contents.
  final String text;

  /// How many words it holds.
  final int wordCount;
}

/// Step one of an import: lets the user pick a file and checks it. Nothing
/// is written. Returns null if the user cancelled. Throws [FormatException]
/// with a readable message if the file is not an Iqra backup.
Future<PickedBackup?> pickBackup() async {
  final picked = await FilePicker.pickFiles(dialogTitle: l10n.backup.pickerTitle);
  if (picked.isEmpty) return null;
  final String text;
  try {
    text = utf8.decode(await picked.first.xFile.readAsBytes());
  } on FormatException {
    throw const FormatException('This file is not an Iqra backup.');
  }
  return PickedBackup(text, UserStore.inspectBackup(text));
}

/// Step two of an import: loads [picked] and saves. With [merge] the file is
/// combined with what is already here: the newer copy of each word wins, and
/// notes that differ are both kept. Without it, it replaces everything. Returns
/// the number of words imported.
Future<int> applyBackup(UserStore store, PickedBackup picked, {bool merge = true}) async {
  final count = store.importJson(picked.text, merge: merge);
  await store.flush();
  return count;
}

/// Saves pending changes whenever the app leaves the foreground. Wrap the
/// app in this once.
class SaveOnPause extends StatefulWidget {
  const SaveOnPause({super.key, required this.store, required this.child});

  final UserStore store;
  final Widget child;

  @override
  State<SaveOnPause> createState() => _SaveOnPauseState();
}

class _SaveOnPauseState extends State<SaveOnPause> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) widget.store.flush();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
