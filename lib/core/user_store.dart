import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../l10n/l10n.dart' show l10n;
import 'app_language.dart';
import 'models.dart';
import 'quran_repo.dart';
import 'quran_script.dart';
import 'review_log.dart';
import 'saved_data.dart';
import 'scheduler.dart';
import 'storage.dart';

/// Where a dictionary word stands for the user.
enum WordStatus {
  /// Never touched.
  none,

  /// Collected and in the revision queue.
  learning,

  /// Retired from the queue by the user.
  remembered,
}

/// The three things the user tracks about a word.
enum Flag { root, family, meaning }

/// Everything the UI needs to draw the state of one dictionary word.
/// Immutable and cheap to compare.
@immutable
class WordMark {
  const WordMark({
    this.status = WordStatus.none,
    this.root = false,
    this.family = false,
    this.meaning = false,
    this.rootApplicable = false,
    this.familyApplicable = false,
    this.familiarRoot = false,
  });

  /// State of a word that cannot be collected (no dictionary form).
  static const WordMark empty = WordMark();

  final WordStatus status;

  /// "I can tell which root this word comes from."
  final bool root;

  /// "I know its family (verb form)."
  final bool family;

  /// "I know what it means."
  final bool meaning;

  /// False for words with no root (particles, pronouns): show the root flag
  /// as not applicable.
  final bool rootApplicable;

  /// False for words with no verb form: show the family flag as not
  /// applicable.
  final bool familyApplicable;

  /// True when the user has the root flag on some word of this root. On an
  /// uncollected word this is the quiet "you have met this root" hint.
  final bool familiarRoot;

  bool get collected => status != WordStatus.none;
  bool get learning => status == WordStatus.learning;
  bool get remembered => status == WordStatus.remembered;

  bool knows(Flag f) => switch (f) {
        Flag.root => root,
        Flag.family => family,
        Flag.meaning => meaning,
      };

  bool applicable(Flag f) => switch (f) {
        Flag.root => rootApplicable,
        Flag.family => familyApplicable,
        Flag.meaning => true,
      };

  /// True when every applicable flag is set.
  bool get allKnown =>
      meaning && (root || !rootApplicable) && (family || !familyApplicable);

  @override
  bool operator ==(Object other) =>
      other is WordMark &&
      other.status == status &&
      other.root == root &&
      other.family == family &&
      other.meaning == meaning &&
      other.rootApplicable == rootApplicable &&
      other.familyApplicable == familyApplicable &&
      other.familiarRoot == familiarRoot;

  @override
  int get hashCode => Object.hash(
      status, root, family, meaning, rootApplicable, familyApplicable, familiarRoot);
}

/// The saved record of one collected dictionary word. Immutable snapshot.
@immutable
class WordEntry {
  const WordEntry({
    required this.lemma,
    required this.status,
    required this.root,
    required this.family,
    required this.meaning,
    required this.note,
    required this.sources,
    required this.addedAt,
    required this.updatedAt,
    required this.sched,
  });

  final Lemma lemma;
  final WordStatus status;
  final bool root;
  final bool family;
  final bool meaning;

  /// The user's "how it morphed" note for this word.
  final String note;

  /// Where the user collected it, most recent first (at most five).
  final List<WordLoc> sources;

  /// Milliseconds since the epoch.
  final int addedAt;
  final int updatedAt;
  final Sched sched;

  WordEntry _copy({
    WordStatus? status,
    bool? root,
    bool? family,
    bool? meaning,
    String? note,
    List<WordLoc>? sources,
    int? updatedAt,
    Sched? sched,
  }) =>
      WordEntry(
        lemma: lemma,
        status: status ?? this.status,
        root: root ?? this.root,
        family: family ?? this.family,
        meaning: meaning ?? this.meaning,
        note: note ?? this.note,
        sources: sources ?? this.sources,
        addedAt: addedAt,
        updatedAt: updatedAt ?? this.updatedAt,
        sched: sched ?? this.sched,
      );
}

/// How many places a word keeps.
const int _placesKept = 5;

/// The one record of a word that was saved under two or three keys, because
/// the dictionary had it more than once ([QuranRepo.movedKeys]). Each of the
/// [records], which are records of one word, says whether its key is the one
/// that [stays].
///
/// Where some are remembered and some still learning, the word follows the
/// record that was changed last. If that is a remembered one (or they were
/// changed at the same moment), the word is remembered and has every mark.
/// If it is a learning one, the word is learning, and its marks and review
/// record are put together from the learning records alone: a word that he
/// put back into revision, or collected or worked on after its other entry
/// was retired, stays in revision exactly as it was there.
///
/// Among the records that so have a say, the one that was reviewed last
/// (never counts as never; then the one changed last; then the one under the
/// key that stays) leads: the review record is its, whole, and so are its
/// marks. A mark of another is kept if that one was changed since the leading
/// record was reviewed, or if none was ever reviewed, which also leaves the
/// word due as early as any of them. Places come from the record changed last
/// first; notes are all kept, that of the record collected first on top.
///
/// The order of [records] does not matter, and putting the result together
/// with any of them once more changes nothing.
@visibleForTesting
WordEntry putTogether(List<({WordEntry entry, bool stays})> records) {
  int known(WordEntry e) => (e.root ? 1 : 0) + (e.family ? 1 : 0) + (e.meaning ? 1 : 0);
  int leading(({WordEntry entry, bool stays}) a, ({WordEntry entry, bool stays}) b) {
    for (final order in [
      b.entry.sched.last.compareTo(a.entry.sched.last),
      b.entry.updatedAt.compareTo(a.entry.updatedAt),
      (b.stays ? 1 : 0) - (a.stays ? 1 : 0),
      // Beyond that any order that is always the same. With more marks first,
      // a result comes before a source of its own that ties with it.
      known(b.entry) - known(a.entry),
    ]) {
      if (order != 0) return order;
    }
    return UserStore._encode(a.entry).compareTo(UserStore._encode(b.entry));
  }

  final ranked = [for (final record in [...records]..sort(leading)) record.entry];
  /// [ranked], in this order where [compare] tells them apart.
  List<WordEntry> by(int Function(WordEntry a, WordEntry b) compare) {
    final rank = {for (final (i, e) in ranked.indexed) e: i};
    return [...ranked]..sort((a, b) {
        final order = compare(a, b);
        return order != 0 ? order : rank[a]!.compareTo(rank[b]!);
      });
  }

  final learning = ranked.where((e) => e.status == WordStatus.learning);
  final remembered = ranked.where((e) => e.status == WordStatus.remembered);
  // When the word was last given a remembered state, as far as is known.
  final retired = remembered.fold(0, (at, e) => math.max(at, e.updatedAt));
  // A learning record that was changed after that is the later word on it:
  // put back into revision, or collected or worked on since.
  final status = remembered.isEmpty || learning.any((e) => e.updatedAt > retired)
      ? WordStatus.learning
      : WordStatus.remembered;
  // A word that he retired has every mark that applies to it.
  final retiredOver = status == WordStatus.remembered && learning.isNotEmpty;

  // The records that have a say in the marks and the review record: of a word
  // that stays in revision beside a retired entry, the learning ones alone,
  // so that it is there as it was (a mark he took off is not set again).
  final speaking = status == WordStatus.learning ? learning.toList() : ranked;
  final first = speaking.first;
  final reviewed = first.sched.last;
  bool marked(bool Function(WordEntry e) has) =>
      has(first) || speaking.any((e) => has(e) && (reviewed == 0 || e.updatedAt > reviewed));

  final sched = first.sched;
  var note = '';
  for (final e in by((a, b) => a.addedAt.compareTo(b.addedAt))) {
    if (e.note.isEmpty) continue;
    note = note.isEmpty ? e.note : UserStore._joinNotes(note, e.note);
  }
  return WordEntry(
    lemma: first.lemma,
    status: status,
    root: retiredOver ? first.lemma.hasRoot : marked((e) => e.root),
    family: retiredOver ? first.lemma.hasFamily : marked((e) => e.family),
    meaning: retiredOver || marked((e) => e.meaning),
    note: note,
    sources: {
      for (final e in by((a, b) => b.updatedAt.compareTo(a.updatedAt))) ...e.sources,
    }.take(_placesKept).toList(),
    addedAt: ranked.map((e) => e.addedAt).reduce(math.min),
    updatedAt: ranked.map((e) => e.updatedAt).reduce(math.max),
    sched: reviewed != 0
        ? sched
        : Sched(
            box: sched.box,
            due: speaking.map((e) => e.sched.due).reduce(math.min),
            reviews: sched.reviews,
            lapses: sched.lapses,
            last: sched.last,
          ),
  );
}

/// That some words of a save were put together at a start, kept in the
/// settings document: what the user is told until he has read it, and where
/// the file of before is.
class _Merged {
  _Merged({
    required this.words,
    required this.of,
    this.kept,
    this.shared = false,
    this.read = false,
  });

  /// How many words had two or three records.
  final int words;

  /// The `savedAt` of the file they were read from. A start that finds the
  /// same file again, because they could not be saved as one, keeps no second
  /// copy of it.
  final int of;

  /// Where the copy of that file is, or null if none could be made.
  final String? kept;

  /// Whether [kept] is where the user can reach it.
  final bool shared;

  /// The user has read the telling.
  final bool read;

  /// What to tell, or null once he has read it.
  late final RecoveryNotice? notice = read
      ? null
      : RecoveryNotice(from: DataCopy.primary, merged: words, mergedCopy: kept);

  _Merged copyWith({String? kept, bool? shared, bool? read}) => _Merged(
        words: words,
        of: of,
        kept: kept ?? this.kept,
        shared: shared ?? this.shared,
        read: read ?? this.read,
      );

  Map<String, Object?> toJson() => {
        'words': words,
        'of': of,
        if (kept != null) 'kept': kept,
        if (shared) 'shared': true,
        if (read) 'read': true,
      };

  static _Merged? fromJson(Object? j) => switch (j) {
        {'words': final int words, 'of': final int of} when words > 0 => _Merged(
            words: words,
            of: of,
            kept: switch (j['kept']) { final String path => path, _ => null },
            shared: j['shared'] == true,
            read: j['read'] == true,
          ),
        _ => null,
      };
}

enum AppTheme { system, light, dark }

/// User preferences. Immutable; change through [UserStore.updateSettings].
@immutable
class Settings {
  const Settings({
    AppLanguage? language,
    this.theme = AppTheme.system,
    this.arabicScale = 1.0,
    this.arabicFont = ArabicFont.madinah,
    this.showTranslation = true,
    this.showGloss = false,
    this.selfTest = true,
    this.collectOnTap = true,
    this.pieceMeanings = false,
    this.sessionLength = 5,
    this.lastSurah = 1,
    this.lastAyah = 1,
  }) : _language = language;

