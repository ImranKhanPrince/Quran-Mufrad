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
  /// [backupFolders] in the order to try them, or [external] in place of what
  /// Android answers.
  IoStorage({
    Directory? documents,
    List<Directory>? backupFolders,
    Future<Directory?> Function()? external,
  })  : _documents = documents,
        _backupFolders = backupFolders,
        _external = external ?? (Platform.isAndroid ? getExternalStorageDirectory : null);

  static const _fileName = 'mufradat.json';
  static const _settingsName = 'mufradat-settings.json';
  static const _backupDir = 'Mufradat';
  static const _backupName = 'mufradat-backup';

  /// ENOSPC, the same number on Android, Linux and macOS.
  static const _diskFull = 28;

  /// EPERM, EACCES and EEXIST, the same everywhere too: the file belongs to
  /// someone else.
  static const _refusals = {1, 13, 17};

  Directory? _documents;
  List<Directory>? _backupFolders;

  /// Finds the app's own folder on the shared storage. Null where there is no
  /// such storage: anywhere but on Android.
  final Future<Directory?> Function()? _external;

  /// The file the last backup went to. Null at the start, and again when it
  /// can no longer be written.
  File? _backup;
  String? _backupError;

  /// The backup file that was read or written last, the only one a backup may
  /// replace.
  String? _backupRead;

  /// A name that could not be taken when the next one could, although no file
  /// was to be seen: Android may hide the files of an earlier install.
  File? _hidden;

  /// Private copies that are known to be damaged and still in place, with the
  /// names they are to get: no write may touch them before that.
  final Map<DataCopy, String> _damaged = {};

  Future<File> _file(String name) async {
    final dir = _documents ??= await getApplicationDocumentsDirectory();
    return File('${dir.path}/$name');
  }

  Future<File?> _fileOf(DataCopy copy) => switch (copy) {
        DataCopy.primary => _file(_fileName),
        DataCopy.previous => _previousFile(),
        DataCopy.backup => _ownBackup(),
      };

  /// The previous copy: the primary with `.bak` behind its name.
  Future<File> _previousFile() => _file('$_fileName.bak');

  @override
  Future<String?> read([DataCopy copy = DataCopy.primary]) async {
    final file = await _fileOf(copy);
    if (file == null || !await file.exists()) return null;
    if (copy == DataCopy.backup) _backupRead = file.path;
    return file.readAsString();
  }

  @override
  Future<void> write(String data) async {
    final file = await _file(_fileName);
    final tmp = await _writeTemporary(file, data);
    if (_damaged[DataCopy.previous] case final name?) {
      try {
        await setAside(DataCopy.previous, name);
      } on FileSystemException {
        // It stays where it is, and gets no newer copy in its place.
      }
    }
    if (_damaged[DataCopy.primary] case final name?) await setAside(DataCopy.primary, name);
    if (!_damaged.containsKey(DataCopy.previous) && await file.exists()) {
      await file.copy((await _previousFile()).path);
    }
    await tmp.rename(file.path);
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
    if (copy != DataCopy.backup) _damaged[copy] = name;
    final file = await _fileOf(copy);
    String? kept;
    if (file != null && await file.exists()) {
      if (await file.length() == 0) {
        await file.delete();
      } else {
        kept = (await file.rename((await _freeName(file.parent, name)).path)).path;
      }
    }
    _damaged.remove(copy);
    return kept;
  }

  @override
  Future<String?> placeAside(DataCopy copy, String name) async {
    final file = await _fileOf(copy);
    if (file == null || !await file.exists() || await file.length() == 0) return null;
    return (await _freeName(file.parent, name)).path;
  }

  @override
  Future<bool> isThere(String path) async {
    await _folders(); // throws if the shared storage is not there
    return File(path).exists();
  }

  /// A copy, since the folder may be on another volume; the original goes only
  /// once the copy is there. However late that is, it touches no other file.
  @override
  Future<String> makeReachable(String path) async {
    final reachable = await copyReachable(path);
    if (reachable != path) await _tryDelete(File(path));
    return reachable;
  }

  @override
  Future<String?> keepCopy(DataCopy copy, String name) async {
    final file = await _fileOf(copy);
    if (file == null || !await file.exists() || await file.length() == 0) return null;
    final place = await _freeName((await _file(_fileName)).parent, name);
    // Complete under its name, or not there at all.
    final tmp = File('${place.path}.tmp');
    try {
      await (await tmp.writeAsBytes(await file.readAsBytes(), flush: true)).rename(place.path);
    } on FileSystemException {
      await _tryDelete(tmp);
      rethrow;
    }
    return place.path;
  }

  @override
  Future<String> copyReachable(String path) async {
    final file = File(path);
    final name = file.uri.pathSegments.last.replaceFirst(RegExp(r'\.json$'), '');
    for (final folder in await _folders()) {
      File? place;
      try {
        await folder.create(recursive: true);
        place = await _claim(folder, name);
        await file.copy(place.path);
      } on FileSystemException {
        if (place != null) await _tryDelete(place);
        continue; // this folder is off limits, or full; try the next one
      }
      return place.path;
    }
    return path;
  }

  /// Takes the first free name in [folder] with an empty file.
  static Future<File> _claim(Directory folder, String name) async {
    for (var n = 1;; n++) {
      final file = File('${folder.path}/$name${n == 1 ? '' : '-$n'}.json');
      if (await file.exists()) continue;
      try {
        return await file.create(exclusive: true);
      } on PathExistsException {
        continue; // Android may hide a file of an earlier install
      }
    }
  }

  static Future<File> _freeName(Directory folder, String name) async {
    var file = File('${folder.path}/$name.json');
    for (var n = 2; await file.exists(); n++) {
      file = File('${folder.path}/$name-$n.json');
    }
    return file;
  }

  /// Folders to try for the backup, best first. Throws if Android does not give
  /// the shared storage, as it may just after the phone was switched on: there
  /// may be a backup there that nobody has seen. The next call asks again.
  Future<List<Directory>> _folders() async => _backupFolders ??= await _findFolders();

  Future<List<Directory>> _findFolders() async {
    final out = <Directory>[];
    if (_external != null) {
      final ext = await _external();
      if (ext == null) throw const FileSystemException('The shared storage is not there');
      // ext is /storage/emulated/0/Android/data/<package>/files
      final cut = ext.path.indexOf('/Android/');
      if (cut > 0) {
        out.add(Directory('${ext.path.substring(0, cut)}/Documents/$_backupDir'));
      }
      out.add(Directory('${ext.path}/backup'));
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
  static Future<bool> _isOurs(File file) async => await _refusal(file) == null;

  /// The error number that keeps the app from writing [file], or null if it
  /// may.
  static Future<int?> _refusal(File file) async {
    try {
      await (await file.open(mode: FileMode.append)).close();
      return null;
    } on FileSystemException catch (e) {
      return e.osError?.errorCode ?? 0;
    }
  }

  /// The backup of this install: the one it wrote last, or, at the start, the
  /// one saved last of those it may write. There are several if the best
  /// folder could not be written for a while.
  Future<File?> _ownBackup() async {
    if (_backup case final known? when await known.exists()) return known;
    final own = [
      for (final folder in await _folders())
        for (final file in _backupNames(folder))
          if (await file.exists() && await _isOurs(file)) file,
    ];
    if (own.length < 2) return own.firstOrNull;
    File? newest;
    var newestAt = -2;
    for (final file in own) {
      final at = await _savedAt(file);
      if (at > newestAt) (newest, newestAt) = (file, at);
    }
    return newest;
  }

  /// When the document in [file] was saved; less than any time if it is
  /// damaged.
  static Future<int> _savedAt(File file) async {
    try {
      return savedAtOf(await file.readAsString()) ?? -1;
    } on FileSystemException {
      return -1;
    }
  }

  @override
  Future<String?> earlierBackup() async {
    final theirs = [
      ?_hidden,
      for (final folder in await _folders())
        for (final file in _backupNames(folder))
          if (await file.exists() && _refusals.contains(await _refusal(file))) file,
    ];
    File? newest;
    DateTime? newestAt;
    for (final file in theirs) {
      final at = (await file.stat()).modified;
      // Of the same age, the later number was written by the later install.
      if (newestAt == null || !at.isBefore(newestAt)) (newest, newestAt) = (file, at);
    }
    return newest?.path;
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
      File? refused;
      for (final file in _backupNames(folder)) {
        try {
          if (await file.exists()) {
            // A file of an earlier install stays untouched: a numbered
            // sibling is used.
            if (!await _isOurs(file)) continue;
            // So does a backup of our own that nobody has looked at: the
            // newest one was in another folder.
            if (file.path != _backupRead) await _moveAway(file);
          }
          await _replace(file, data);
          _hidden = refused;
          _backupError = i > 0 && _external != null
              ? 'The shared Documents folder could not be written, so the backup is kept in '
                  'the app folder. It will not survive uninstalling the app; use Export too.'
              : null;
          return _result(_backup = file);
        } on FileSystemException catch (e) {
          // There is no room for another name either, but perhaps in the next
          // folder.
          if (e.osError?.errorCode == _diskFull) break;
          if (_refusals.contains(e.osError?.errorCode) && !await file.exists()) refused = file;
        }
      }
    }
    throw const FileSystemException('No writable backup location');
  }

  /// Gives [file] a dated name beside its own.
  static Future<void> _moveAway(File file) async {
    final day = dayStamp(await file.lastModified());
    await file.rename((await _freeName(file.parent, 'mufradat-backup-$day')).path);
  }

  BackupResult _result(File file) {
    _backupRead = file.path;
    return BackupResult(path: file.path, savedAt: DateTime.now(), error: _backupError);
  }

  /// Puts [data] in place of [file] in one step, so that a crash or a full
  /// disk half way leaves the old backup as it was.
  Future<void> _replace(File file, String data) async {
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
      await _writeInPlace(file, data);
      await _tryDelete(tmp);
    }
  }

  /// Writes [data] into [file] itself. The old backup is kept meanwhile under
  /// a name of a backup in the last folder, which is the app's own, so that a
  /// start after a crash half way finds it there. If the write fails, the old
  /// text is put back.
  Future<void> _writeInPlace(File file, String data) async {
    if (!await file.exists()) {
      try {
        await file.writeAsString(data, flush: true);
      } on FileSystemException {
        await _tryDelete(file);
        rethrow;
      }
      return;
    }
    final old = await file.readAsBytes();
    final folder = (await _folders()).last;
    await folder.create(recursive: true);
    File? spare;
    for (final name in _backupNames(folder)) {
      if (name.path == file.path || await name.exists()) continue;
      spare = name;
      break;
    }
    if (spare == null) throw FileSystemException('No room to keep the old backup', file.path);
    final tmp = File('${spare.path}.tmp');
    try {
      spare = await (await tmp.writeAsBytes(old, flush: true)).rename(spare.path);
    } on FileSystemException {
      await _tryDelete(tmp);
      rethrow;
    }
    try {
      await file.writeAsString(data, flush: true);
    } on FileSystemException {
      // If this fails too, the spare one stays.
      await file.writeAsBytes(old, flush: true);
      await _tryDelete(spare);
      rethrow;
    }
    await _tryDelete(spare);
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
