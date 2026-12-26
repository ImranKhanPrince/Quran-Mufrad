import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'storage.dart';

Storage createStorage() => IoStorage();

/// File storage for Android (and desktop builds).
///
/// Primary copies: `mufradat.json` (words) and `mufradat-settings.json` in
/// the app's documents folder, written atomically.
/// Backup copy on Android: `Documents/Mufradat/mufradat-backup.json` on the
/// shared storage, which a file manager can see and which survives
/// uninstalling the app. If that folder cannot be written (older Android
/// without permission), the app's own external folder is used instead.
class IoStorage implements Storage {
  /// The folders are found through the platform; tests pass their own, with
  /// [backupFolders] in the order to try them.
  IoStorage({Directory? documents, List<Directory>? backupFolders})
      : _documents = documents,
        _backupFolders = backupFolders;

  static const _fileName = 'mufradat.json';
  static const _settingsName = 'mufradat-settings.json';
  static const _backupDir = 'Mufradat';
  static const _backupName = 'mufradat-backup';

  /// ENOSPC, the same number on Android, Linux and macOS.
  static const _diskFull = 28;

  Directory? _documents;
  List<Directory>? _backupFolders;
  File? _backup;
  String? _backupError;

  /// Set while the primary copy is known to be damaged and still in place: it
  /// must not become the previous copy.
  bool _primaryDamaged = false;

  Future<File> _file(String name) async {
    final dir = _documents ??= await getApplicationDocumentsDirectory();
    return File('${dir.path}/$name');
  }

  /// The previous copy: the primary with `.bak` behind its name.
  Future<File> _previousFile() => _file('$_fileName.bak');

  @override
  Future<String?> read([DataCopy copy = DataCopy.primary]) async {
    final file = switch (copy) {
      DataCopy.primary => await _file(_fileName),
      DataCopy.previous => await _previousFile(),
      DataCopy.backup => await _ownBackup(),
    };
    if (file == null || !await file.exists()) return null;
    return file.readAsString();
  }

  @override
  Future<void> write(String data) async {
    final file = await _file(_fileName);
    final tmp = await _writeTemporary(file, data);
    if (!_primaryDamaged && await file.exists()) {
      await file.copy((await _previousFile()).path);
    }
    await tmp.rename(file.path);
    _primaryDamaged = false;
  }

  @override
  Future<String?> readSettings() async {
    final file = await _file(_settingsName);
    return await file.exists() ? file.readAsString() : null;
  }

  @override
  Future<void> writeSettings(String data) async {
    final file = await _file(_settingsName);
    await (await _writeTemporary(file, data)).rename(file.path);
  }

  /// Writes [data] beside [file], completely, so that a rename can put it in
  /// place.
  static Future<File> _writeTemporary(File file, String data) =>
      File('${file.path}.tmp').writeAsString(data, flush: true);

  @override
  Future<String?> setAside(DataCopy copy, String name) async {
    if (copy == DataCopy.primary) _primaryDamaged = true;
    final file = switch (copy) {
      DataCopy.primary => await _file(_fileName),
      DataCopy.previous => await _previousFile(),
      DataCopy.backup => await _ownBackup(),
    };
    if (file == null || !await file.exists()) return null;
    if (await file.length() == 0) {
      await file.delete();
      return null;
    }
    // Best where the user can reach it. A copy, since the folder may be on
    // another volume; the original goes only once the copy is there.
    for (final folder in copy == DataCopy.backup ? const <Directory>[] : await _folders()) {
      try {
        await folder.create(recursive: true);
        final kept = await file.copy((await _freeName(folder, name)).path);
        await file.delete();
        return kept.path;
      } on FileSystemException {
        continue; // this folder is off limits, or full; try the next one
      }
    }
    return (await file.rename((await _freeName(file.parent, name)).path)).path;
  }

  static Future<File> _freeName(Directory folder, String name) async {
    var file = File('${folder.path}/$name.json');
    for (var n = 2; await file.exists(); n++) {
      file = File('${folder.path}/$name-$n.json');
    }
    return file;
  }

