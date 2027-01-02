import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'app_language.dart';
import 'bangla_search.dart';
import 'grammar.dart';
import 'models.dart';
import 'piece_notes.dart';
import 'quran_script.dart';
import 'search_index.dart';

/// Read-only access to the bundled Quran data. Everything is offline.
///
/// Create one with [QuranRepo.load] at start-up (about 380 KB of JSON) and
/// keep it for the life of the app. The rest is loaded when it is first asked
/// for: surahs, the places of each word, and the index of the dictionary
/// search.
///
/// The data is English. In Bangla its texts are read from `assets/data/bn` as
/// well, each beside the English file of the same name, and stand in for the
/// English: [Word.gloss], [Ayah.translation], [Lemma.gloss], [SurahMeta.name] and
/// [SurahMeta.meaning]. See [language] and [setLanguage].
class QuranRepo {
  QuranRepo._(
      this.surahs, this._surahNames, _Lexicon lexicon, this.deepWords, this._tags, this._bundle)
      : roots = lexicon.roots,
        lemmas = lexicon.lemmas,
        _meanings = lexicon.meanings,
        _byKey = lexicon.byKey,
        movedKeys = lexicon.movedKeys,
        _rootByLetters = lexicon.rootByLetters;

  /// All 114 surahs in order; index = surah number − 1.
  final List<SurahMeta> surahs;

  /// Every root; index = [RootInfo.id].
  final List<RootInfo> roots;

  /// Every dictionary word; index = [Lemma.id].
  final List<Lemma> lemmas;

  /// Word forms (exact [Word.text]) with a mark far below the line, such as
  /// مُّسْتَقِيمٍۢ in Amiri Quran. See [QuranScript.isDeep] and the design spec, 4.3.
  final Set<String> deepWords;

  /// The words that the dictionary had twice: the key of an entry that is gone,
  /// and the key of the entry that has its places now (tool/twins.py). No key
  /// stands on both sides, and every value is a key of [lemmas]. A word may have
  /// been saved under a key on the left.
  final Map<String, String> movedKeys;

  /// What [surahs] and [lemmas] show in place of their English.
  final ShownTexts<SurahNames> _surahNames;
  final ShownTexts<String> _meanings;

  final Map<String, Lemma> _byKey;
  final Map<String, RootInfo> _rootByLetters;
  final _TagTable _tags;
  final AssetBundle _bundle;

  /// How many surahs stay in memory, and how many are read at the same time.
  static const int _maxSurahs = 16;
  static const int _maxLoading = 2;

  /// The least recently used surah is the first.
  final Map<int, Surah> _surahCache = {};
  final Map<int, Completer<Surah>> _surahLoading = {};

  /// Surahs of [_surahLoading] whose file is not being read yet. The one asked
  /// for last is the next.
  final List<int> _surahWaiting = [];
  int _surahReading = 0;

  final _Once<List<List<int>>> _occ = _Once();
  final _Once<_FirstPlaces> _first = _Once();
  final _Once<SearchIndex> _search = _Once();

  /// The Bangla that goes with them. Null while the app is in English.
  _Bangla? _bangla;

  final ValueNotifier<AppLanguage> _language = ValueNotifier(AppLanguage.en);

  /// Counts the calls of [setLanguage]; only the last one has its way.
  int _languageCalls = 0;
  final _Once<QuranScript> _madinah = _Once();

  /// The text for Amiri Quran. It is always there.
  late final QuranScript uthmani = UthmaniScript(deepWords);

  /// Whether files are read on an isolate of their own. There are none on the
  /// web, where long work is done in slices instead.
  @visibleForTesting
  static bool useIsolates = !kIsWeb;

