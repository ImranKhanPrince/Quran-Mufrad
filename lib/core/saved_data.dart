import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'app_language.dart';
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
    throw const FormatException('This file is not an Iqra backup.');
  }
  if (decoded is Map<String, dynamic> &&
      decoded['app'] == 'mufradat' &&
      decoded['words'] is Map<String, dynamic>?) {
    return decoded;
  }
  throw const FormatException('This file is not an Iqra backup.');
}

/// When [document] was saved, in milliseconds; 0 if it does not say. Every
/// save has a higher one than the save before.
int savedAtIn(Map<String, dynamic> document) =>
    switch (document['savedAt']) { final num at => at.toInt(), _ => 0 };

/// What the user should be told of his words after a start, for Settings: what
/// was wrong with them, or, with [merged], that some were put together. Kept
/// until he has seen it, also over a restart.
@immutable
class RecoveryNotice {
  const RecoveryNotice({
    required this.from,
    this.keptAt,
    this.backupAt,
    this.backupUnread = false,
    this.records = 0,
    this.merged = 0,
    this.mergedCopy,
  });

  /// The copy the words were read from instead: [DataCopy.previous] or
  /// [DataCopy.backup]. [DataCopy.primary] if the save itself was fine except
  /// for some [records], or except that the backup, now at [backupAt], has
  /// changes that are not here or, with [backupUnread], could not be read. Null if no
  /// copy could be read, so that the app started without any words.
  final DataCopy? from;

  /// Where the damaged file was put, or null if there was none to move.
  final String? keptAt;

  /// Where the backup of before was put, because it may hold what is missing
  /// here. Null if it was not in danger.
  final String? backupAt;

  /// True if the backup is all that was wrong: it could not be read, and
  /// nobody knows what is in it.
  final bool backupUnread;

  /// The same notice with the backup moved to [path].
  RecoveryNotice withBackupAt(String path) => RecoveryNotice(
        from: from,
        keptAt: keptAt,
        backupAt: path,
        backupUnread: backupUnread,
        records: records,
      );

  /// Single records (words or notes) that could not be read. They stay in the
  /// saved document as they were.
  final int records;

  /// Words that the save had two or three times, because the dictionary did,
  /// and that are one word each now. Nothing was wrong then: [from] is
  /// [DataCopy.primary], and it is a notice of its own, which the store makes
  /// from what it keeps in the settings: [toJson] leaves both of these out.
  final int merged;

  /// With [merged]: where the file of before is kept as it was, or null if it
  /// could not be.
  final String? mergedCopy;

  Map<String, Object?> toJson() => {
        'from': from?.name,
        if (keptAt != null) 'keptAt': keptAt,
        if (backupAt != null) 'backupAt': backupAt,
        if (backupUnread) 'backupUnread': true,
        if (records > 0) 'records': records,
      };

  static RecoveryNotice? fromJson(Object? j) => switch (j) {
        final Map<String, dynamic> m => RecoveryNotice(
            from: DataCopy.values.asNameMap()[m['from']],
            keptAt: switch (m['keptAt']) { final String path => path, _ => null },
            backupAt: switch (m['backupAt']) { final String path => path, _ => null },
            backupUnread: m['backupUnread'] == true,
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
    this.from,
    this.settings,
    this.notice,
    required this.recovered,
    required this.backupUnread,
  });

  /// The words document, or null on first run (or if every copy is damaged).
  final Map<String, dynamic>? words;

  /// The copy that [words] was read from.
  final DataCopy? from;

  /// The settings document. Null on first run, if it is damaged, and for data
  /// written before it existed: the settings are then in [words].
  final Map<String, dynamic>? settings;

  /// What the user should be told, if [words] is not simply the last save.
  final RecoveryNotice? notice;

  /// True if [words] comes from another copy than the primary one, which
  /// should be written again soon.
  final bool recovered;

  /// True if the backup was needed and could not be read, or not in time. It
  /// is still in its place, and may be a better copy than [words].
  final bool backupUnread;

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

  /// The language the app will start in, as [UserStore.open] reads it.
  AppLanguage get language {
    for (final document in [settings, words]) {
      if (document?['settings'] case {'language': final String name}) {
        if (AppLanguage.values.asNameMap()[name] case final language?) return language;
      }
    }
    return const Settings().language;
  }

  /// The font the app will start in, as [UserStore.open] reads it.
  ArabicFont get arabicFont {
    for (final document in [settings, words]) {
      if (document?['settings'] case {'arabicFont': final String name}) {
        if (ArabicFont.values.asNameMap()[name] case final font?) return font;
      }
    }
    return const Settings().arabicFont;
  }

  /// The longest that the start waits for the shared folder, once for reading
  /// the backup and once for moving damaged files there. The backup may be the
  /// only copy of the words, so giving up early is worse than waiting.
  static const Duration _patience = Duration(seconds: 12);

  /// Reads the words, and moves damaged copies out of the way of the next
  /// save. Never throws. It needs the shared folder only if the save is missing
  /// or damaged, and then waits for it no longer than [patience] each time.
  ///
  /// The save itself is taken if it can be read. If not, the other two copies
  /// are both read and the one saved last is taken: the backup is usually
  /// newer than the copy the last save replaced, and taking the older one
  /// would lose the words collected in between, for good once the backup is
  /// written again.
  static Future<SavedData> read(
    Storage storage, {
    DateTime Function() clock = DateTime.now,
    @visibleForTesting Duration patience = _patience,
  }) async {
    final settings = _readSettings(storage);
    Map<String, dynamic>? words;
    DataCopy? from;
    final damaged = <DataCopy>[];
    for (final copy in DataCopy.values) {
      try {
        final reading = storage.read(copy);
        final text =
            await (copy == DataCopy.backup ? reading.timeout(patience) : reading);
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

    // The backup stays where the user knows it to be, until the store has a
    // better one to put there.
    final backupUnread = damaged.remove(DataCopy.backup);
    final keptAt = await _keep(storage, damaged, 'mufradat-damaged-${dayStamp(clock())}')
        .timeout(patience, onTimeout: () => null);
    final recovered = from != null && from != DataCopy.primary;
    return SavedData._(
      words: words,
      from: from,
      settings: await settings,
      recovered: recovered,
      backupUnread: backupUnread,
      notice: recovered || damaged.isNotEmpty || backupUnread
          ? RecoveryNotice(
              from: from,
              keptAt: keptAt,
              backupUnread: from == null && damaged.isEmpty,
            )
          : null,
    );
  }

  /// Sets the [damaged] copies aside under [name], and returns where the first
  /// of them is. All of them are out of the way of the next save before the
  /// first goes to the shared folder, which may take long.
  static Future<String?> _keep(Storage storage, List<DataCopy> damaged, String name) async {
    final kept = <String>[];
    for (final copy in damaged) {
      try {
        if (await storage.setAside(copy, name) case final path?) kept.add(path);
      } catch (e) {
        debugPrint('Mufradat: the ${copy.name} copy could not be moved: $e');
      }
    }
    String? first;
    for (var path in kept) {
      try {
        path = await storage.makeReachable(path);
      } catch (e) {
        debugPrint('Mufradat: $path stays there: $e');
      }
      first ??= path;
    }
    return first;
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