  /// Null where nothing says: a `const` cannot have a variable as its default.
  final AppLanguage? _language;

  /// The language of the app's text and of the meanings.
  AppLanguage get language => _language ?? defaultAppLanguage;

  final AppTheme theme;

  /// Multiplier on Arabic text size, 0.8 – 1.6.
  final double arabicScale;

  /// The type of the words of the Quran. What is on screen is
  /// `AppScope.of(context).script`, which follows once the font is loaded.
  final ArabicFont arabicFont;

  /// Show the verse translation under each ayah.
  final bool showTranslation;

  /// Show the English gloss under each word.
  final bool showGloss;

  /// Hide root, family and meaning in the word panel until tapped.
  final bool selfTest;

  /// Tapping an uncollected word in the reader also collects it.
  final bool collectOnTap;

  /// Show what each harf and pronoun means in the breakdown of a word.
  final bool pieceMeanings;

  /// The session length last chosen on the Revise start screen.
  final int sessionLength;

  /// Where the reader was last left.
  final int lastSurah;
  final int lastAyah;

  Settings copyWith({
    AppLanguage? language,
    AppTheme? theme,
    double? arabicScale,
    ArabicFont? arabicFont,
    bool? showTranslation,
    bool? showGloss,
    bool? selfTest,
    bool? collectOnTap,
    bool? pieceMeanings,
    int? sessionLength,
    int? lastSurah,
    int? lastAyah,
  }) =>
      Settings(
        language: language ?? _language,
        theme: theme ?? this.theme,
        arabicScale: (arabicScale ?? this.arabicScale).clamp(0.8, 1.6),
        arabicFont: arabicFont ?? this.arabicFont,
        showTranslation: showTranslation ?? this.showTranslation,
        showGloss: showGloss ?? this.showGloss,
        selfTest: selfTest ?? this.selfTest,
        collectOnTap: collectOnTap ?? this.collectOnTap,
        pieceMeanings: pieceMeanings ?? this.pieceMeanings,
        sessionLength: sessionLength ?? this.sessionLength,
        lastSurah: lastSurah ?? this.lastSurah,
        lastAyah: lastAyah ?? this.lastAyah,
      );

  Map<String, Object?> _toJson() => {
        'language': language.name,
        'theme': theme.name,
        'arabicScale': arabicScale,
        'arabicFont': arabicFont.name,
        'showTranslation': showTranslation,
        'showGloss': showGloss,
        'selfTest': selfTest,
        'collectOnTap': collectOnTap,
        'pieceMeanings': pieceMeanings,
        'sessionLength': sessionLength,
        'lastSurah': lastSurah,
        'lastAyah': lastAyah,
      };