  /// Loads the surah list and the lexicon.
  ///
  /// Give the number of the surah that is shown first as [firstSurah] to have
  /// it in memory when this completes ([surahIfLoaded]), and the font the user
  /// chose as [arabicFont] to have its script ([scriptIfLoaded]). They are read
  /// at the same time as the lexicon, so that they cost little.
  ///
  /// [language] is the one the user has chosen. Without it the data is English;
  /// then, and as long as it stays so, no Bangla file is opened.
  ///
  /// With [pieceNotes] the meanings of harf and pronouns (90 KB) are read
  /// beside the lexicon and put in use, so that [pieceNote] has them: the app
  /// asks for them. If they cannot be read there are none, and the rest loads
  /// all the same. Without it they are not read; [loadPieceNotes] reads them
  /// later.
  static Future<QuranRepo> load({
    AssetBundle? bundle,
    FutureOr<AppLanguage>? language,
    FutureOr<int>? firstSurah,
    FutureOr<ArabicFont>? arabicFont,
    bool pieceNotes = false,
  }) async {
    final b = bundle ?? rootBundle;
    final meta = _read(b, 'meta.json', _surahList);
    final lexicon = _read(b, 'lexicon.json', _Lexicon.fromJson);
    final deep = _read(b, 'deep-words.json', _strings);
    final tags = _read(b, 'tags.json', _strings);
    final chosen = _chosen(language);
    final bangla = language == null ? null : _readFirstBangla(b, chosen);
    final first = firstSurah == null ? null : _readFirst(b, firstSurah, tags, chosen);

    final script = arabicFont == null ? null : _readFirstScript(b, arabicFont);
    final pieces = pieceNotes ? _readPieces(b) : null;

    final (surahs, words, deepWords, tagStrings, ready, madinah, texts, pieceTable) = await (
      meta,
      lexicon,
      deep,
      tags,
      first ?? Future.value(),
      script ?? Future.value(),
      bangla ?? Future<_Bangla?>.value(),
      pieces ?? Future<PieceTable?>.value(),
    ).wait;
    final repo = QuranRepo._(
      List.unmodifiable(surahs),
      surahs.first.shown!,
      words,
      deepWords.toSet(),
      _TagTable(tagStrings),
      b,
    );
    if (ready case (final number, final ayahs)) {
      repo._surahCache[number] = Surah(meta: repo.meta(number), ayahs: ayahs);
    }
    repo._madinah.value = madinah;
    if (texts != null) repo._show(texts);
    if (pieceNotes) repo._usePieces(pieceTable);
    return repo;
  }

  /// Reads the meanings of harf and pronouns and puts them in use, if [load]
  /// did not. Completes with whether they are there now.
  Future<bool> loadPieceNotes() async {
    if (!hasPieceNotes) _usePieces(await _readPieces(_bundle));
    return hasPieceNotes;
  }

  void _usePieces(PieceTable? table) => installPieceTable(table, (key) => _byKey[key]?.id);

  /// Null when it cannot be read: then no piece has a note.
  static Future<PieceTable?> _readPieces(AssetBundle bundle) async {
    try {
      return await _read(bundle, 'pieces.json', PieceTable.fromJson);
    } on Object catch (e) {
      debugPrint('Mufradat: the meanings of harf and pronouns could not be read: $e');
      return null;
    }
  }

  /// English if the choice cannot be read: that is for the store to tell.
  static Future<AppLanguage> _chosen(FutureOr<AppLanguage>? language) async {
    try {
      return await language ?? AppLanguage.en;
    } on Object {
      return AppLanguage.en;
    }
  }

  static Future<_Bangla?> _readFirstBangla(
          AssetBundle bundle, Future<AppLanguage> language) async =>
      await language == AppLanguage.bn ? await _Bangla.read(bundle) : null;

  /// Null when it cannot be read; the reader asks for it again and shows why.
  static Future<(int, List<Ayah>)?> _readFirst(
      AssetBundle bundle,
      FutureOr<int> surah,
      Future<List<String>> tags,
      Future<AppLanguage> language) async {
    try {
      final number = await surah;
      return (number, await _readAyahs(bundle, number, await tags, await language));
    } on Object {
      return null;
    }
  }

  /// Null for Amiri, which needs nothing more, and when it cannot be read: the
  /// app then starts in Amiri.
  static Future<QuranScript?> _readFirstScript(
      AssetBundle bundle, FutureOr<ArabicFont> font) async {
    try {
      return await font == ArabicFont.amiri ? null : await _readMadinah(bundle);
    } on Object catch (e) {
      debugPrint('Mufradat: the Madinah font could not be opened: $e');
      return null;
    }
  }

  // ---------------------------------------------------------------- language

  /// The language of the glosses, translations, meanings and surah names that this
  /// gives out. Listeners hear of a change when everything here is in the new
  /// language.
  ValueListenable<AppLanguage> get language => _language;

