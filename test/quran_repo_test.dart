import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';

/// How the data is loaded: which files are read, when, and in what order.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _CountingBundle bundle;
  late QuranRepo repo;
  setUp(() async {
    bundle = _CountingBundle();
    repo = await QuranRepo.load(bundle: bundle);
    bundle.read.clear();
  });
  tearDown(() => QuranRepo.useIsolates = true);

  test('start-up reads only what it needs, and the first surah with it', () async {
    final bundle = _CountingBundle();
    await QuranRepo.load(bundle: bundle);
    expect(bundle.read.toSet(), {'meta.json', 'lexicon.json', 'deep-words.json', 'tags.json'});

    final repo = await QuranRepo.load(bundle: bundle, firstSurah: Future.value(2));
    expect(repo.surahIfLoaded(2)!.ayahs, hasLength(286));
    expect(repo.surahIfLoaded(2)!.meta, same(repo.meta(2)));
    expect(repo.surahIfLoaded(1), isNull);
  });

  test('start-up reads the Madinah text and font only for who has chosen it', () async {
    final bundle = _CountingBundle();
    final amiri = await QuranRepo.load(bundle: bundle, arabicFont: Future.value(ArabicFont.amiri));
    expect(bundle.read.toSet(), {'meta.json', 'lexicon.json', 'deep-words.json', 'tags.json'});
    expect(amiri.scriptIfLoaded(ArabicFont.amiri)!.font, ArabicFont.amiri);
    expect(amiri.scriptIfLoaded(ArabicFont.madinah), isNull);

    // Read beside the rest, not after it: all are asked for before one is there.
    bundle
      ..read.clear()
      ..hold = true;
    final loading = QuranRepo.load(
      bundle: bundle,
      firstSurah: Future.value(2),
      arabicFont: Future.value(ArabicFont.madinah),
    );
    await pumpEventQueue();
    expect(bundle.read.toSet(), containsAll(_madinahFiles));
    bundle.hold = false;
    final madinah = await loading;
    expect(madinah.scriptIfLoaded(ArabicFont.madinah)!.font, ArabicFont.madinah);
    expect(bundle.read.where(_madinahFiles.contains), hasLength(2));
  });

  test('a script is loaded once, when it is first asked for', () async {
    expect(await repo.script(ArabicFont.amiri), same(repo.uthmani));
    expect(bundle.read, isEmpty);
    final both = await Future.wait([
      repo.script(ArabicFont.madinah),
      repo.script(ArabicFont.madinah),
    ]);
    expect(both.first, same(both.last));
    expect(await repo.script(ArabicFont.madinah), same(both.first));
    expect(repo.scriptIfLoaded(ArabicFont.madinah), same(both.first));
    expect(bundle.read.toSet(), _madinahFiles);
    expect(bundle.read, hasLength(2));
  });

  test('a Madinah script that cannot be read does not stop the start', () async {
    for (final broken in _madinahFiles) {
      final bundle = _CountingBundle()..missing = broken;
      final repo = await QuranRepo.load(
        bundle: bundle,
        arabicFont: Future.value(ArabicFont.madinah),
      );
      expect(repo.lemmas, isNotEmpty);
      expect(repo.scriptIfLoaded(ArabicFont.madinah), isNull);
      // And it is tried again when it is asked for.
      await expectLater(repo.script(ArabicFont.madinah), throwsA(anything));
      bundle.missing = null;
      expect((await repo.script(ArabicFont.madinah)).font, ArabicFont.madinah);
    }
  });

  test('a first surah that cannot be read does not stop the start', () async {
    for (final surah in [Future<int>.error('no settings'), Future.value(115)]) {
      final repo = await QuranRepo.load(firstSurah: surah);
      expect(repo.lemmas, isNotEmpty);
    }
  });

  test('the first place of every word is there without its surah or occ.json', () async {
    expect(repo.firstWordIfReady(repo.lemmas.first), isNull);
    await repo.warmUp();
    for (final lemma in repo.lemmas) {
      expect(repo.firstWordIfReady(lemma)!.lemmaId, lemma.id);
    }
    expect(await repo.firstOccurrence(repo.lemmas.last), isA<WordLoc>());
    await repo.warmUp();
    expect(bundle.read, ['first.json']);

    // And it is the word the text has there.
    for (final lemma in repo.lemmas) {
      final word = repo.firstWordIfReady(lemma)!;
      final places = await repo.occurrences(lemma);
      // The first of the verb the entry is listed as, not of another family.
      expect(word.loc, places.firstWhere((p) => lemma.formAt(p) == lemma.form), reason: lemma.key);
      _expectSame(word, await repo.wordAt(word.loc));
    }
    const passed = {
      'لَمَسُ|لمس': WordLoc(6, 7, 7), // not لَـٰمَسْتُمُ of 4:43
      'دَلَّ|دلل': WordLoc(20, 40, 6),
      'دَنا|دنو': WordLoc(53, 8, 2), // not يُدْنِينَ of 33:59
      'تَمارَ|مري': WordLoc(53, 55, 4), // not يُمَارُونَ of 42:18
    };
    for (final MapEntry(:key, value: loc) in passed.entries) {
      expect(repo.firstWordIfReady(repo.lemmaByKey(key)!)!.loc, loc, reason: key);
    }
  });

  test('the first place of each tense of every verb', () async {
    await repo.warmUp();
    final firsts = <(int, String), Word>{};
    for (final meta in repo.surahs) {
      for (final ayah in (await repo.surah(meta.number)).ayahs) {
        for (final word in ayah.words) {
          if (word.lemmaId < 0 || !repo.lemmas[word.lemmaId].isVerb) continue;
          // دَنَا has an imperfect only where it is أَدْنَى.
          final lemma = repo.lemmas[word.lemmaId];
          if (lemma.formAt(word.loc) != lemma.form) continue;
          for (final tense in ['PERF', 'IMPF', 'IMPV']) {
            if (word.tags.has(tense)) firsts.putIfAbsent((word.lemmaId, tense), () => word);
          }
        }
      }
    }
    var later = 0;
    for (final lemma in repo.lemmas) {
      for (final tense in ['PERF', 'IMPF', 'IMPV']) {
        final word = repo.firstWordIfReady(lemma, tense: tense);
        final first = firsts[(lemma.id, tense)];
        expect(word == null, first == null, reason: '${lemma.key} $tense');
        if (word == null) continue;
        expect(word.tags.has(tense), isTrue);
        if (word.loc == first!.loc) {
          _expectSame(word, first);
        } else {
          // Only to pass over a passive or a form of another verb.
          expect(word.loc.packed, greaterThan(first.loc.packed));
          later++;
        }
      }
    }
    expect(later, inInclusiveRange(1, 200));
    bundle.read.clear();
    // These took 15 and more surah files.
    for (final (key, tense) in [('تَوَلَّى|ولي', 'IMPV'), ('أَشْرَكَ|شرك', 'IMPV'), ('غَفَرَ|غفر', 'PERF')]) {
      final word = await repo.firstWordOfTense(repo.lemmaByKey(key)!, tense);
      expect(word!.tags.has(tense), isTrue);
    }
    expect(bundle.read, isEmpty);
    // أُنزِلَ comes first, but the perfect he looks for is أَنزَلَ.
    final sentDown = repo.lemmaByKey('أَنزَلَ|نزل')!;
    expect(repo.firstWordIfReady(sentDown)!.tags.has('PASS'), isTrue);
    expect(repo.firstWordIfReady(sentDown, tense: 'PERF')!.tags.has('PASS'), isFalse);
  });

  test('the surah used last is kept, the one not used longest is dropped', () async {
    for (var n = 1; n <= 16; n++) {
      await repo.surah(n);
    }
    expect(repo.surahIfLoaded(1), isNotNull); // used again
    expect(repo.wordIfLoaded(const WordLoc(2, 3, 2)), isNotNull);
    await repo.surah(17);
    await repo.surah(18);
    expect(repo.surahIfLoaded(1), isNotNull);
    expect(repo.surahIfLoaded(2), isNotNull);
    expect(repo.surahIfLoaded(3), isNull);
    expect(repo.surahIfLoaded(4), isNull);
    expect(repo.surahIfLoaded(5), isNotNull);
  });

  test('two surahs are read at a time, the one asked for last first', () async {
    bundle.hold = true;
    final all = [for (var n = 80; n < 90; n++) repo.surah(n)];
    final again = repo.surah(82);
    await pumpEventQueue();
    expect(bundle.read, ['surah/080.json', 'surah/081.json']);
    bundle.hold = false;
    final loaded = await Future.wait(all);
    expect([for (final s in loaded) s.meta.number], [for (var n = 80; n < 90; n++) n]);
    expect(await again, same(loaded[2]));
    expect(bundle.read.skip(2).take(3), ['surah/082.json', 'surah/089.json', 'surah/088.json']);
    expect(bundle.read, hasLength(10));
  });

  test('a file that failed is tried again', () async {
    bundle.broken = true;
    await expectLater(repo.surah(3), throwsA(isA<FlutterError>()));
    await expectLater(repo.warmUp(), throwsA(isA<FlutterError>()));
    bundle.broken = false;
    expect((await repo.surah(3)).ayahs, hasLength(200));
    expect(await repo.firstWord(repo.lemmas.first), isA<Word>());
  });

  test('without isolates, as on the web, the data is the same', () async {
    final there = await repo.surah(2);
    QuranRepo.useIsolates = false;
    final web = await QuranRepo.load(firstSurah: 2);
    final here = web.surahIfLoaded(2)!;
    expect(here.ayahs, hasLength(there.ayahs.length));
    for (final (i, ayah) in here.ayahs.indexed) {
      expect(ayah.translation, there.ayahs[i].translation);
      for (final (k, word) in ayah.words.indexed) {
        _expectSame(word, there.ayahs[i].words[k]);
      }
    }
    final index = await web.loadSearchIndex();
    final script = await web.script(ArabicFont.madinah);
    QuranRepo.useIsolates = true;
    expect(index.looseForms, (await repo.loadSearchIndex()).looseForms);
    for (final ayah in here.ayahs) {
      for (final word in ayah.words) {
        expect(script.textOf(word), (await repo.script(ArabicFont.madinah)).textOf(word));
      }
    }
    expect((await web.occurrences(web.lemmas.first)).length, web.lemmas.first.count);
  });
}

