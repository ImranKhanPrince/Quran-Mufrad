import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'quran_script.dart';
import 'storage.dart';
import 'user_store.dart' show Settings;

/// Parses a Mufradat document: a save, a backup or an exported copy. Throws
/// [FormatException] if [text] is anything else.
Map<String, dynamic> decodeDocument(String text) {
  final Object? decoded;
  try {
    decoded = jsonDecode(text);
  } on FormatException {
    throw const FormatException('This file is not a Mufradat backup.');
  }
  if (decoded is Map<String, dynamic> &&
      decoded['app'] == 'mufradat' &&
      decoded['words'] is Map<String, dynamic>?) {
    return decoded;
  }
  throw const FormatException('This file is not a Mufradat backup.');
}

/// When [document] was saved, in milliseconds; 0 if it does not say. Every
/// save has a higher one than the save before.
int savedAtIn(Map<String, dynamic> document) =>
    switch (document['savedAt']) { final num at => at.toInt(), _ => 0 };

/// What was wrong with the saved words when the app started, for Settings.
/// Kept until the user has seen it, also over a restart.
@immutable
class RecoveryNotice {
  const RecoveryNotice({required this.from, this.keptAt, this.backupAt, this.records = 0});

  /// The copy the words were read from instead: [DataCopy.previous] or
  /// [DataCopy.backup]. [DataCopy.primary] if the save itself was fine except
  /// for some [records], or except that the backup, now at [backupAt], was
  /// newer and has more. Null if no copy could be read, so that the app
  /// started without any words.
  final DataCopy? from;

  /// Where the damaged file was put, or null if there was none to move.
  final String? keptAt;

  /// Where the backup of before was put, because it may hold what is missing
  /// here. Null if it was not in danger.
  final String? backupAt;

  /// The same notice with the backup moved to [path].
  RecoveryNotice withBackupAt(String path) =>
      RecoveryNotice(from: from, keptAt: keptAt, backupAt: path, records: records);

  /// Single records (words or notes) that could not be read. They stay in the
  /// saved document as they were.
  final int records;

  Map<String, Object?> toJson() => {
        'from': from?.name,
        if (keptAt != null) 'keptAt': keptAt,
        if (backupAt != null) 'backupAt': backupAt,
        if (records > 0) 'records': records,
      };

  static RecoveryNotice? fromJson(Object? j) => switch (j) {
        final Map<String, dynamic> m => RecoveryNotice(
            from: DataCopy.values.asNameMap()[m['from']],
            keptAt: switch (m['keptAt']) { final String path => path, _ => null },
            backupAt: switch (m['backupAt']) { final String path => path, _ => null },
            records: switch (m['records']) { final int n => n, _ => 0 },
          ),
        _ => null,
      };
}

/// The saved documents, read and decoded but not yet matched with the Quran
/// data. Reading can therefore start before that data is there:
///
/// ```dart
/// final storage = Storage.platform();
/// final saved = SavedData.read(storage);
/// final repo = await QuranRepo.load();
/// final store = await UserStore.open(repo: repo, storage: storage, saved: saved);
/// ```
class SavedData {
  const SavedData._({
    this.words,
    this.settings,
    this.notice,
    required this.recovered,
    required this.backupDamaged,
  });

  /// The words document, or null on first run (or if every copy is damaged).
  final Map<String, dynamic>? words;

  /// The settings document. Null on first run, if it is damaged, and for data
  /// written before it existed: the settings are then in [words].
  final Map<String, dynamic>? settings;

  /// What the user should be told, if [words] is not simply the last save.
  final RecoveryNotice? notice;

  /// True if [words] comes from another copy than the primary one, which
  /// should be written again soon.
  final bool recovered;

  /// True if the backup was read and is damaged. It is still in its place, and
  /// must be set aside before the next backup.
  final bool backupDamaged;

  /// The surah the reader will open at.
  int get lastSurah {
    for (final document in [settings, words]) {
      if (document?['settings'] case {'lastSurah': final int surah}
          when surah >= 1 && surah <= 114) {
        return surah;
      }
    }
    return 1;
  }

  /// The font the app will start in, as [UserStore.open] reads it.
  ArabicFont get arabicFont {
    final saved = (settings ?? words)?['settings'];
    return ArabicFont.values.asNameMap()[saved is Map ? saved['arabicFont'] : null] ??
        const Settings().arabicFont;
  }

  /// Reads the words, and moves damaged copies out of the way of the next
  /// save. Never throws.
  ///
  /// The save itself is taken if it can be read. If not, the other two copies
  /// are both read and the one saved last is taken: the backup is usually
  /// newer than the copy the last save replaced, and taking the older one
  /// would lose the words collected in between, for good once the backup is
  /// written again.
  static Future<SavedData> read(Storage storage, {DateTime Function() clock = DateTime.now}) async {
    final settings = _readSettings(storage);
    Map<String, dynamic>? words;
    DataCopy? from;
    final damaged = <DataCopy>[];
    for (final copy in DataCopy.values) {
      try {
        final text = await storage.read(copy);
        if (text == null) continue;
        final document = decodeDocument(text);
        if (document['words'] == null) throw const FormatException('No words in it.');
        if (words == null || savedAtIn(document) > savedAtIn(words)) {
          words = document;
          from = copy;
        }
        if (copy == DataCopy.primary) break;
      } catch (e) {
        debugPrint('Mufradat: the ${copy.name} copy is unreadable: $e');
        damaged.add(copy);
      }
    }

    String? keptAt;
    for (final copy in damaged) {
      // The backup stays where the user knows it to be, until the store has a
      // better one to put there.
      if (copy == DataCopy.backup) continue;
      try {
        final path = await storage.setAside(copy, 'mufradat-damaged-${dayStamp(clock())}');
        keptAt ??= path;
      } catch (e) {
        debugPrint('Mufradat: the ${copy.name} copy could not be moved: $e');
      }
    }

    final recovered = from != null && from != DataCopy.primary;
    return SavedData._(
      words: words,
      settings: await settings,
      recovered: recovered,
      backupDamaged: damaged.contains(DataCopy.backup),
      notice: recovered || damaged.isNotEmpty ? RecoveryNotice(from: from, keptAt: keptAt) : null,
    );
  }

  static Future<Map<String, dynamic>?> _readSettings(Storage storage) async {
    try {
      final text = await storage.readSettings();
      if (text == null) return null;
      return jsonDecode(text) as Map<String, dynamic>;
    } catch (e) {
      debugPrint('Mufradat: the settings are unreadable: $e');
      return null;
    }
  }
}