  /// Changes [language]. Completes when that is done; until then all stays as it
  /// was.
  ///
  /// [Lemma]s and [SurahMeta]s stay the same objects and show the new language at
  /// once. A [Surah], [Ayah] or [Word] stays in the language it was loaded in: ask
  /// for it again. What a screen needs to do that without waiting is read before
  /// the change: the surah that was used last ([surahIfLoaded]), and the first
  /// places and the search index if they were in memory.
  ///
  /// A later call overrules one that is still at work, which then changes
  /// nothing. If a file cannot be read, the language stays and this fails.
  Future<void> setLanguage(AppLanguage language) async {
    final call = ++_languageCalls;
    if (language == _language.value) return;
    final bangla = language == AppLanguage.bn ? await _Bangla.read(_bundle) : null;
    if (call != _languageCalls) return;
    final shown = _surahCache.keys.lastOrNull;
    final ayahs =
        shown == null ? null : await _readAyahs(_bundle, shown, _tags.strings, language);
    // In a loop: more may have come into memory in the meantime.
    while (bangla != null && call == _languageCalls) {
      if (_first.value != null && bangla.first.value == null) {
        await bangla.loadFirst(_bundle);
      } else if (_search.value != null && bangla.search.value == null) {
        await bangla.loadSearch(_bundle);
      } else {
        break;
      }
    }
    if (call != _languageCalls) return;
    _surahCache.clear();
    if (ayahs != null) _surahCache[shown!] = Surah(meta: meta(shown), ayahs: ayahs);
    _show(bangla);
  }

  void _show(_Bangla? bangla) {
    _bangla = bangla;
    _meanings.list = bangla?.meanings;
    _surahNames.list = bangla?.surahs;
    _search.value?.bangla = bangla?.search.value;
    _language.value = bangla == null ? AppLanguage.en : AppLanguage.bn;
  }

  SurahMeta meta(int surah) => surahs[surah - 1];

  /// The dictionary word of [word], or null for the disconnected letters.
  Lemma? lemmaOf(Word word) => word.lemmaId >= 0 ? lemmas[word.lemmaId] : null;

  /// The root of [lemma], or null when it has none.
  RootInfo? rootOf(Lemma? lemma) =>
      lemma == null || lemma.rootId < 0 ? null : roots[lemma.rootId];

  /// Looks a dictionary word up by its [Lemma.key]. Null for a key that is gone:
  /// pass a saved one through [currentKey] first.
  Lemma? lemmaByKey(String key) => _byKey[key];

  /// The key that the word saved as [key] has now: the one that stays where
  /// [key] is one of [movedKeys], and else [key] itself.
  String currentKey(String key) => movedKeys[key] ?? key;

  /// Looks a root up by its unspaced letters ("أمن").
  RootInfo? rootByLetters(String letters) => _rootByLetters[letters];

  /// Dictionary words of [root], most frequent first.
  List<Lemma> lemmasOfRoot(RootInfo root) =>
      [for (final id in root.lemmaIds) lemmas[id]];

  // ------------------------------------------------------------------ script

  /// The words of the Quran for [font]. For Madinah it loads the text (830 KB)
  /// and the font file the first time, and completes when both can be used.
  Future<QuranScript> script(ArabicFont font) async =>
      scriptIfLoaded(font) ?? await _madinah.load(() => _readMadinah(_bundle));

  /// [script] at once, or null as long as it is not loaded.
  QuranScript? scriptIfLoaded(ArabicFont font) => switch (font) {
        ArabicFont.amiri => uthmani,
        ArabicFont.madinah => _madinah.value,
      };

  static Future<QuranScript> _readMadinah(AssetBundle bundle) async {
    // The font is no `fonts:` entry of pubspec.yaml, which the engine would
    // load at every start.
    final font = FontLoader(ArabicFont.madinah.family)
      ..addFont(bundle.load('assets/fonts/UthmanicHafs_V22.ttf'));
    final (script, _) =
        await (_read(bundle, 'madinah.json', MadinahScript.fromJson), font.load()).wait;
    return script;
  }

  // ------------------------------------------------------------------ surahs

  /// The surah if it is already in memory. Use this to build synchronously
  /// when possible and fall back to [surah] otherwise.
  Surah? surahIfLoaded(int number) {
    final surah = _surahCache.remove(number);
    if (surah != null) _surahCache[number] = surah;
    return surah;
  }

  /// Loads a surah (cached after the first call). Al-Baqarah, the largest,
  /// is about 580 KB of JSON. When many are asked for, two are read at a time
  /// and the one asked for last goes first.
  Future<Surah> surah(int number) {
    final cached = surahIfLoaded(number);
    if (cached != null) return SynchronousFuture(cached);
    final loading = _surahLoading[number];
    if (loading == null || _surahWaiting.remove(number)) _surahWaiting.add(number);
    final result = loading ?? (_surahLoading[number] = Completer());
    _readNextSurah();
    return result.future;
  }