  /// Reads what it can: a value that is missing or of the wrong type stays as
  /// it is [here]. That is the default at a start. With settings from another
  /// window or from a file it is what the app has now: one of an older version
  /// does not know every setting, and must not reset those.
  static Settings _fromJson(Object? j, {Settings here = const Settings()}) {
    if (j is! Map<String, dynamic>) return here;
    return here.copyWith(
      language: AppLanguage.values.asNameMap()[j['language']],
      theme: AppTheme.values.asNameMap()[j['theme']],
      arabicScale: _as<num>(j['arabicScale'])?.toDouble(),
      arabicFont: ArabicFont.values.asNameMap()[j['arabicFont']],
      showTranslation: _as(j['showTranslation']),
      showGloss: _as(j['showGloss']),
      selfTest: _as(j['selfTest']),
      collectOnTap: _as(j['collectOnTap']),
      pieceMeanings: _as(j['pieceMeanings']),
      sessionLength: _as(j['sessionLength']),
      lastSurah: _as(j['lastSurah']),
      lastAyah: _as(j['lastAyah']),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Settings &&
      other.language == language &&
      other.theme == theme &&
      other.arabicScale == arabicScale &&
      other.arabicFont == arabicFont &&
      other.showTranslation == showTranslation &&
      other.showGloss == showGloss &&
      other.selfTest == selfTest &&
      other.collectOnTap == collectOnTap &&
      other.pieceMeanings == pieceMeanings &&
      other.sessionLength == sessionLength &&
      other.lastSurah == lastSurah &&
      other.lastAyah == lastAyah;

  @override
  int get hashCode => Object.hash(language, theme, arabicScale, arabicFont, showTranslation,
      showGloss, selfTest, collectOnTap, pieceMeanings, sessionLength, lastSurah, lastAyah);
}

/// [value] if it is a [T], otherwise null.
T? _as<T extends Object>(Object? value) => value is T ? value : null;

/// What one revision session achieved, for the summary's "compared with
/// last time" line. Each pair is "recalled" out of "words the flag applies to".
@immutable
class SessionStats {
  const SessionStats({
    required this.words,
    required this.rootKnown,
    required this.rootOf,
    required this.familyKnown,
    required this.familyOf,
    required this.meaningKnown,
    required this.meaningOf,
    required this.at,
  });

  /// Words graded (skipped words are not counted).
  final int words;
  final int rootKnown;
  final int rootOf;
  final int familyKnown;
  final int familyOf;
  final int meaningKnown;
  final int meaningOf;

  /// When the session ended, milliseconds since the epoch.
  final int at;

  /// Share of all applicable flags recalled, 0 – 1.
  double get score {
    final total = rootOf + familyOf + meaningOf;
    return total == 0 ? 0 : (rootKnown + familyKnown + meaningKnown) / total;
  }

  Map<String, Object?> _toJson() => {
        'w': words, 'r': rootKnown, 'ro': rootOf, 'f': familyKnown, 'fo': familyOf,
        'm': meaningKnown, 'mo': meaningOf, 'at': at,
      };

  static SessionStats? _fromJson(Object? j) => j is! Map<String, dynamic>
      ? null
      : SessionStats(
          words: _as(j['w']) ?? 0,
          rootKnown: _as(j['r']) ?? 0,
          rootOf: _as(j['ro']) ?? 0,
          familyKnown: _as(j['f']) ?? 0,
          familyOf: _as(j['fo']) ?? 0,
          meaningKnown: _as(j['m']) ?? 0,
          meaningOf: _as(j['mo']) ?? 0,
          at: _as(j['at']) ?? 0,
        );
}

/// What is wrong with the autosaved backup, for Settings to tell.
enum BackupProblem {
  /// The shared folder could not be written: the backup is in the app's own
  /// folder, which does not outlive the app.
  inAppFolder,

  /// Something in the backup folder takes too long.
  folderSlow,

  /// The backup file could not be written.
  notWritten,
}

/// State of the autosaved backup, for Settings.
@immutable
class BackupStatus {
  const BackupStatus({
    this.supported = true,
    this.path,
    this.written = false,
    this.savedAt,
    this.problem,
  });

  /// False on the web, where there is no file to autosave to.
  final bool supported;

  /// Where the backup file is (or will be) written.
  final String? path;

  /// Whether the file at [path] is known to be there. False until it has been
  /// looked at, and while it is missing or older than the words.
  final bool written;

  /// When it was last written in this session, or null if not yet.
  final DateTime? savedAt;

  /// A problem the user should know about, or null.
  final BackupProblem? problem;

  /// What [problem] tells the user, in the language the app is in. Made anew
  /// on every call, so that it follows a change of language.
  String? get error => switch (problem) {
        null => null,
        BackupProblem.inAppFolder => l10n.backup.backupInAppFolder,
        BackupProblem.folderSlow => l10n.backup.backupFolderSlow,
        BackupProblem.notWritten => l10n.backup.backupNotWritten,
      };

  BackupStatus _with({String? path, required bool written, required BackupProblem? problem}) =>
      BackupStatus(
        supported: supported,
        path: path ?? this.path,
        written: written,
        savedAt: savedAt,
        problem: problem,
      );
}

/// The user's words, notes and settings, with autosave.
///
/// Reads are synchronous. Every change is saved to the app's private storage
/// a moment later, and changed words are mirrored to a backup file the user
/// can reach.
///
/// A word is saved under its key. Some keys are gone, since the dictionary had
/// their words twice ([QuranRepo.movedKeys]): every document is read with
/// them, and nothing is written with them.
///
/// The words document holds everything and is written when words or notes
/// change. The settings, with the reading place, also have a small document
/// of their own, so that reading on never rewrites the words. These writes run
/// one after another; see [_write]. What is done in the shared folder of the
/// backup runs beside them, see [_share]: a call there can take long or never
/// come back, and must not keep the words from being saved.
class UserStore {
  UserStore._(this.repo, this._storage, this._clock, this._autosave) {
    _notice.addListener(_show);
    _merged.addListener(_show);
  }

  static const int schema = 1;

  static const Duration _saveDelay = Duration(milliseconds: 1500);
  static const Duration _settingsDelay = Duration(milliseconds: 800);
  static const Duration _backupDelay = Duration(seconds: 30);
  static const Duration _retryDelay = Duration(seconds: 15);

  /// Until the backup is looked at: the first screen comes first.
  static const Duration _lookDelay = Duration(seconds: 1);

  /// The longest that saving the words waits for the first look at the backup.
  static const Duration _lookTimeout = Duration(seconds: 3);

  /// When something in the shared folder takes too long: Settings says so, and
  /// what the backup does not depend on is given up.
  static const Duration _slowAfter = Duration(seconds: 10);

  /// The longest that [flush] waits for the backup.
  static const Duration _flushTimeout = Duration(seconds: 3);

  final QuranRepo repo;
  final Storage _storage;
  final DateTime Function() _clock;
  final bool _autosave;

  final Map<int, WordEntry> _entries = {};
  final Map<String, Object?> _orphans = {}; // saved words this data build lacks
  final Map<String, Map<String, Object?>> _unreadable = {}; // damaged records, by section
  final Map<String, String> _rootNotes = {};
  final Map<int, String> _familyNotes = {};
  final ReviewLog _log = ReviewLog();
  final Map<int, int> _rootKnown = {}; // root id -> words with the root flag
  final Map<int, ValueNotifier<WordMark>> _marks = {};
  final _changes = _Signal();
  final ValueNotifier<Settings> _settings = ValueNotifier(const Settings());
  final ValueNotifier<BackupStatus> _backup = ValueNotifier(const BackupStatus());
  final ValueNotifier<bool> _saveFailed = ValueNotifier(false);
  /// What was wrong at the start, and what was put together then; [notice]
  /// shows one of them, see [_show].
  final ValueNotifier<RecoveryNotice?> _notice = ValueNotifier(null);
  final ValueNotifier<_Merged?> _merged = ValueNotifier(null);
  final ValueNotifier<RecoveryNotice?> _shown = ValueNotifier(null);
  final ValueNotifier<String?> _earlierBackup = ValueNotifier(null);

  /// The keys of the words that may have been saved under other keys too.
  late final Set<String> _twins = repo.movedKeys.values.toSet();

  /// The keys that went, in the dictionary of the last store that was opened:
  /// the app has one. [inspectBackup] counts with them.
  static Map<String, String> _movedKeys = const {};

  SessionStats? _lastSession;

  /// When the words last changed, as far as known: decides whose note comes
  /// first when two are joined.
  int _changedAt = 0;

  // Read by lists on every build, so kept until the next change.
  List<WordEntry>? _sorted;
  List<({RootInfo root, List<WordEntry> words})>? _byRoot;
  ({int learning, int remembered})? _counts;

  /// Reads the saved data. [autosave] off means nothing is saved until
  /// [flush] is called (use that in tests: no timers are created).
  ///
  /// If the last save is damaged, the next best copy is taken and [notice]
  /// says so. [saved] is for a caller that has started [SavedData.read] on
  /// the same [storage] earlier.
  static Future<UserStore> open({
    required QuranRepo repo,
    Storage? storage,
    Future<SavedData>? saved,
    DateTime Function()? clock,
    bool autosave = true,
  }) async {
    final store =
        UserStore._(repo, storage ?? Storage.platform(), clock ?? DateTime.now, autosave);
    _movedKeys = repo.movedKeys;
    final data = await (saved ?? SavedData.read(store._storage, clock: store._clock));
    final content = data.words == null ? null : _Content.of(repo, data.words!);
    // Before [_start], which is the first that may write anything.
    final merged = await store._keepBeforeMerging(data, content);
    store._start(data, content, merged);
    return store;
  }

  /// What is to be told of words that had two records and are one now. If the
  /// file of this start has some, a copy of it is kept as it is, before
  /// anything is written over it. Else it is what an earlier start left to be
  /// told, if anything.
  Future<_Merged?> _keepBeforeMerging(SavedData saved, _Content? content) async {
    final told = _Merged.fromJson(saved.settings?['merged']);
    if (content == null || content.merged == 0) return told;
    // An earlier start could not save them as one: it is the same file.
    final again = told != null && told.of == content.savedAt;
    if (again && told.kept != null) return told;
    String? kept;
    try {
      // It goes to private storage: the shared folder is not needed now.
      kept = await _storage
          .keepCopy(saved.from!, 'mufradat-before-merging-${dayStamp(_clock())}')
          .timeout(_slowAfter);
    } catch (e) {
      debugPrint('Mufradat: the words of before could not be kept: $e');
    }
    _tellFirst = true;
    return _Merged(
      words: content.merged,
      of: content.savedAt,
      kept: kept,
      read: again && told.read,
    );
  }

  void _start(SavedData saved, _Content? content, _Merged? merged) {
    var notice = saved.notice;
    var damaged = false;
    if (content == null) {
      _past = [_Past(_Content()..savedAt = -1, missed: saved.backupUnread)];
    } else {
      _replaceWords(content);
      _past = [...content.past, _Past(content, missed: saved.backupUnread)];
      // The first one says how old a backup must be to have nothing new.
      if (_past.length > _pastLimit) _past.removeAt(1);
      _savedAt = content.savedAt;
      if (saved.recovered) {
        // With a clock that was set back, the lost save was only a little later
        // than this copy. No other save may get its time: a backup may name it.
        _savedAt += 1000;
      } else {
        _primaryAt = content.savedAt;
      }
      _settings.value = _sane(content.settings);
      if (content.damaged > 0) {
        damaged = true;
        notice = RecoveryNotice(
          from: notice == null ? DataCopy.primary : notice.from,
          keptAt: notice?.keptAt,
          records: content.damaged,
        );
      }
    }
    if (saved.settings case final own?) {
      _settings.value = _sane(Settings._fromJson(own['settings'], here: _settings.value));
      notice ??= RecoveryNotice.fromJson(own['notice']);
      _earlierDone = _as(own['earlierDone']);
      _moving = RecoveryNotice.fromJson(own['moving']);
    }
    _notice.value = notice;
    _merged.value = merged;
    _wordsAtStart = _wordCount;
    // It may still have what is damaged here.
    _keepBackup = damaged;

    // Put things right on disk soon.
    if (saved.recovered || damaged || (content?.merged ?? 0) > 0) _scheduleSave();
    if (saved.notice != null || damaged) {
      _noticeChanged = true;
      _scheduleSettings();
    }
    if (_tellFirst) {
      _mergedChanged = true;
      _scheduleSettings();
    }
    _copyDue = merged != null && merged.kept != null && !merged.shared;
    if (_autosave) {
      _lookTimer = Timer(_lookDelay, () {
        _lookTimer = null;
        _lookDue = true;
        _share();
      });
    }
    _elsewhere = _storage.changedElsewhere.listen(_onChangedElsewhere);
    _locateBackup();
  }

  /// Finds out where the backup goes, for Settings. Nothing waits for it. If
  /// nobody can say it now, the first look at the backup asks again.
  Future<void> _locateBackup() async {
    final before = _backup.value;
    final BackupStatus status;
    try {
      final path = await _storage.backupLocation();
      status = BackupStatus(supported: path != null, path: path, written: _backupThere);
    } catch (e) {
      debugPrint('Mufradat: the place of the backup is not known: $e');
      return;
    }
    final now = _backup.value;
    if (identical(now, before)) {
      _backup.value = status;
    } else if (now.supported && now.path == null) {
      // What was found out about the backup in the meantime is newer.
      _backup.value = now._with(path: status.path, written: now.written, problem: now.problem);
    }
  }

  /// [settings] with a reading place that exists.
  Settings _sane(Settings settings) {
    final surah = settings.lastSurah.clamp(1, repo.surahs.length);
    return settings.copyWith(
      lastSurah: surah,
      lastAyah: surah == settings.lastSurah
          ? settings.lastAyah.clamp(1, repo.meta(surah).ayahCount)
          : 1,
    );
  }

  int get _now => _clock().millisecondsSinceEpoch;

  // ---------------------------------------------------------------- reading

  /// Fires on any change to words or notes. Listen here for lists and
  /// counts; for a single word in the reader use [watch], which is cheaper.
  Listenable get changes => _changes;

  ValueListenable<Settings> get settings => _settings;

  ValueListenable<BackupStatus> get backup => _backup;

  /// True while the last changes could not be saved. The store keeps trying
  /// by itself; [backupNow] tries at once.
  ValueListenable<bool> get saveFailed => _saveFailed;

  /// Tells that the app started from a backup copy, or found damage in the
  /// saved words, or else that it put words together that the save had twice
  /// ([RecoveryNotice.merged]). Null when there is nothing to tell or after
  /// [dismissNotice].
  ValueListenable<RecoveryNotice?> get notice => _shown;

  /// The user has read [notice]. If there is another thing to tell, that is
  /// shown next.
  void dismissNotice() {
    if (_notice.value != null) return _dismissDamage();
    final merged = _merged.value;
    if (merged == null || merged.read) return;
    _merged.value = merged.copyWith(read: true);
    _mergedChanged = true;
    _scheduleSettings();
  }

  /// What was wrong at the start is read, or no longer true.
  void _dismissDamage() {
    if (_notice.value == null) return;
    _notice.value = null;
    _noticeChanged = true;
    _scheduleSettings();
  }

  void _show() => _shown.value = _notice.value ?? _merged.value?.notice;

  /// The path of a backup from an earlier install, which the app may not open
  /// by itself and the user can import. Null if there is none, once anything
  /// has been imported, or after [dismissEarlierBackup].
  ValueListenable<String?> get earlierBackup => _earlierBackup;

  /// The user does not want to be told of [earlierBackup] again.
  void dismissEarlierBackup() {
    if (_earlierBackup.value == null) return;
    _earlierDone = _earlierBackup.value;
    _earlierBackup.value = null;
    _scheduleSettings();
  }

  /// The saved record of [lemma], or null if it is not collected.
  WordEntry? entryOf(Lemma lemma) => _entries[lemma.id];

  /// The drawable state of [lemma]. Null (a word with no dictionary form)
  /// gives [WordMark.empty].
  WordMark markOf(Lemma? lemma) {
    if (lemma == null) return WordMark.empty;
    final e = _entries[lemma.id];
    return WordMark(
      status: e?.status ?? WordStatus.none,
      root: e?.root ?? false,
      family: e?.family ?? false,
      meaning: e?.meaning ?? false,
      rootApplicable: lemma.hasRoot,
      familyApplicable: lemma.hasFamily,
      familiarRoot: lemma.hasRoot && (_rootKnown[lemma.rootId] ?? 0) > 0,
    );
  }

  /// A listenable that changes only when the state of [lemma] changes.
  /// Safe to call in build methods: the notifier is created once and reused.
  ValueListenable<WordMark> watch(Lemma lemma) =>
      _marks[lemma.id] ??= ValueNotifier(markOf(lemma));

  /// All collected words, most recently added first. Sorted once per change;
  /// the list cannot be modified.
  List<WordEntry> get entries => _sorted ??= List.unmodifiable(
      _entries.values.toList()..sort((a, b) => b.addedAt.compareTo(a.addedAt)));

  int get collectedCount => _entries.length;

  /// Whether there is nothing to save: no words and no notes of any kind.
  /// Words this version does not know and damaged records count as well.
  bool get isEmpty =>
      _wordCount == 0 && _unreadable.isEmpty && _rootNotes.isEmpty && _familyNotes.isEmpty;

  int get learningCount => _statusCounts.learning;

  int get rememberedCount => _statusCounts.remembered;

  ({int learning, int remembered}) get _statusCounts {
    if (_counts case final counts?) return counts;
    var learning = 0;
    for (final e in _entries.values) {
      if (e.status == WordStatus.learning) learning++;
    }
    return _counts = (learning: learning, remembered: _entries.length - learning);
  }

  /// Roots that have at least one collected word, with those words.
  /// Ordered by the most recently added word. Grouped once per change.
  List<({RootInfo root, List<WordEntry> words})> get collectedRoots {
    if (_byRoot case final roots?) return roots;
    final byRoot = <int, List<WordEntry>>{};
    for (final e in entries) {
      if (e.lemma.hasRoot) byRoot.putIfAbsent(e.lemma.rootId, () => []).add(e);
    }
    return _byRoot = List.unmodifiable([
      for (final r in byRoot.entries) (root: repo.roots[r.key], words: r.value),
    ]);
  }

  /// The user's note on the meaning of [root] (shared by all its words).
  String rootNote(RootInfo root) => _rootNotes[root.letters] ?? '';

  /// The user's own note on the family [form]: 1–10, or 11–13 for a pattern
  /// outside the ten families (see `familyInfo` in `grammar.dart`).
  String familyNote(int form) => _familyNotes[form] ?? '';

  // --------------------------------------------------------------- revision

  /// Learning words that are due now, most overdue first.
  List<WordEntry> dueNow() {
    final now = _now;
    return _entries.values
        .where((e) => e.status == WordStatus.learning && e.sched.due <= now)
        .toList()
      ..sort((a, b) => a.sched.due.compareTo(b.sched.due));
  }

  int get dueCount => dueNow().length;

  /// Words for a session: the due ones, or, when nothing is due, the
  /// learning words that will be due soonest (so the user can always
  /// practise in a free moment).
  List<WordEntry> sessionQueue({int limit = 20}) {
    final due = dueNow();
    if (due.isNotEmpty) return due.take(limit).toList();
    final upcoming = _entries.values
        .where((e) => e.status == WordStatus.learning)
        .toList()
      ..sort((a, b) => a.sched.due.compareTo(b.sched.due));
    return upcoming.take(limit).toList();
  }

  /// When the next learning word becomes due, or null if none is waiting.
  DateTime? get nextDue {
    final now = _now;
    int? best;
    for (final e in _entries.values) {
      if (e.status != WordStatus.learning || e.sched.due <= now) continue;
      if (best == null || e.sched.due < best) best = e.sched.due;
    }
    return best == null ? null : DateTime.fromMillisecondsSinceEpoch(best);
  }

  /// The session before the one in progress, or null if there was none.
  SessionStats? get lastSession => _lastSession;

  /// The reviews of the [last] study days up to today, oldest first: only days
  /// with reviews.
  List<ReviewDay> reviewDays({int last = 28}) => _log.days(now: _clock(), last: last);

  /// The first study day whose reviews are counted, or null before any.
  DateTime? get firstReviewDay => _log.firstDay;

  /// The last answers to [lemma], oldest first, at most five.
  List<PastAnswer> lastAnswers(Lemma lemma) => _log.answers(lemma.key);

  /// The current time as the store sees it (tests fix the clock).
  DateTime get now => _clock();

  /// Stores the result of a finished session, replacing [lastSession].
  void saveSession(SessionStats stats) {
    _lastSession = stats;
    _scheduleSave();
  }

  /// Where to show [entry]: the last place it was collected, or its first
  /// occurrence in the Quran. The word there is always this one: a place from
  /// an old backup that holds another word by now is passed over.
  Future<WordLoc> cardLocation(WordEntry entry) async {
    for (final loc in entry.sources) {
      if (await _isAt(entry.lemma, loc)) return loc;
    }
    return repo.firstOccurrence(entry.lemma);
  }

  Future<bool> _isAt(Lemma lemma, WordLoc loc) async {
    if (loc.surah < 1 || loc.surah > repo.surahs.length) return false;
    if (loc.ayah < 1 || loc.ayah > repo.meta(loc.surah).ayahCount) return false;
    final words = (await repo.ayahAt(loc)).words;
    return loc.word >= 1 && loc.word <= words.length && words[loc.word - 1].lemmaId == lemma.id;
  }

  /// Records a review. The three answers become the word's flags; flags that
  /// do not apply to this word are ignored. The word moves up the ladder only
  /// if it was due and every applicable flag was recalled (see [review]).
  void grade(Lemma lemma, {required bool root, required bool family, required bool meaning}) {
    final e = _entries[lemma.id] ?? _newEntry(lemma, null);
    final r = lemma.hasRoot && root;
    final f = lemma.hasFamily && family;
    final allCorrect = meaning && (r || !lemma.hasRoot) && (f || !lemma.hasFamily);
    final now = _clock();
    // A review less than an hour after the word's last one (the retry after a
    // miss, or a practice round in between) is never a review on a later day,
    // also when the two lie on either side of 04:00. The gap decides, not the
    // shape of the schedule: a word missed and seen again in a new sitting on
    // a later study day is a later-day review as any other. A word that was
    // due cannot come back within an hour of its last review across 04:00.
    final s = e.sched;
    final nowMs = now.millisecondsSinceEpoch;
    final retry = s.last > 0 && nowMs - s.last < const Duration(hours: 1).inMilliseconds;
    _log.add(
      lemma.key,
      now: now,
      last: retry ? nowMs : s.last,
      root: r,
      family: f,
      meaning: meaning,
      allKnown: allCorrect,
    );
    _put(e._copy(
      root: r,
      family: f,
      meaning: meaning,
      sched: review(e.sched, allCorrect: allCorrect, nowMs: now.millisecondsSinceEpoch),
    ));
  }

  // ---------------------------------------------------------------- actions

  /// Adds [lemma] to the revision queue (no-op if already collected, except
  /// that [at] is remembered as a place it was met).
  void collect(Lemma lemma, {WordLoc? at}) {
    final e = _entries[lemma.id];
    if (e == null) {
      _put(_newEntry(lemma, at));
    } else if (at != null && !e.sources.contains(at)) {
      _put(e._copy(sources: _withSource(e.sources, at)));
    }
  }

  /// Sets one flag. Collects the word first if needed. A flag that does not
  /// apply to this word is ignored. A remembered word whose flag is cleared
  /// is a learning word again, due now.
  void setFlag(Lemma lemma, Flag flag, bool value, {WordLoc? at}) {
    if (flag == Flag.root && !lemma.hasRoot) return;
    if (flag == Flag.family && !lemma.hasFamily) return;
    var e = _entries[lemma.id] ?? _newEntry(lemma, at);
    if (at != null && !e.sources.contains(at)) {
      e = e._copy(sources: _withSource(e.sources, at));
    }
    if (!value && e.status == WordStatus.remembered) {
      e = e._copy(status: WordStatus.learning, sched: newSched(_now));
    }
    _put(switch (flag) {
      Flag.root => e._copy(root: value),
      Flag.family => e._copy(family: value),
      Flag.meaning => e._copy(meaning: value),
    });
  }

  /// Flips one flag and returns its new value.
  bool toggleFlag(Lemma lemma, Flag flag, {WordLoc? at}) {
    final next = !markOf(lemma).knows(flag);
    setFlag(lemma, flag, next, at: at);
    return markOf(lemma).knows(flag);
  }

  /// Retires [lemma] from the queue (setting every applicable flag), or puts
  /// it back in the queue, due now.
  void setRemembered(Lemma lemma, bool remembered, {WordLoc? at}) {
    final e = _entries[lemma.id] ?? _newEntry(lemma, at);
    if (remembered) {
      _put(e._copy(
        status: WordStatus.remembered,
        root: lemma.hasRoot,
        family: lemma.hasFamily,
        meaning: true,
      ));
    } else {
      _put(e._copy(status: WordStatus.learning, sched: newSched(_now)));
    }
  }

  /// Puts back exactly what [entryOf] returned earlier: the way to undo any
  /// action. Take `final before = store.entryOf(lemma)` first, act, and call
  /// `store.restore(lemma, before)` to undo. A null [entry] means the word
  /// was not collected, so it is removed.
  void restore(Lemma lemma, WordEntry? entry) {
    if (entry == null) {
      remove(lemma);
      return;
    }
    final prev = _entries[lemma.id];
    _entries[lemma.id] = entry;
    final was = prev?.root ?? false;
    if (was != entry.root) _bumpRoot(lemma, entry.root ? 1 : -1);
    _afterChange(lemma);
  }

  /// Forgets [lemma] entirely (flags, note and schedule).
  void remove(Lemma lemma) {
    final e = _entries.remove(lemma.id);
    if (e == null) return;
    if (e.root) _bumpRoot(lemma, -1);
    _afterChange(lemma);
  }

  /// Saves the "how it morphed" note. Collects the word if needed.
  void setNote(Lemma lemma, String note, {WordLoc? at}) {
    final e = _entries[lemma.id];
    if (e == null && note.trim().isEmpty) return;
    _put((e ?? _newEntry(lemma, at))._copy(note: note.trim()));
  }

  void setRootNote(RootInfo root, String note) {
    final t = note.trim();
    if (t.isEmpty) {
      _rootNotes.remove(root.letters);
    } else {
      _rootNotes[root.letters] = t;
    }
    _changedAt = _now;
    _changes.fire();
    _scheduleSave();
  }

  void setFamilyNote(int form, String note) {
    final t = note.trim();
    if (t.isEmpty) {
      _familyNotes.remove(form);
    } else {
      _familyNotes[form] = t;
    }
    _changedAt = _now;
    _changes.fire();
    _scheduleSave();
  }

  /// Changes the settings or the reading place. This touches neither the
  /// words document nor the backup.
  void updateSettings(Settings Function(Settings current) change) {
    final next = change(_settings.value);
    if (next == _settings.value) return;
    _settings.value = next;
    _scheduleSettings();
  }

  // ------------------------------------------------------------ persistence

  Timer? _saveTimer;
  Timer? _settingsTimer;
  Timer? _backupTimer;
  Timer? _retryTimer;
  Timer? _lookTimer;
  bool _disposed = false;
  StreamSubscription<ChangedElsewhere>? _elsewhere;

  // Changed since the last successful write.
  bool _wordsDirty = false;
  bool _settingsDirty = false;
  bool _backupDirty = false;

  /// The notice was set or dismissed here since the last successful write of
  /// the settings.
  bool _noticeChanged = false;

  /// The same for [_merged].
  bool _mergedChanged = false;

  /// Words were put together at this start, and the settings that say so have
  /// not been written yet: they go before the words.
  bool _tellFirst = false;

  // The last write did not work.
  bool _wordsFailed = false;
  bool _settingsFailed = false;

  // To be written by the run of [_write] that is going on or about to start.
  bool _wordsDue = false;
  bool _settingsDue = false;

  // The same for [_share].
  bool _lookDue = false;
  bool _copyDue = false;
  bool _backupDue = false;
  bool _earlierDue = false;

  /// Completes when the writes that are running have finished.
  Completer<void>? _writing;

  /// Completes when nothing is done in the shared folder any more.
  Completer<void>? _sharing;

  /// The `savedAt` of the words as they are, unless [_savedAtStale].
  int _savedAt = 0;
  bool _savedAtStale = false;

  /// The `savedAt` of the backup that was read. What is written from then on
  /// gets a later one, or this backup would be news again to the next start.
  int _backupAt = 0;

  /// The `savedAt` of the app's own copy as it is in the storage. Null if
  /// there is none that can be read.
  int? _primaryAt;

  /// A shared folder that never answers must not make every save longer.
  static const _pastLimit = 30;

  /// What the words were at every start since the backup was last seen, the
  /// start of this run last. A backup that is not older than the first of them
  /// may have changes that no save has. Empty once it has been seen and has
  /// nothing more, or has been set aside.
  List<_Past> _past = [];

  /// The first look at the backup has begun, and completes this when it is
  /// over, whether or not the backup could be read. See [_lookAtBackup].
  bool _looked = false;
  final Completer<void> _firstLook = Completer();
  bool _waitedForLook = false;

  /// The backup, if there is one, has been read and decided about.
  bool _seen = false;
  bool _backupThere = false;

  /// How many words this store has known: at the start, or in a backup that
  /// was merged.
  int _wordsAtStart = 0;
  bool _backupChecked = false;

  /// The backup must be set aside before the next one is written, as it must
  /// if it was not [_seen]; with [_backupHasMore] the user must hear of it.
  bool _keepBackup = false;
  bool _backupHasMore = false;

  /// What to tell once the backup has been moved to `backupAt`. It is saved
  /// before the move, so that the next start can tell it if this run ends
  /// first. See [_finishMove].
  RecoveryNotice? _moving;

  /// The last earlier backup that is done with, and whether something was
  /// imported in this run, which settles one that is found later.
  String? _earlierDone;
  bool _imported = false;

  int get _wordCount => _entries.length + _orphans.length;

  bool get _timed => _autosave && !_disposed;

  void _scheduleSave() {
    _wordsDirty = true;
    _savedAtStale = true;
    _scheduleBackup();
    if (!_timed) return;
    _saveTimer ??= Timer(_saveDelay, () async {
      _saveTimer = null;
      await _encodeAhead();
      _wordsDue = true;
      await _write();
    });
  }

  void _scheduleBackup() {
    _backupDirty = true;
    if (!_timed) return;
    _backupTimer ??= Timer(_backupDelay, () {
      _backupTimer = null;
      _backupDue = true;
      _share();
    });
  }

  void _scheduleSettings() {
    _settingsDirty = true;
    if (!_timed) return;
    _settingsTimer ??= Timer(_settingsDelay, () {
      _settingsTimer = null;
      _settingsDue = true;
      _write();
    });
  }

  void _cancelTimers() {
    for (final timer in [_saveTimer, _settingsTimer, _backupTimer, _retryTimer, _lookTimer]) {
      timer?.cancel();
    }
    _saveTimer = _settingsTimer = _backupTimer = _retryTimer = _lookTimer = null;
  }

  /// Writes any pending changes now (call when the app goes to background).
  /// Completes when everything is written, also what another call began. It
  /// waits for the words and the settings, and for the backup only so long.
  Future<void> flush() async {
    _cancelTimers();
    _wordsDue = _settingsDue = _backupDue = true;
    await _write();
    await _share().timeout(_flushTimeout, onTimeout: () {});
    // The backup may have brought in words, or left something to tell.
    _wordsDue = _settingsDue = true;
    await _write();
  }

  /// Saves pending changes and writes the backup file now, whether or not
  /// anything changed (the "Try again" action in Settings). The result shows
  /// in [saveFailed] and [backup].
  Future<void> backupNow() {
    _backupDirty = true;
    return flush();
  }

  /// Writes the words and the settings if they are due, one after the other,
  /// the words, which matter most, first. Whatever falls due meanwhile is done
  /// by the same run, with the state of that moment, so the last state always
  /// wins.
  ///
  /// Before the words are written for the first time, the backup is looked
  /// at: it may have changes that they lack, and would seem to be the older
  /// one from then on. But they do not wait for that longer than
  /// [_lookTimeout].
  Future<void> _write() async {
    if (_writing case final running?) return running.future;
    final done = _writing = Completer<void>();
    try {
      while (_wordsDue || _settingsDue) {
        if (_wordsDue) {
          if (!_waitedForLook) await _waitForLook();
          // Once the words are saved, nothing in them shows that some were
          // two, so what is to be told of that is saved before.
          if (_tellFirst) await _saveSettings();
          _wordsDue = false;
          await _saveWords();
        } else {
          _settingsDue = false;
          await _saveSettings();
        }
      }
    } finally {
      _writing = null;
      done.complete();
    }
  }

  Future<void> _waitForLook() async {
    _waitedForLook = true;
    _lookDue = true;
    unawaited(_share());
    await _firstLook.future.timeout(_lookTimeout, onTimeout: () {
      debugPrint('Mufradat: the words are saved before the backup has been seen');
    });
  }

  /// Does everything there is to do in the shared folder, one thing after the
  /// other: the first look at the backup before all else, then putting there
  /// the copy of [_merged], writing the backup, and the search for one of an
  /// earlier install. Only one write can ever be under way, so none can end
  /// after a newer one and take its place.
  Future<void> _share() async {
    if (_sharing case final running?) return running.future;
    final done = _sharing = Completer<void>();
    try {
      while (_lookDue || _copyDue || _backupDue || _earlierDue) {
        if (!_looked && (_lookDue || _backupDue)) {
          await _watched(_lookAtBackup);
        } else if (_copyDue) {
          _copyDue = false;
          await _shareCopy();
        } else if (_backupDue) {
          _backupDue = false;
          await _watched(_saveBackup);
        } else {
          if (_earlierDue) await _findEarlierBackup();
          _earlierDue = false;
        }
        _lookDue = false;
      }
    } finally {
      _sharing = null;
      done.complete();
    }
  }

  /// Puts the copy of the file from before the words were put together where
  /// the user can reach it. If that cannot be done now, the next start tries.
  Future<void> _shareCopy() async {
    final kept = _merged.value?.kept;
    if (kept == null) return;
    try {
      final path = await _storage.copyReachable(kept).timeout(_slowAfter);
      final merged = _merged.value;
      if (path == kept || merged == null || merged.kept != kept) return;
      _merged.value = merged.copyWith(kept: path, shared: true);
      _mergedChanged = true;
      _scheduleSettings();
    } catch (e) {
      debugPrint('Mufradat: $kept stays where it is: $e');
    }
  }

  /// Tells Settings while [step] takes too long.
  Future<void> _watched(Future<void> Function() step) async {
    final slow = Timer(_slowAfter, () {
      final status = _backup.value;
      _backup.value = status._with(written: status.written, problem: BackupProblem.folderSlow);
    });
    try {
      await step();
    } finally {
      slow.cancel();
      final status = _backup.value;
      if (status.problem == BackupProblem.folderSlow) {
        _backup.value = status._with(written: status.written, problem: null);
      }
    }
  }

  Future<void> _saveWords() async {
    try {
      final own = _wordsDirty;
      await _takeChanged();
      if (!_wordsDirty) return;
      // Without changes of its own this window was only told of another one's
      // save, and has something to put back that an older build left out. Every
      // window hears of that save at the same moment: one that writes now
      // could write over what another is just saving. The timer that
      // _takeChanged has set writes it, after reading once more.
      if (!own && _timed) return;
      _wordsDirty = false;
      final document = _document(past: _past);
      final savedAt = _savedAt;
      await _storage.write(document);
      _primaryAt = savedAt;
      _wordsFailed = false;
    } catch (e) {
      debugPrint('Mufradat: the words could not be saved: $e');
      _wordsDirty = _wordsFailed = true;
    }
    _reportSave();
  }

  Future<void> _saveSettings() async {
    if (!_settingsDirty) return;
    final (noticeChanged, mergedChanged) = (_noticeChanged, _mergedChanged);
    _settingsDirty = _noticeChanged = _mergedChanged = false;
    try {
      await _storage.writeSettings(jsonEncode({
        'app': 'mufradat',
        'savedAt': _now,
        'settings': _settings.value._toJson(),
        if (_notice.value case final notice?) 'notice': notice.toJson(),
        if (_merged.value case final merged?) 'merged': merged.toJson(),
        if (_moving case final notice?) 'moving': notice.toJson(),
        if (_earlierDone != null) 'earlierDone': _earlierDone,
      }));
      _settingsFailed = _tellFirst = false;
    } catch (e) {
      debugPrint('Mufradat: the settings could not be saved: $e');
      _settingsDirty = _settingsFailed = true;
      if (noticeChanged) _noticeChanged = true;
      if (mergedChanged) _mergedChanged = true;
    }
    _reportSave();
  }

  /// Tells Settings whether the last changes are safe, and tries again in a
  /// while if they are not.
  void _reportSave() {
    _saveFailed.value = _wordsFailed || _settingsFailed;
    if (!_saveFailed.value) {
      _retryTimer?.cancel();
      _retryTimer = null;
    } else if (_timed) {
      _retryTimer ??= Timer(_retryDelay, () {
        _retryTimer = null;
        _wordsDue = _settingsDue = true;
        _write();
      });
    }
  }

  Future<void> _saveBackup() async {
    if (!_backupDirty) return;
    // It could not be read the first time. Now the words do not wait for it.
    if (!_seen) await _readBackup();
    // Never replace a backup with nothing: an empty store right after a
    // reinstall must not wipe the file the user wants to restore from.
    if (isEmpty) return;
    _backupDirty = false;
    try {
      await _keepNeededBackup();
      // Whether they could be saved is part of the document.
      while (_writing != null) {
        await _writing!.future;
      }
      final r = await _storage.writeBackup(_document(after: _wordsDirty ? _primaryAt : null));
      if (r == null) {
        _backup.value = const BackupStatus(supported: false);
      } else {
        // The first one of a run may come across files that were not to be seen.
        if (_backup.value.savedAt == null) _earlierDue = true;
        _backupThere = true;
        _backup.value = BackupStatus(
          path: r.path,
          written: true,
          savedAt: r.savedAt,
          problem: r.inAppFolder ? BackupProblem.inAppFolder : null,
        );
      }
    } catch (e) {
      debugPrint('Mufradat: backup failed: $e');
      _backupDirty = true;
      _backup.value = _backup.value._with(
        written: false, // or older than the words
        problem: BackupProblem.notWritten,
      );
    }
  }

  /// Looks at the backup once in every run, before anything is written there
  /// and before the words are saved, but after the start, which does not wait
  /// for it. One that is missing, out of date or could not be read is written
  /// again a little later; what could not be read is looked at once more then.
  Future<void> _lookAtBackup() async {
    _looked = true;
    await _readBackup(limit: _slowAfter);
    _firstLook.complete();
    _earlierDue = true;
    final status = _backup.value;
    if (status.path == null) {
      if (status.supported) unawaited(_locateBackup());
    } else if (_backupThere) {
      _backup.value = status._with(written: true, problem: status.problem);
    }
    if (!_backupThere && status.supported) _scheduleBackup();
    await _finishMove();
  }

  /// Reads the backup and decides about it, however long after the start that
  /// is. It is not [_seen] if that fails or takes longer than [limit].
  Future<void> _readBackup({Duration? limit}) async {
    try {
      final reading = _storage.read(DataCopy.backup);
      final text = await (limit == null ? reading : reading.timeout(limit));
      if (text != null) {
        _backupThere = _isUpToDate(text);
      } else if (_notice.value case RecoveryNotice(from: null, backupUnread: true)) {
        _dismissDamage(); // there is none, so nothing was wrong at the start
      }
      _seen = true;
      if (!_backupHasMore) _past = [];
    } catch (e) {
      debugPrint('Mufradat: the backup is unreadable: $e');
    }
  }

  /// Whether the backup with this [text] needs no writing; takes over what it
  /// has. Throws [FormatException] if it is damaged.
  ///
  /// If it is known which of the [_past] states the backup follows, the changes
  /// it has are put together with those made since. One that is newer for no
  /// known reason might bring back words that the user has removed: if it has
  /// anything that never was here, it is kept, and he is told.
  bool _isUpToDate(String text) {
    final loaded = _past.last.words;
    // Nearly always: the two are written with the same words.
    if (_past.length == 1 && savedAtOf(text) == loaded.savedAt) return true;
    final backup = _Content.of(repo, decodeDocument(text));
    _backupAt = backup.savedAt;
    // Whatever becomes of its words, its reviews are counted. Answers to words
    // that are not here are kept, but are no reason to write: they are never
    // written. If the backup brings such a word back, the merge below writes.
    final news = backup.log.hasMoreThan(_log, _isThere);
    _log.unite(backup.log);
    if (news) {
      _changes.fire();
      _scheduleSave();
    }
    if (_followedBy(backup) case final base?) {
      _merge(backup, base: base.words);
      _wordsAtStart = math.max(_wordsAtStart, backup.count);
      _takeSession(backup);
      _refresh();
      _scheduleSave();
      if (_notice.value case final notice?
          when base.missed && notice.from != DataCopy.primary) {
        _tell(RecoveryNotice(
          from: DataCopy.backup,
          keptAt: notice.keptAt,
          backupAt: notice.backupAt,
          records: backup.damaged,
        ));
      }
      return true;
    }
    if (backup.savedAt <= _past.first.words.savedAt) return false;
    if (backup.hasMoreThan([_present, for (final past in _past) past.words], twins: _twins)) {
      _backupHasMore = true;
      return false;
    }
    return backup.savedAt >= loaded.savedAt &&
        !loaded.hasMoreThan([backup]) &&
        !_log.hasMoreThan(backup.log, _isThere);
  }

  /// The state that the last changes in [backup] were made to: it says so
  /// itself (see [_document]), or the start with that state would have taken
  /// the backup, had it been readable in time. Null if that is not known or
  /// the backup has the words of one of these states.
  _Past? _followedBy(_Content backup) {
    final past = _past.reversed.where((past) => !past.replaced);
    for (final state in past) {
      if (backup.after == state.words.savedAt) return state;
    }
    if (_past.any((state) => state.words.savedAt == backup.savedAt)) return null;
    for (final state in past) {
      if (state.missed && backup.savedAt > state.words.savedAt) return state;
    }
    return null;
  }

  void _tell(RecoveryNotice notice) {
    _notice.value = notice;
    _noticeChanged = true;
    _scheduleSettings();
  }

  /// A field that every word has. Counting it works for a damaged file too, and
  /// does not hold up the screen as decoding it would.
  static final _record = RegExp(r'"src"\s*:');

  /// Before the first backup of a run (and the first after everything was
  /// replaced): keeps the file there under a dated name, instead of
  /// overwriting it, if it may have something that is missing here. That is
  /// known from the start, or it still cannot be read, or it holds clearly more
  /// words than this store has known, so that something was lost on the way
  /// here.
  Future<void> _keepNeededBackup() async {
    if (_backupChecked) return;
    var unread = !_seen;
    var hasMore = _backupHasMore;
    var keep = unread || hasMore || _keepBackup;
    if (!keep) {
      final text = await _backupText();
      var had = _record.allMatches(text ?? '').length;
      final here = math.max(_wordCount, _wordsAtStart);
      unread = text == null;
      bool fewer() => had - here >= 2 && here < had * 0.9;
      // Two records of one word are one word.
      if (!unread && fewer()) {
        try {
          had = inspectBackup(text);
        } on FormatException {
          // Damaged: what can be counted in it stands.
        }
      }
      keep = unread || fewer();
      if (keep && !unread) {
        // He may have replaced everything, and that could not be saved: after
        // the next start the words are back as they were saved last, without
        // what only the backup had.
        final (backup, own) = (_parsed(text), _parsed(await _storage.read()));
        final known = [for (final past in own.past) past.words, own];
        hasMore = backup.savedAt > known.first.savedAt &&
            backup.hasMoreThan(known, twins: _twins);
      }
    }
    if (keep) {
      await _finishMove();
      if (_moving?.backupAt case final earlier?) {
        // There is one intention only: the earlier file would never be told of.
        throw StateError('nobody can say yet whether $earlier is there');
      }
      final name = 'mufradat-backup-${dayStamp(_clock())}';
      final place = await _storage.placeAside(DataCopy.backup, name);
      if (place != null) {
        _moving = _noticeWith(place) ??
            (unread || hasMore
                ? RecoveryNotice(
                    from: DataCopy.primary, backupAt: place, backupUnread: unread)
                : null);
        if (_moving != null) {
          _settingsDirty = _settingsDue = true;
          await _write();
        }
      }
      final path = await _storage.setAside(DataCopy.backup, name);
      _moved(path);
      _seen = true;
      _past = [];
      _keepBackup = _backupHasMore = _backupThere = false;
    }
    _backupChecked = true;
  }

  /// Tells where the backup is now, if there is something to tell. Null if it
  /// was not moved after all.
  void _moved(String? path) {
    final moving = _moving;
    if (moving == null) return;
    _moving = null;
    if (path == null) {
      _scheduleSettings();
    } else {
      _tell(_noticeWith(path) ?? moving.withBackupAt(path));
    }
  }

  /// The present notice with the backup at [path], if it is one about the
  /// words. Null if there is none, or only one about an earlier backup.
  RecoveryNotice? _noticeWith(String path) => switch (_notice.value) {
        null || RecoveryNotice(from: DataCopy.primary, records: 0) => null,
        final notice => notice.withBackupAt(path),
      };

  /// If the last run ended while it was setting the backup aside, or if that
  /// failed, nobody knows whether the file was moved: looks, and tells it if
  /// so. If it cannot be known now, the next start tries again.
  Future<void> _finishMove() async {
    final path = _moving?.backupAt;
    if (path == null) return;
    try {
      _moved(await _storage.isThere(path).timeout(_slowAfter) ? path : null);
    } catch (e) {
      debugPrint('Mufradat: nobody can say whether $path is there: $e');
    }
  }

  /// The backup file as it is, or an empty text if there is none. Null if it
  /// cannot even be read.
  Future<String?> _backupText() async {
    try {
      return await _storage.read(DataCopy.backup) ?? '';
    } catch (_) {
      return null;
    }
  }

  Future<void> _findEarlierBackup() async {
    try {
      final path = await _storage.earlierBackup().timeout(_slowAfter);
      if (path == null || path == _earlierDone) return;
      if (_imported) {
        _earlierDone = path;
        _scheduleSettings();
      } else {
        _earlierBackup.value = path;
      }
    } catch (e) {
      debugPrint('Mufradat: could not look for an earlier backup: $e');
    }
  }

  // --------------------------------------------------------- other windows

  void _onChangedElsewhere(ChangedElsewhere document) {
    switch (document) {
      case ChangedElsewhere.words:
        _wordsDue = true;
        _write();
      case ChangedElsewhere.settings:
        _takeSettings();
    }
  }

  /// Brings in what another window has saved since this one last read or
  /// wrote the words. Without changes of its own this window takes them as
  /// they are; otherwise the changes of both are put together.
  Future<void> _takeChanged() async {
    final changed = await _storage.takeChanged();
    if (changed == null) return;
    final _Content theirs;
    try {
      theirs = _Content.of(repo, decodeDocument(changed.text));
    } on FormatException {
      return; // damaged: what this window has replaces it
    }
    if (_wordsDirty) {
      _merge(theirs, base: _parsed(changed.base));
    } else {
      _replaceWords(theirs);
      _savedAt = math.max(_savedAt, theirs.savedAt);
      // An older build in the other window does not know the log.
      if (_log.hasMoreThan(theirs.log, _isThere)) _scheduleSave();
    }
    _takeSession(theirs);
    _refresh();
  }

  void _takeSession(_Content theirs) {
    if ((theirs.lastSession?.at ?? 0) > (_lastSession?.at ?? 0)) _lastSession = theirs.lastSession;
  }

  _Content _parsed(String? text) {
    if (text == null) return _Content();
    try {
      return _Content.of(repo, decodeDocument(text));
    } on FormatException {
      return _Content();
    }
  }

  /// Takes over the preferences of another window, but not its place. What the
  /// user has read there he has read here, even if this window has settings of
  /// its own to save, unless the notice has changed here as well.
  Future<void> _takeSettings() async {
    try {
      final text = await _storage.readSettings();
      if (text == null) return;
      final document = jsonDecode(text) as Map<String, dynamic>;
      if (!_noticeChanged) _notice.value = RecoveryNotice.fromJson(document['notice']);
      // A tab that never knew of it says nothing, which is no news.
      if (_Merged.fromJson(document['merged']) case final theirs? when !_mergedChanged) {
        _merged.value = theirs;
      }
      if (_settingsDirty) return;
      final here = _settings.value;
      final theirs = document['settings'];
      _settings.value = Settings._fromJson(theirs, here: here)
          .copyWith(lastSurah: here.lastSurah, lastAyah: here.lastAyah);
      // A window of an older version has dropped what it does not know. The
      // next start must find it again.
      if (theirs is Map && !here._toJson().keys.every(theirs.containsKey)) _scheduleSettings();
    } catch (e) {
      debugPrint('Mufradat: the settings of another window are unreadable: $e');
    }
  }

  // ------------------------------------------------------- export and import

  /// Checks that [text] is a Mufradat backup and returns how many words it
  /// holds, without changing anything. Throws [FormatException] otherwise.
  static int inspectBackup(String text) => {
        for (final key in (decodeDocument(text)['words'] as Map<String, dynamic>? ?? const {}).keys)
          _movedKeys[key] ?? key,
      }.length;

  /// Stops the autosave timers. Pending changes are not written.
  void dispose() {
    _disposed = true;
    _cancelTimers();
    _elsewhere?.cancel();
  }

  /// The whole of the user's data as a JSON document.
  String exportJson() => const JsonEncoder.withIndent(' ').convert({
        ..._head(),
        'words': {
          ..._orphans,
          for (final e in _entries.values) e.lemma.key: _entryToJson(e),
        },
        ..._rest(),
      });

  /// Loads a document made by [exportJson] (or an autosaved backup).
  ///
  /// With [merge], words are combined and the more recently changed copy of
  /// each wins; where both sides have a different note, both texts are kept.
  /// Without it, the current data is replaced. Returns
  /// how many words the document held. Throws [FormatException], and changes
  /// nothing, if it is not ours or holds a damaged record.
  int importJson(String text, {bool merge = true}) {
    final document = decodeDocument(text);
    final content = _Content.of(repo, document);
    if (content.damaged > 0) {
      throw const FormatException('This file holds a damaged record.');
    }
    if (merge) {
      _merge(content, base: _Content());
    } else {
      _replaceWords(content);
      _settings.value = _sane(Settings._fromJson(document['settings'], here: _settings.value));
      _scheduleSettings();
      // Replacing everything by mistake should not cost the backup as well.
      _wordsAtStart = 0;
      _backupChecked = false;
      // A backup that comes late must not bring any of it back.
      _past = [for (final past in _past) _Past(past.words, replaced: true)];
    }
    _refresh();
    _scheduleSave();
    if (content.count > 0) {
      // What these two ask for has been done.
      switch (_notice.value) {
        case RecoveryNotice(from: null) || RecoveryNotice(from: DataCopy.primary, records: 0):
          _dismissDamage();
        default:
      }
      _imported = true;
      dismissEarlierBackup();
    }
    return content.count;
  }

  /// `savedAt` is the time, but always later than that of the words before
  /// they changed, also after the clock was set back: the copy with the
  /// highest is the last. Copies of the same words have the same.
  Map<String, Object?> _head() {
    if (_savedAtStale || _savedAt < _backupAt || _savedAt == 0) {
      _savedAt = math.max(_now, math.max(_savedAt, _backupAt) + 1);
      _savedAtStale = false;
    }
    return {'app': 'mufradat', 'schema': schema, 'savedAt': _savedAt};
  }

  /// Everything but the words.
  Map<String, Object?> _rest() => {
        'rootNotes': _rootNotes,
        'familyNotes': {for (final e in _familyNotes.entries) '${e.key}': e.value},
        'settings': _settings.value._toJson(),
        'reviewLog': ?_log.toJson(_isThere),
        if (_lastSession != null) 'lastSession': _lastSession!._toJson(),
        if (_unreadable.isNotEmpty) 'unreadable': _unreadable,
      };

  /// The same document as [exportJson] without line breaks, put together from
  /// records that are encoded already. A backup of changes that are not in the
  /// app's own copy names the one they come [after] by its `savedAt`. A save
  /// that was made before the backup could be read, or while it still has more,
  /// has the [past] in `unseen`: if the app is killed now, the next start must
  /// not take the backup for an old one, and can put both sides together.
  String _document({int? after, List<_Past> past = const []}) {
    final head = jsonEncode({
      ..._head(),
      'after': ?after,
      if (past.isNotEmpty)
        'unseen': [
          for (final (i, state) in past.indexed)
            state.toJson(i + 1 < past.length ? past[i + 1].words : _present),
        ],
    });
    final rest = jsonEncode(_rest());
    final out = StringBuffer(head.substring(0, head.length - 1))..write(',"words":{');
    var separator = '';
    for (final MapEntry(:key, :value) in _orphans.entries) {
      out.write('$separator${jsonEncode(key)}:${jsonEncode(value)}');
      separator = ',';
    }
    for (final e in _entries.values) {
      out
        ..write(separator)
        ..write(_encode(e));
      separator = ',';
    }
    out
      ..write('},')
      ..write(rest.substring(1));
    return out.toString();
  }

  /// The JSON text of each entry, `"key":{…}`. Entries never change, so a save
  /// only encodes those that are new.
  static final Expando<String> _encoded = Expando();

  static String _encode(WordEntry e) =>
      _encoded[e] ??= '${jsonEncode(e.lemma.key)}:${jsonEncode(_entryToJson(e))}';

  /// Encodes what is not encoded yet, a few words at a time so that no frame
  /// is late: that is all of them on the first save of a run.
  Future<void> _encodeAhead() async {
    var done = 0;
    for (final e in _entries.values.toList()) {
      if (_encoded[e] != null) continue;
      _encode(e);
      if (++done % 100 == 0) await Future<void>.delayed(Duration.zero);
    }
  }

  static Map<String, Object?> _entryToJson(WordEntry e) => {
        's': e.status == WordStatus.remembered ? 'r' : 'l',
        'r': e.root ? 1 : 0,
        'f': e.family ? 1 : 0,
        'm': e.meaning ? 1 : 0,
        if (e.note.isNotEmpty) 'n': e.note,
        'src': [for (final s in e.sources) s.packed],
        'a': e.addedAt,
        'u': e.updatedAt,
        'b': e.sched.box,
        'd': e.sched.due,
        'rv': e.sched.reviews,
        'lp': e.sched.lapses,
        'lr': e.sched.last,
      };


  /// Whether the word [key] is among those that are written.
  bool _isThere(String key) => switch (repo.lemmaByKey(key)) {
        null => _orphans.containsKey(key),
        final lemma => _entries.containsKey(lemma.id),
      };

  /// The words and notes as they are. Not a copy.
  _Content get _present => _Content(
        entries: _entries,
        orphans: _orphans,
        rootNotes: _rootNotes,
        familyNotes: _familyNotes,
      );

  /// Puts [content] in place of all words, notes and the last session. Reviews
  /// stay counted.
  void _replaceWords(_Content content) {
    _entries
      ..clear()
      ..addAll(content.entries);
    _orphans
      ..clear()
      ..addAll(content.orphans);
    _unreadable
      ..clear()
      ..addAll(content.unreadable);
    _rootNotes
      ..clear()
      ..addAll(content.rootNotes);
    _familyNotes
      ..clear()
      ..addAll(content.familyNotes);
    _lastSession = content.lastSession;
    _log.unite(content.log);
    _changedAt = content.savedAt;
    _countRoots();
  }

  /// Puts [theirs] and the present words and notes together. [base] is what
  /// both sides started from: what only one side has changed or removed since
  /// is taken from that side. Where both have changed a word, the newer one
  /// wins, but not for the note on it: that is taken from the side that has
  /// changed it. Where both have changed a note, both texts are kept.
  void _merge(_Content theirs, {required _Content base}) {
    _mergeMap(
      mine: _entries,
      theirs: theirs.entries,
      base: base.entries,
      same: (a, b) => _encode(a) == _encode(b),
      partOf: (e, base) => _twins.contains(e.lemma.key) && _isIn(e, base),
      both: (mine, their, base) {
        final (newer, older) = their.updatedAt >= mine.updatedAt ? (their, mine) : (mine, their);
        final before = base?.note ?? '';
        if (older.note == newer.note || older.note == before) return newer;
        return newer._copy(
          note: newer.note == before ? older.note : _joinNotes(newer.note, older.note),
        );
      },
    );
    final theirsFirst = theirs.savedAt > _changedAt;
    String join(String mine, String their, String? base) =>
        theirsFirst ? _joinNotes(their, mine) : _joinNotes(mine, their);
    bool same(String a, String b) => a == b;
    _mergeMap(
      mine: _rootNotes,
      theirs: theirs.rootNotes,
      base: base.rootNotes,
      same: same,
      both: join,
    );
    _mergeMap(
      mine: _familyNotes,
      theirs: theirs.familyNotes,
      base: base.familyNotes,
      same: same,
      both: join,
    );
    _orphans.addAll(theirs.orphans);
    _log.unite(theirs.log);
    for (final MapEntry(key: section, value: records) in theirs.unreadable.entries) {
      _unreadable[section] = {...?_unreadable[section], ...records};
    }
    _changedAt = math.max(_changedAt, theirs.savedAt);
    _savedAt = math.max(_savedAt, theirs.savedAt);
    _savedAtStale = true;
    _countRoots();
  }

  static void _mergeMap<K, V extends Object>({
    required Map<K, V> mine,
    required Map<K, V> theirs,
    required Map<K, V> base,
    required bool Function(V, V) same,
    required V Function(V mine, V their, V? base) both,
    bool Function(V value, V base)? partOf,
  }) {
    bool equal(V? a, V? b) => a == null || b == null ? a == null && b == null : same(a, b);
    for (final key in {...mine.keys, ...theirs.keys}) {
      final m = mine[key];
      final t = theirs[key];
      final b = base[key];
      if (equal(m, t) || equal(t, b)) continue; // nothing new from them
      // One side has removed a word that was put together, and the other only
      // one of its records: it has nothing left that was not removed.
      bool onlyPart(V? value) =>
          value != null && b != null && partOf != null && partOf(value, b);
      if (m == null && onlyPart(t)) continue;
      if (t == null && onlyPart(m)) {
        mine.remove(key);
      } else if (m == null || equal(m, b)) {
        t == null ? mine.remove(key) : mine[key] = t;
      } else if (t != null) {
        mine[key] = both(m, t, b);
      }
    }
  }

  /// Whether all that [part] says is in [whole], as in a word and one of the
  /// records it was put together from.
  static bool _isIn(WordEntry part, WordEntry whole) =>
      _encode(putTogether([(entry: whole, stays: true), (entry: part, stays: false)])) ==
      _encode(whole);

  /// [first] and [second] with a blank line between them, or only the longer
  /// one if it holds the other already (the same file imported twice).
  static String _joinNotes(String first, String second) {
    if (first.contains(second)) return first;
    if (second.contains(first)) return second;
    return '$first\n\n$second';
  }

  void _countRoots() {
    _rootKnown.clear();
    for (final e in _entries.values) {
      if (e.root) _rootKnown[e.lemma.rootId] = (_rootKnown[e.lemma.rootId] ?? 0) + 1;
    }
    _forgetLists();
  }

  /// Tells everyone after all words may have changed.
  void _refresh() {
    for (final n in _marks.entries) {
      n.value.value = markOf(repo.lemmas[n.key]);
    }
    _changes.fire();
  }

  // -------------------------------------------------------------- internals

  WordEntry _newEntry(Lemma lemma, WordLoc? at) {
    final now = _now;
    return WordEntry(
      lemma: lemma,
      status: WordStatus.learning,
      root: false,
      family: false,
      meaning: false,
      note: '',
      sources: [?at],
      addedAt: now,
      updatedAt: now,
      sched: newSched(now),
    );
  }

  static List<WordLoc> _withSource(List<WordLoc> sources, WordLoc at) =>
      [at, ...sources.where((s) => s != at)].take(_placesKept).toList();

  void _put(WordEntry next) {
    final lemma = next.lemma;
    final prev = _entries[lemma.id];
    _entries[lemma.id] = next._copy(updatedAt: _now);
    final was = prev?.root ?? false;
    if (was != next.root) _bumpRoot(lemma, next.root ? 1 : -1);
    _afterChange(lemma);
  }

  void _bumpRoot(Lemma lemma, int delta) {
    if (!lemma.hasRoot) return;
    final before = _rootKnown[lemma.rootId] ?? 0;
    final after = before + delta;
    if (after <= 0) {
      _rootKnown.remove(lemma.rootId);
    } else {
      _rootKnown[lemma.rootId] = after;
    }
    // The "familiar root" hint changed for every sibling word on screen.
    if ((before > 0) != (after > 0)) {
      for (final id in repo.roots[lemma.rootId].lemmaIds) {
        final n = _marks[id];
        if (n != null) n.value = markOf(repo.lemmas[id]);
      }
    }
  }

  void _forgetLists() {
    _sorted = null;
    _byRoot = null;
    _counts = null;
  }

  void _afterChange(Lemma lemma) {
    _forgetLists();
    _changedAt = _now;
    final n = _marks[lemma.id];
    if (n != null) n.value = markOf(lemma);
    _changes.fire();
    _scheduleSave();
  }
}

/// A words document matched with the Quran data. A record that cannot be read
/// does not stop the others: it is counted and kept as it is. Records of one
/// word under more than one key are put together ([putTogether]).
class _Content {
  _Content({
    Map<int, WordEntry>? entries,
    Map<String, Object?>? orphans,
    Map<String, String>? rootNotes,
    Map<int, String>? familyNotes,
  })  : entries = entries ?? {},
        orphans = orphans ?? {},
        rootNotes = rootNotes ?? {},
        familyNotes = familyNotes ?? {};

  factory _Content.of(QuranRepo repo, Map<String, dynamic> document) {
    final content = _Content();

    /// Gives every record of [section] to [read].
    int each(String section, void Function(String key, Object? value) read) {
      final records = document[section];
      if (records is! Map<String, dynamic>) {
        if (records != null) content._keep(section, '', records);
        return 0;
      }
      for (final MapEntry(:key, :value) in records.entries) {
        try {
          read(key, value);
        } catch (e) {
          debugPrint('Mufradat: the record $key of $section is unreadable: $e');
          content._keep(section, key, value);
        }
      }
      return records.length;
    }

    final records = each('words', (key, value) {
      final lemma = repo.lemmaByKey(repo.currentKey(key));
      if (lemma == null) {
        content.orphans[key] = value;
      } else {
        content.records[key] = _entryFromJson(lemma, value as Map<String, dynamic>);
      }
    });
    content.merged = content.fold();
    content.count = records - (content.records.length - content.entries.length);
    each('rootNotes', (key, value) => content.rootNotes[key] = value as String);
    each('familyNotes', (key, value) {
      content.familyNotes[int.parse(key)] = value as String;
    });
    // Kept from an earlier start: they are not news any more.
    if (document['unreadable'] case final Map<String, dynamic> earlier) {
      for (final MapEntry(key: section, value: records) in earlier.entries) {
        if (records is! Map<String, dynamic>) continue;
        content.unreadable[section] = {...records, ...?content.unreadable[section]};
      }
    }
    content
      ..settings = Settings._fromJson(document['settings'])
      ..lastSession = SessionStats._fromJson(document['lastSession'])
      ..log = ReviewLog.read(document['reviewLog'], repo.currentKey)
      ..savedAt = savedAtIn(document)
      ..after = _as(document['after'])
      ..past = _Past.read(repo, document['unseen'], content);
    return content;
  }

  /// The words, one entry each.
  final Map<int, WordEntry> entries;

  /// The records of a document as it names them, those of the words the
  /// dictionary knows: a step of `unseen` names them so (see [_Past]).
  final Map<String, WordEntry> records = {};
  final Map<String, Object?> orphans;
  final Map<String, Map<String, Object?>> unreadable = {};
  final Map<String, String> rootNotes;
  final Map<int, String> familyNotes;
  Settings settings = const Settings();
  SessionStats? lastSession;
  ReviewLog log = ReviewLog();
  int savedAt = 0;

  /// In a backup: the `savedAt` of the save its last changes did not reach.
  int? after;

  /// In a save: see [UserStore._document].
  List<_Past> past = const [];

  /// The words in the document, unknown and damaged ones included.
  int count = 0;

  /// How many of them had two records or more.
  int merged = 0;

  /// The records found unreadable just now.
  int damaged = 0;

  /// Makes [entries] of [records], and returns how many words had two or more.
  int fold() {
    final of = <int, List<({WordEntry entry, bool stays})>>{};
    for (final MapEntry(:key, :value) in records.entries) {
      (of[value.lemma.id] ??= []).add((entry: value, stays: key == value.lemma.key));
    }
    entries.clear();
    var together = 0;
    for (final MapEntry(key: id, value: found) in of.entries) {
      if (found.length > 1) together++;
      entries[id] = found.length > 1 ? putTogether(found) : found.single.entry;
    }
    return together;
  }

  /// Whether there is a word or a note here that is missing or different in
  /// every one of the [others]. One of the [twins] is not missing from another
  /// that has it with all this one says: an older document may have only one of
  /// its records, which is no news.
  bool hasMoreThan(List<_Content> others, {Set<String> twins = const {}}) {
    bool nowhere(bool Function(_Content other) has) => !others.any(has);
    return entries.values.any((e) => nowhere(
            (other) => other._has(e) || twins.contains(e.lemma.key) && other._holds(e))) ||
        rootNotes.entries.any((e) => nowhere((other) => other.rootNotes[e.key] == e.value)) ||
        familyNotes.entries.any((e) => nowhere((other) => other.familyNotes[e.key] == e.value)) ||
        orphans.keys.any((key) => nowhere((other) => other.orphans.containsKey(key)));
  }

  bool _has(WordEntry entry) => switch (entries[entry.lemma.id]) {
        null => false,
        final own => identical(own, entry) || UserStore._encode(own) == UserStore._encode(entry),
      };

  /// Whether putting [entry] together with the word here would change nothing.
  bool _holds(WordEntry entry) => switch (entries[entry.lemma.id]) {
        null => false,
        final own => UserStore._isIn(entry, own),
      };

  /// The same words and notes with another [savedAt].
  _Content _savedAs(int savedAt) => _Content(
        entries: entries,
        orphans: orphans,
        rootNotes: rootNotes,
        familyNotes: familyNotes,
      )..savedAt = savedAt;

  void _keep(String section, String key, Object? value) {
    damaged++;
    (unreadable[section] ??= {})[key] = value;
  }

  static WordEntry _entryFromJson(Lemma lemma, Map<String, dynamic> j) => WordEntry(
        lemma: lemma,
        status: j['s'] == 'r' ? WordStatus.remembered : WordStatus.learning,
        root: j['r'] == 1 && lemma.hasRoot,
        family: j['f'] == 1 && lemma.hasFamily,
        meaning: j['m'] == 1,
        note: (j['n'] as String?) ?? '',
        sources: [
          for (final p in (j['src'] as List?) ?? const []) WordLoc.unpack(p as int),
        ],
        addedAt: (j['a'] as int?) ?? 0,
        updatedAt: (j['u'] as int?) ?? 0,
        sched: Sched(
          box: ((j['b'] as int?) ?? 0).clamp(0, intervalDays.length - 1),
          due: (j['d'] as int?) ?? 0,
          reviews: (j['rv'] as int?) ?? 0,
          lapses: (j['lp'] as int?) ?? 0,
          last: (j['lr'] as int?) ?? 0,
        ),
      );
}

/// The words and notes as they were at an earlier start.
class _Past {
  _Past(this.words, {this.missed = false, this.replaced = false});

  /// With the `savedAt` they had.
  final _Content words;

  /// That start wanted to read the backup and could not: one that is newer
  /// than these words follows them.
  final bool missed;

  /// Everything was replaced since, or the words are not known: nothing may be
  /// put together with them.
  final bool replaced;

  static const _sections = ['words', 'rootNotes', 'familyNotes'];

  /// The way back from the [next] state: the old record of whatever is
  /// different there, and null for what was not here yet.
  Map<String, Object?> toJson(_Content next) => {
        'savedAt': words.savedAt,
        if (missed) 'missed': true,
        if (replaced) 'replaced': true,
        'words': {
          for (final e in words.entries.values)
            if (!next._has(e)) e.lemma.key: UserStore._entryToJson(e),
          for (final e in next.entries.values)
            if (!words.entries.containsKey(e.lemma.id)) e.lemma.key: null,
          ..._changed(words.orphans, next.orphans, (key) => key),
        },
        'rootNotes': _changed(words.rootNotes, next.rootNotes, (key) => key),
        'familyNotes': _changed(words.familyNotes, next.familyNotes, (key) => '$key'),
      };

  static Map<String, Object?> _changed<K>(
          Map<K, Object?> was, Map<K, Object?> next, String Function(K) name) =>
      {
        for (final key in {...was.keys, ...next.keys})
          if (was[key] != next[key]) name(key): was[key],
      };

  /// Reads the `unseen` of the save with these [words].
  static List<_Past> read(QuranRepo repo, Object? unseen, _Content words) {
    if (unseen == null) return const [];
    // Build 4 only wrote the time.
    if (unseen is int) return [_Past(words._savedAs(unseen), replaced: true)];
    try {
      final past = <_Past>[];
      var next = words;
      for (final step in (unseen as List).reversed.cast<Map<String, dynamic>>()) {
        next = _undo(repo, step, next);
        past.add(_Past(next, missed: step['missed'] == true, replaced: step['replaced'] == true));
      }
      return past.reversed.toList();
    } catch (e) {
      debugPrint('Mufradat: what came before the save is unreadable: $e');
      return [_Past(words._savedAs(-1), replaced: true)];
    }
  }

  /// The state from which [step] was made against [next].
  static _Content _undo(QuranRepo repo, Map<String, dynamic> step, _Content next) {
    final changed = {
      for (final section in _sections) section: step[section] as Map<String, dynamic>,
    };
    final was = _Content.of(repo, {
      'savedAt': step['savedAt'],
      for (final MapEntry(:key, :value) in changed.entries)
        key: <String, dynamic>{...value}..removeWhere((_, record) => record == null),
    });
    if (was.damaged > 0) throw const FormatException('A record is damaged.');
    final [words, rootNotes, familyNotes] = changed.values.toList();
    // The step names records as they were saved. Those of one word can be put
    // together only when all of them are back.
    for (final e in next.records.entries) {
      if (!words.containsKey(e.key)) was.records[e.key] = e.value;
    }
    was.fold();
    for (final e in next.orphans.entries) {
      if (!words.containsKey(e.key)) was.orphans[e.key] = e.value;
    }
    for (final e in next.rootNotes.entries) {
      if (!rootNotes.containsKey(e.key)) was.rootNotes[e.key] = e.value;
    }
    for (final e in next.familyNotes.entries) {
      if (!familyNotes.containsKey('${e.key}')) was.familyNotes[e.key] = e.value;
    }
    return was;
  }
}

class _Signal extends ChangeNotifier {
  void fire() => notifyListeners();
}