  /// Folders to try for the backup, best first.
  Future<List<Directory>> _folders() async => _backupFolders ??= await _findFolders();

  Future<List<Directory>> _findFolders() async {
    final out = <Directory>[];
    if (Platform.isAndroid) {
      final ext = await getExternalStorageDirectory();
      if (ext != null) {
        // ext is /storage/emulated/0/Android/data/<package>/files
        final cut = ext.path.indexOf('/Android/');
        if (cut > 0) {
          out.add(Directory('${ext.path.substring(0, cut)}/Documents/$_backupDir'));
        }
        out.add(Directory('${ext.path}/backup'));
      }
    }
    out.add(Directory((await _file('backup')).path));
    return out;
  }

  static List<File> _backupNames(Directory folder) => [
        File('${folder.path}/$_backupName.json'),
        for (var n = 2; n <= 9; n++) File('${folder.path}/$_backupName-$n.json'),
      ];

  /// Whether the app may write [file], which is there. After a reinstall
  /// Android no longer lets the app touch the file the previous install made.
  static Future<bool> _isOurs(File file) async {
    try {
      await (await file.open(mode: FileMode.append)).close();
      return true;
    } on FileSystemException {
      return false;
    }
  }

  /// The backup file that is there and that the next backup would replace.
  Future<File?> _ownBackup() async {
    if (_backup case final known? when await known.exists()) return known;
    for (final folder in await _folders()) {
      for (final file in _backupNames(folder)) {
        if (await file.exists() && await _isOurs(file)) return file;
      }
    }
    return null;
  }

  @override
  Future<BackupResult?> writeBackup(String data) async {
    if (_backup case final known?) {
      try {
        await _replace(known, data);
        return _result(known);
      } on FileSystemException {
        _backup = null; // the location went away; look again
      }
    }
    final folders = await _folders();
    for (final (i, folder) in folders.indexed) {
      try {
        await folder.create(recursive: true);
      } on FileSystemException {
        continue; // this folder is off limits; try the next one
      }
      for (final file in _backupNames(folder)) {
        try {
          // A file of an earlier install stays untouched: a numbered sibling
          // is used.
          if (await file.exists() && !await _isOurs(file)) continue;
          await _replace(file, data);
          _backupError = i > 0 && Platform.isAndroid
              ? 'The shared Documents folder could not be written, so the backup is kept in '
                  'the app folder. It will not survive uninstalling the app; use Export too.'
              : null;
          return _result(_backup = file);
        } on FileSystemException {
          // Try the next name.
        }
      }
    }
    throw const FileSystemException('No writable backup location');
  }

  BackupResult _result(File file) =>
      BackupResult(path: file.path, savedAt: DateTime.now(), error: _backupError);

  /// Puts [data] in place of [file] in one step, so that a crash or a full
  /// disk half way leaves the old backup as it was.
  static Future<void> _replace(File file, String data) async {
    final tmp = File('${file.path}.tmp');
    try {
      await (await _writeTemporary(file, data)).rename(file.path);
    } on FileSystemException catch (e) {
      if (e.osError?.errorCode == _diskFull) {
        await _tryDelete(tmp);
        rethrow;
      }
      // A shared folder may allow this file and nothing beside it. What was
      // written beside it goes only after the file itself is complete.
      await file.writeAsString(data, flush: true);
      await _tryDelete(tmp);
    }
  }

  static Future<void> _tryDelete(File file) async {
    try {
      await file.delete();
    } on FileSystemException {
      // Nothing depends on it.
    }
  }

  @override
  Future<String?> backupLocation() async {
    final file = await _ownBackup() ?? _backupNames((await _folders()).first).first;
    return file.path;
  }

  @override
  Stream<ChangedElsewhere> get changedElsewhere => const Stream.empty();

  @override
  Future<({String? base, String text})?> takeChanged() async => null;
}