const _madinahFiles = {'madinah.json', 'assets/fonts/UthmanicHafs_V22.ttf'};

void _expectSame(Word a, Word b) {
  Object of(Word w) => (
        w.loc,
        w.text,
        w.gloss,
        w.translit,
        w.lemmaId,
        w.mainSegment,
        [for (final s in w.segments) '${s.form} ${s.tags}'].join(' + '),
      );
  expect(of(a), of(b));
}

/// The app's assets, with a list of the files that were read.
class _CountingBundle extends AssetBundle {
  final List<String> read = [];
  bool broken = false;

  /// One file that is not there.
  String? missing;

  /// Files asked for now are given out when this is false again.
  bool get hold => _held != null;
  Completer<void>? _held;
  set hold(bool value) {
    if (value) {
      _held = Completer();
    } else {
      _held?.complete();
      _held = null;
    }
  }

  @override
  Future<ByteData> load(String key) async {
    final file = key.replaceFirst('assets/data/', '');
    read.add(file);
    if (_held case final held?) await held.future;
    if (file == missing) throw FlutterError('no $key');
    if (broken) throw FlutterError('no $key');
    return rootBundle.load(key);
  }

  @override
  Future<T> loadStructuredData<T>(String key, Future<T> Function(String value) parser) =>
      rootBundle.loadStructuredData(key, parser);
}