  void _readNextSurah() {
    while (_surahReading < _maxLoading && _surahWaiting.isNotEmpty) {
      _surahReading++;
      unawaited(_loadSurah(_surahWaiting.removeLast()));
    }
  }

  Future<void> _loadSurah(int number) async {
    final loading = _surahLoading[number]!;
    try {
      AppLanguage language;
      List<Ayah> ayahs;
      do {
        language = _language.value;
        ayahs = await _readAyahs(_bundle, number, _tags.strings, language);
      } while (language != _language.value); // changed in the meantime
      final surah = Surah(meta: meta(number), ayahs: ayahs);
      _surahCache[number] = surah;
      while (_surahCache.length > _maxSurahs) {
        _surahCache.remove(_surahCache.keys.first);
      }
      loading.complete(surah);
    } on Object catch (error, stack) {
      loading.completeError(error, stack);
    } finally {
      _surahLoading.remove(number);
      _surahReading--;
      _readNextSurah();
    }
  }

  static Future<List<Ayah>> _readAyahs(
      AssetBundle bundle, int number, List<String> tags, AppLanguage language) async {
    final file = 'surah/${number.toString().padLeft(3, '0')}.json';
    final inBangla = language == AppLanguage.bn;
    if (useIsolates) {
      if (!inBangla) return _read(bundle, file, _ayahsOf(number, tags));
      final both = await Future.wait([_bytes(bundle, file), _bytes(bundle, 'bn/$file')]);
      return compute(_parseBoth, (both[0], both[1], _ayahsIn(number, tags)));
    }
    final (raw, bangla) = await (
      _read(bundle, file, _rawAyahs),
      inBangla ? _read(bundle, 'bn/$file', _rawAyahs) : Future<List<dynamic>?>.value(),
    ).wait;
    final table = _TagTable(tags);
    return _inSlices(raw.length, 30, (i) => _ayah(raw, i, number, table, bangla));
  }

  /// The word at [loc]; loads its surah if needed.
  Future<Word> wordAt(WordLoc loc) async =>
      (await surah(loc.surah)).ayah(loc.ayah).words[loc.word - 1];

  /// The word at [loc] if its surah is already in memory.
  Word? wordIfLoaded(WordLoc loc) =>
      surahIfLoaded(loc.surah)?.ayah(loc.ayah).words[loc.word - 1];

  /// The ayah containing [loc]; loads its surah if needed.
  Future<Ayah> ayahAt(WordLoc loc) async => (await surah(loc.surah)).ayah(loc.ayah);

  // ------------------------------------------------------------------ places

  /// Every place [lemma] occurs, in Quran order. Loads a 680 KB index the
  /// first time it is called. For the first place alone use [firstWord].
  Future<List<WordLoc>> occurrences(Lemma lemma) async {
    final occ = _occ.value ?? await _occ.load(() => _read(_bundle, 'occ.json', _places));
    return [for (final p in occ[lemma.id]) WordLoc.unpack(p)];
  }

  /// Loads the first places (600 KB, off the UI thread), so that
  /// [firstWordIfReady] has them. Call it once the first screen stands.
  Future<void> warmUp() => _firstPlaces();

  Future<_FirstPlaces> _firstPlaces() async {
    final places = _first.value ??
        await _first.load(() => _read(_bundle, 'first.json', _FirstPlaces.fromJson));
    while (_bangla != null && _bangla!.first.value == null) {
      await _bangla!.loadFirst(_bundle);
    }
    return places;
  }

  /// The word in [row] of [places], in the language of the app.
  Word _firstPlace(_FirstPlaces places, int row, Lemma lemma) =>
      places.word(row, lemma.id, _tags, _bangla?.first.value?[row]);

  /// The first word of the Quran that is [lemma], complete as in [surah], and
  /// without loading the surah.
  Future<Word> firstWord(Lemma lemma) async =>
      _firstPlace(await _firstPlaces(), lemma.id, lemma);

  /// The first word of the Quran that is [lemma], a verb, in [tense]: `PERF`,
  /// `IMPF` or `IMPV`. An active form is preferred, and one of the verb that
  /// [Lemma.text] shows. Null when it does not occur in that tense.
  Future<Word?> firstWordOfTense(Lemma lemma, String tense) async {
    final places = await _firstPlaces();
    final row = places.rowOfTense(lemma.id, tense);
    return row == null ? null : _firstPlace(places, row, lemma);
  }

