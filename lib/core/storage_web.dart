import 'package:web/web.dart' as web;

import 'storage.dart';

Storage createStorage() => WebStorage();

/// Browser storage: two localStorage entries. There is no separate backup
/// location in a browser; the user exports a file from Settings instead.
///
/// Every tab of the browser shares the entries, so each tab remembers what it
/// saw last and can tell when another one has written.
class WebStorage implements Storage {
  static const _key = 'mufradat.json';
  static const _settingsKey = 'mufradat-settings.json';

  /// The words document as this tab last read or wrote it.
  String? _seen;

  web.Storage get _local => web.window.localStorage;

  @override
  Future<String?> read([DataCopy copy = DataCopy.primary]) async {
    // The browser replaces an entry as a whole, so there is no use for a
    // previous copy, which would take up half of the few megabytes allowed.
    if (copy != DataCopy.primary) return null;
    return _seen = _get(_key);
  }

  @override
  Future<void> write(String data) async {
    _local.setItem(_key, data);
    _seen = data;
  }

  @override
  Future<String?> readSettings() async => _get(_settingsKey);

  @override
  Future<void> writeSettings(String data) async => _local.setItem(_settingsKey, data);

  /// Null also where the browser denies all storage. The first write then
  /// fails, and the user is told.
  String? _get(String key) {
    try {
      return _local.getItem(key);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<String?> setAside(DataCopy copy, String name) async {
    final text = copy == DataCopy.primary ? _get(_key) : null;
    if (text == null) return null;
    String? kept;
    if (text.isNotEmpty) {
      kept = '$name.json';
      for (var n = 2; _get(kept!) != null; n++) {
        kept = '$name-$n.json';
      }
    }
    // Removed first: there may not be room for it twice.
    _local.removeItem(_key);
    if (kept != null) {
      try {
        _local.setItem(kept, text);
      } catch (_) {
        _local.setItem(_key, text);
        rethrow;
      }
    }
    _seen = null;
    return kept;
  }

  @override
  Future<String?> placeAside(DataCopy copy, String name) async => null;

  @override
  Future<bool> isThere(String path) async => _get(path) != null;

  @override
  Future<String> makeReachable(String path) async => path;

  /// Another entry of the browser's storage. Throws if there is no room.
  @override
  Future<String?> keepCopy(DataCopy copy, String name) async {
    final text = copy == DataCopy.primary ? _get(_key) : null;
    if (text == null || text.isEmpty) return null;
    var kept = '$name.json';
    for (var n = 2; _get(kept) != null; n++) {
      kept = '$name-$n.json';
    }
    _local.setItem(kept, text);
    return kept;
  }

  @override
  Future<String> copyReachable(String path) async => path;

  @override
  Future<BackupResult?> writeBackup(String data) async => null;

  @override
  Future<String?> backupLocation() async => null;

  @override
  Future<String?> earlierBackup() async => null;

  @override
  Stream<ChangedElsewhere> get changedElsewhere =>
      web.EventStreamProviders.storageEvent
          .forTarget(web.window)
          .map((event) => switch (event.key) {
                _key => ChangedElsewhere.words,
                _settingsKey => ChangedElsewhere.settings,
                _ => null,
              })
          .where((document) => document != null)
          .cast<ChangedElsewhere>();

  @override
  Future<({String? base, String text})?> takeChanged() async {
    final text = _get(_key);
    final base = _seen;
    if (text == null || text == base) return null;
    _seen = text;
    return (base: base, text: text);
  }
}
