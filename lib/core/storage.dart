import 'storage_stub.dart'
    if (dart.library.io) 'storage_io.dart'
    if (dart.library.js_interop) 'storage_web.dart' as impl;

/// What is wrong with the backup, for Settings to tell; the words are in
/// `l10n.backup.problem`.
enum BackupProblem {
  /// The shared Documents folder could not be written, so the backup is in the
  /// app's own folder.
  inAppFolder,

  /// The backup file could not be written.
  notWritten,

  /// The backup folder does not answer.
  noAnswer,
}

/// Where the autosaved backup copy went.
class BackupResult {
  const BackupResult({required this.path, required this.savedAt, this.problem});

  /// Full path of the backup file (or a description on the web).
  final String path;
  final DateTime savedAt;

  /// Why the public location could not be used, when a fallback was taken.
  final BackupProblem? problem;
}

/// "2026-12-26", for file names.
String dayStamp(DateTime day) => day.toIso8601String().substring(0, 10);

final _head = RegExp(
    r'^\s*\{\s*"app"\s*:\s*"mufradat"\s*,\s*"schema"\s*:\s*\d+\s*,\s*"savedAt"\s*:\s*(\d+)\s*,');

/// The `savedAt` of a words document, read from the start of its [text]
/// without decoding it. Null if the text does not begin as this app writes it
/// or is cut short.
int? savedAtOf(String text) {
  if (!text.trimRight().endsWith('}')) return null;
  final match = _head.firstMatch(text);
  return match == null ? null : int.tryParse(match[1]!);
}

/// The copies of the user's words, in the order to try them.
enum DataCopy {
  /// The app's own copy, replaced on every save.
  primary,

  /// The one that [primary] replaced.
  previous,

  /// The backup where the user can reach it.
  backup,
}

/// Where the user's data lives.
///
/// Two documents: the words (large, with everything in it) and the settings
/// with the reading place (small, written far more often). The primary copy
/// of both is private to the app. The backup copy of the words is written to
/// a place the user can reach with a file manager, so it survives a broken or
/// reinstalled app.
///
/// A caller waits for one write to finish before it starts the next. Only the
/// backup goes its own way: reading, moving and writing it ([DataCopy.backup],
/// [writeBackup], [earlierBackup]) may go on beside what is done with the
/// private copies. These calls, [placeAside], [isThere], [makeReachable],
/// [copyReachable] and [backupLocation] go to a folder that other apps share,
/// which may be slow or never answer at all.
abstract class Storage {
  /// The platform's storage: files on Android, localStorage on the web.
  static Storage platform() => impl.createStorage();

  /// A saved copy of the words, or null if there is none. Throws if it is
  /// there and cannot be read as text.
  Future<String?> read([DataCopy copy = DataCopy.primary]);

  /// Replaces the primary copy, keeping the old one as [DataCopy.previous]
  /// where the platform has room for it.
  Future<void> write(String data);

  /// The settings document, or null if there is none.
  Future<String?> readSettings();

  /// Replaces the settings document.
  Future<void> writeSettings(String data);

  /// Moves a copy out of the way under [name] (without extension), beside its
  /// own place, so that no later write can touch it, and returns where it is
  /// now. A number is added if the name is taken. Null if there was nothing in
  /// it to keep. Throws if it cannot be moved.
  Future<String?> setAside(DataCopy copy, String name);

  /// Where [setAside] would put that copy now. Changes nothing.
  Future<String?> placeAside(DataCopy copy, String name);

  /// Whether there is a file at [path], which [placeAside] has named. Throws if
  /// that cannot be known now.
  Future<bool> isThere(String path);

  /// Moves a file that [setAside] has put away in private storage to where
  /// the user can reach it, and returns its new path, or [path] if there is no
  /// such place.
  Future<String> makeReachable(String path);

  /// Copies a saved copy of the words, byte for byte, into the app's private
  /// storage under [name] (without extension), where no later write touches
  /// it, and returns where that is. A number is added if the name is taken.
  /// Null if there is nothing in it to keep. Throws if it cannot be copied.
  Future<String?> keepCopy(DataCopy copy, String name);

  /// Puts a second copy of the file at [path], which [keepCopy] has made, where
  /// the user can reach it, and returns where that one is, or [path] if there
  /// is no such place. The file at [path] stays.
  Future<String> copyReachable(String path);

  /// Writes the backup copy. Returns null where there is no separate backup
  /// location (the web).
  Future<BackupResult?> writeBackup(String data);

  /// Where the backup is or will be written, for Settings. Null if there is
  /// no such place. Throws if that cannot be known now.
  Future<String?> backupLocation();

  /// The newest backup file in the place of the backups that this install may
  /// not open, or null: after a new install Android keeps the files of the
  /// earlier one from the app. The user can still pick it himself.
  Future<String?> earlierBackup();

  /// Fires when another window of the app has written a document (a second
  /// browser tab).
  Stream<ChangedElsewhere> get changedElsewhere;

  /// The words document as another window has left it since this one last read
  /// or wrote it, together with what this one saw then. Null if nobody else
  /// wrote it. Each change is returned once.
  Future<({String? base, String text})?> takeChanged();
}

/// Which document another window has written.
enum ChangedElsewhere { words, settings }

/// Keeps everything in memory. For tests and previews.
class MemoryStorage implements Storage {
  MemoryStorage([this.data]);

  String? data;
  String? previous;
  String? settings;
  String? backup;

  /// What [earlierBackup] finds.
  String? earlier;

  /// What [setAside] has kept, by name.
  final Map<String, String> kept = {};

  @override
  Future<String?> read([DataCopy copy = DataCopy.primary]) async => _text(copy);

  String? _text(DataCopy copy) => switch (copy) {
        DataCopy.primary => data,
        DataCopy.previous => previous,
        DataCopy.backup => backup,
      };

  @override
  Future<void> write(String data) async {
    previous = this.data ?? previous;
    this.data = data;
  }

  @override
  Future<String?> readSettings() async => settings;

  @override
  Future<void> writeSettings(String data) async => settings = data;

  @override
  Future<String?> setAside(DataCopy copy, String name) async {
    final text = _text(copy);
    switch (copy) {
      case DataCopy.primary:
        data = null;
      case DataCopy.previous:
        previous = null;
      case DataCopy.backup:
        backup = null;
    }
    if (text == null || text.isEmpty) return null;
    final free = _freeName(name);
    kept[free] = text;
    return free;
  }

  String _freeName(String name) {
    var free = '$name.json';
    for (var n = 2; kept.containsKey(free); n++) {
      free = '$name-$n.json';
    }
    return free;
  }

  @override
  Future<String?> placeAside(DataCopy copy, String name) async {
    final text = _text(copy);
    return text == null || text.isEmpty ? null : _freeName(name);
  }

  @override
  Future<bool> isThere(String path) async => kept.containsKey(path);

  @override
  Future<String> makeReachable(String path) async => path;

  @override
  Future<String?> keepCopy(DataCopy copy, String name) async {
    final text = _text(copy);
    if (text == null || text.isEmpty) return null;
    final free = _freeName(name);
    kept[free] = text;
    return free;
  }

  @override
  Future<String> copyReachable(String path) async => path;

  @override
  Future<BackupResult?> writeBackup(String data) async {
    backup = data;
    return BackupResult(path: 'memory', savedAt: DateTime.now());
  }

  @override
  Future<String?> backupLocation() async => 'memory';

  @override
  Future<String?> earlierBackup() async => earlier;

  @override
  Stream<ChangedElsewhere> get changedElsewhere => const Stream.empty();

  @override
  Future<({String? base, String text})?> takeChanged() async => null;
}