  /// [firstWord], or with [tense] [firstWordOfTense], at once. Null as long as
  /// the first places are not loaded ([warmUp]).
  Word? firstWordIfReady(Lemma lemma, {String? tense}) {
    final places = _first.value;
    if (places == null || _bangla != null && _bangla!.first.value == null) return null;
    final row = tense == null ? lemma.id : places.rowOfTense(lemma.id, tense);
    return row == null ? null : _firstPlace(places, row, lemma);
  }

  /// The first place [lemma] occurs.
  Future<WordLoc> firstOccurrence(Lemma lemma) async => (await firstWord(lemma)).loc;

  // ------------------------------------------------------------------ search

  /// What the dictionary search looks through (410 KB). `RootDictionary` asks
  /// for it; see `RootDictionary.loadSearch`. It is the same object in both
  /// languages, with [SearchIndex.bangla] while the app is in Bangla.
  Future<SearchIndex> loadSearchIndex() async {
    final index = _search.value ?? await _search.load(_readSearchIndex);
    while (_bangla != null && _bangla!.search.value == null) {
      await _bangla!.loadSearch(_bundle);
    }
    return index..bangla = _bangla?.search.value;
  }

  Future<SearchIndex> _readSearchIndex() async {
    if (useIsolates) return _read(_bundle, 'search.json', _searchIndex);
    final index = await _read(_bundle, 'search.json', SearchIndex.fromJson);
    return index.withLooseForms(
        await _inSlices(index.forms.length, 500, (i) => withoutHamza(index.forms[i])));
  }

  // ----------------------------------------------------------------- reading

  /// Smaller files take less than a frame and are read where they are needed.
  static const int _isolateFrom = 50000;

  static final _json = const Utf8Decoder().fuse(const JsonDecoder());

  /// Reads an asset and turns it into objects, both on another isolate when it
  /// is large. The bytes are not kept.
  static Future<R> _read<R>(AssetBundle bundle, String file, R Function(Object? json) build) async {
    final bytes = await _bytes(bundle, file);
    if (!useIsolates || bytes.length < _isolateFrom) return build(_json.convert(bytes));
    return compute(_parse<R>, (bytes, build));
  }

  static Future<Uint8List> _bytes(AssetBundle bundle, String file) async {
    final data = await bundle.load('assets/data/$file');
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  }

  static R _parse<R>((Uint8List, R Function(Object?)) job) => job.$2(_json.convert(job.$1));

  static R _parseBoth<R>((Uint8List, Uint8List, R Function(Object?, Object?)) job) =>
      job.$3(_json.convert(job.$1), _json.convert(job.$2));

  /// Makes [count] objects, [size] at a time, and lets the browser draw a frame
  /// in between.
  static Future<List<R>> _inSlices<R>(int count, int size, R Function(int index) make) async {
    final out = <R>[];
    while (out.length < count) {
      if (out.isNotEmpty) await Future<void>.delayed(Duration.zero);
      final end = math.min(out.length + size, count);
      while (out.length < end) {
        out.add(make(out.length));
      }
    }
    return out;
  }
}

/// A value that is loaded when it is first needed, and only once. A load that
/// failed is tried again the next time.
class _Once<T extends Object> {
  T? value;
  Future<T>? _loading;

  Future<T> load(Future<T> Function() read) => _loading ??= _run(read);

  Future<T> _run(Future<T> Function() read) async {
    try {
      return value = await read();
    } finally {
      _loading = null;
    }
  }
}

/// The Bangla that is in memory: the meanings of the dictionary words and the
/// names of the surahs, and the rest once it was asked for.
class _Bangla {
  _Bangla._(this.meanings, this.surahs);

  static Future<_Bangla> read(AssetBundle bundle) async {
    final (meanings, surahs) = await QuranRepo._read(bundle, 'bn/lexicon.json', _banglaLexicon);
    return _Bangla._(meanings, surahs);
  }

  final List<String> meanings;
  final List<SurahNames> surahs;

  /// The glosses of the rows of first.json.
  final _Once<List<String>> first = _Once();
  final _Once<BanglaIndex> search = _Once();

  Future<void> loadFirst(AssetBundle bundle) =>
      first.load(() => QuranRepo._read(bundle, 'bn/first.json', _strings));

  Future<void> loadSearch(AssetBundle bundle) => search.load(() async {
        const file = 'bn/search.json';
        if (QuranRepo.useIsolates) return QuranRepo._read(bundle, file, _banglaIndex);
        final index = await QuranRepo._read(bundle, file, BanglaIndex.fromJson);
        return index.withNear(await QuranRepo._inSlices(index.length, 500, index.nearOf));
      });
}

/// The grammar tags that the segments refer to by number.
class _TagTable {
  _TagTable(this.strings) : _sets = List.filled(strings.length, null);

  /// "V|IMPF|VF:4|3MP|MOOD:IND"
  final List<String> strings;
  final List<TagSet?> _sets;

  TagSet operator [](int id) =>
      _sets[id] ??= TagSet(List.unmodifiable(strings[id].split('|')));
}

/// first.json: `words` holds a word with its place per row, that of a
/// dictionary word in the row of its id; `tenses` the rows of a verb's
/// perfect, imperfect and command, or -1.
class _FirstPlaces {
  _FirstPlaces.fromJson(Object? json)
      : _words = (json as Map<String, dynamic>)['words'] as List,
        _tenses = json['tenses'] as Map<String, dynamic>;

  final List<dynamic> _words;
  final Map<String, dynamic> _tenses;

  int? rowOfTense(int lemma, String tense) {
    final row = switch (_tenses['$lemma']) {
      final List rows => rows[const ['PERF', 'IMPF', 'IMPV'].indexOf(tense)] as int,
      _ => -1,
    };
    return row < 0 ? null : row;
  }

  /// With [gloss] in place of the English one, if there is any.
  Word word(int row, int lemma, _TagTable tags, String? gloss) {
    final r = _words[row] as List;
    return _word(WordLoc.unpack(r[0] as int), r, 1, lemma, r[4] as int, r[5] as List, tags, gloss);
  }
}

/// The word whose text, gloss and transliteration stand in [r] from [at]. [gloss] goes
/// before the one there.
Word _word(WordLoc loc, List r, int at, int lemma, int main, List segments, _TagTable tags,
        [String? gloss]) =>
    Word(
      loc: loc,
      text: r[at] as String,
      gloss: gloss ?? r[at + 1] as String,
      translit: r[at + 2] as String,
      lemmaId: lemma,
      mainSegment: main,
      segments: [
        for (final s in segments) Segment((s as List)[0] as String, tags[s[1] as int]),
      ],
    );

// The functions below run on another isolate, so they hold on to nothing.

List<String> _strings(Object? json) => (json as List).cast<String>().toList();

List<List<int>> _places(Object? json) => [for (final l in json as List) List<int>.of((l as List).cast())];

SearchIndex _searchIndex(Object? json) {
  final index = SearchIndex.fromJson(json);
  return index.withLooseForms([for (final f in index.forms) withoutHamza(f)]);
}

BanglaIndex _banglaIndex(Object? json) {
  final index = BanglaIndex.fromJson(json);
  return index.withNear([for (var i = 0; i < index.length; i++) index.nearOf(i)]);
}

(List<String>, List<SurahNames>) _banglaLexicon(Object? json) {
  final data = json as Map<String, dynamic>;
  return (
    _strings(data['glosses']),
    [
      for (final row in data['surahs'] as List)
        if (_strings(row) case [final name, final meaning, ...final others])
          (name: name, meaning: meaning, others: others),
    ],
  );
}

List<SurahMeta> _surahList(Object? json) {
  final shown = ShownTexts<SurahNames>();
  return [
    for (final r in (json as Map<String, dynamic>)['surahs'] as List)
      SurahMeta(
        number: (r as List)[0] as int,
        nameAr: r[1] as String,
        nameEn: r[2] as String,
        meaning: r[3] as String,
        ayahCount: r[4] as int,
        place: r[5] as String,
        bismillahPre: r[6] == 1,
        shown: shown,
      ),
  ];
}

List<dynamic> _rawAyahs(Object? json) => (json as Map<String, dynamic>)['ayahs'] as List;

List<Ayah> Function(Object?) _ayahsOf(int surah, List<String> tags) => (json) {
      final raw = _rawAyahs(json);
      final table = _TagTable(tags);
      return [for (var i = 0; i < raw.length; i++) _ayah(raw, i, surah, table)];
    };

/// The same with the Bangla of bn/surah/NNN.json.
List<Ayah> Function(Object?, Object?) _ayahsIn(int surah, List<String> tags) => (json, bangla) {
      final raw = _rawAyahs(json), texts = _rawAyahs(bangla);
      final table = _TagTable(tags);
      return [for (var i = 0; i < raw.length; i++) _ayah(raw, i, surah, table, texts)];
    };

/// The ayah at [index] of a surah file, with the texts of [bangla], the ayahs of the
/// Bangla file, if it is given.
Ayah _ayah(List<dynamic> ayahs, int index, int surah, _TagTable tags, [List<dynamic>? bangla]) {
  final raw = ayahs[index] as Map<String, dynamic>;
  final words = raw['w'] as List;
  final shown = bangla?[index] as Map<String, dynamic>?;
  final glosses = shown?['g'] as List?;
  return Ayah(
    surah: surah,
    number: index + 1,
    translation: (shown ?? raw)['t'] as String,
    words: [
      for (var w = 0; w < words.length; w++)
        if (words[w] case final List r)
          _word(WordLoc(surah, index + 1, w + 1), r, 0, r[3] as int, r[4] as int, r[5] as List, tags,
              glosses?[w] as String?),
    ],
  );
}

/// lexicon.json as objects.
class _Lexicon {
  _Lexicon(this.roots, this.lemmas, this.meanings, this.movedKeys)
      : byKey = {for (final l in lemmas) l.key: l},
        rootByLetters = {for (final r in roots) r.letters: r};

  factory _Lexicon.fromJson(Object? json) {
    final data = json as Map<String, dynamic>;
    final rootLetters = (data['roots'] as List).cast<String>();
    final rootCounts = (data['rootCounts'] as List).cast<int>();
    final rows = data['lemmas'] as List;
    final lemmas = <Lemma>[];
    final meanings = ShownTexts<String>();
    final rootLemmas = List.generate(rootLetters.length, (_) => <int>[]);
    for (var i = 0; i < rows.length; i++) {
      final r = rows[i] as List;
      final rootId = r[1] as int;
      // Verbs have four more fields: the word of the corpus where it is not
      // the text, what the text is, whether the perfect occurs, and the places
      // of another family (0 for those of a noun). Other words have two more if
      // they are shown in another spelling or under another root than in the
      // corpus: its word, or '' if only the root differs, and its root.
      final isVerb = r[3] == 'V';
      final corpusWord = r.length > 10 && r[10] != '' ? r[10] : r[0];
      final corpusRoot = !isVerb && r.length > 10 ? r[11] as int : rootId;
      lemmas.add(Lemma(
        id: i,
        text: r[0] as String,
        rootId: rootId,
        form: r[2] as int,
        pos: r[3] as String,
        kind: r[4] as String,
        count: r[5] as int,
        gloss: r[6] as String,
        imperfect: r[7] as String,
        imperfectTag: r[8] as String,
        imperative: r[9] as String,
        key: '$corpusWord|${corpusRoot >= 0 ? rootLetters[corpusRoot] : ''}',
        textTags: isVerb ? r[11] as String : '',
        hasPerfect: isVerb && r[12] == 1,
        otherForms: isVerb && (r[13] as List).isNotEmpty
            ? {
                for (final other in r[13] as List)
                  (other as List)[0] as int: List.unmodifiable((other[1] as List).cast<int>()),
              }
            : const {},
        shown: meanings,
      ));
      if (rootId >= 0) rootLemmas[rootId].add(i);
    }
    for (final ids in rootLemmas) {
      ids.sort((a, b) => lemmas[b].count.compareTo(lemmas[a].count));
    }
    return _Lexicon(
      List.unmodifiable([
        for (var i = 0; i < rootLetters.length; i++)
          RootInfo(
            id: i,
            letters: rootLetters[i],
            count: rootCounts[i],
            lemmaIds: List.unmodifiable(rootLemmas[i]),
          ),
      ]),
      List.unmodifiable(lemmas),
      meanings,
      Map.unmodifiable((data['moved'] as Map<String, dynamic>? ?? const {}).cast<String, String>()),
    );
  }

  final List<RootInfo> roots;
  final List<Lemma> lemmas;

  /// What the lemmas show in place of their English.
  final ShownTexts<String> meanings;
  final Map<String, String> movedKeys;
  final Map<String, Lemma> byKey;
  final Map<String, RootInfo> rootByLetters;
}
