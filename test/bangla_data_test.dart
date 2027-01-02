import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';

/// The Bangla data, and how the app changes between it and the English.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final letter = RegExp('[\u0985-\u09B9]');

  void expectBangla(String text, String where) {
    expect(text, matches(letter), reason: where);
    expect(text, text.trim(), reason: where);
    expect(text, BanglaText.normal(text), reason: '$where is not NFC');
  }

  late _WatchedBundle bundle;
  setUp(() => bundle = _WatchedBundle());
  tearDown(() => QuranRepo.useIsolates = true);

  Future<Object?> json(String file) async =>
      jsonDecode(await rootBundle.loadString('assets/data/$file', cache: false));

  /// What is shown of a surah.
  List<Object> textsOf(Surah surah) => [
        for (final ayah in surah.ayahs)
          (ayah.translation, [for (final word in ayah.words) word.gloss].join('|')),
      ];

  group('the files', () {
    test('every surah lines up with the English, and nothing is empty', () async {
      var ayahs = 0, words = 0;
      for (var n = 1; n <= 114; n++) {
        final file = 'surah/${'$n'.padLeft(3, '0')}.json';
        final english = (await json(file) as Map)['ayahs'] as List;
        final bangla = (await json('bn/$file') as Map);
        expect(bangla['n'], n);
        final there = bangla['ayahs'] as List;
        expect(there, hasLength(english.length), reason: file);
        for (final (i, ayah) in there.indexed) {
          final place = '$n:${i + 1}';
          final glosses = (ayah['g'] as List).cast<String>();
          expect(glosses, hasLength((english[i]['w'] as List).length), reason: place);
          for (final gloss in glosses) {
            expectBangla(gloss, place);
            expect(gloss, isNot(matches(RegExp("\"|''|\\s\\s"))), reason: '$place $gloss');
          }
          final translation = ayah['t'] as String;
          expectBangla(translation, place);
          expect(translation, isNot(matches(RegExp(r'[\[\]]'))), reason: '$place: a footnote mark');
          ayahs++;
          words += glosses.length;
        }
      }
      expect((ayahs, words), (6236, 77429));
    });

    test('every dictionary word has a meaning, every surah a name', () async {
      final repo = await QuranRepo.load(language: AppLanguage.bn);
      expect(repo.lemmas, hasLength(4721));
      for (final lemma in repo.lemmas) {
        expectBangla(lemma.gloss, lemma.key);
      }
      expect({for (final surah in repo.surahs) surah.name}, hasLength(114));
      for (final surah in repo.surahs) {
        expectBangla(surah.name, '${surah.number}');
        expectBangla(surah.meaning, '${surah.number}');
      }
      final cow = repo.meta(2);
      expect((cow.name, cow.meaning), ('আল-বাকারা', 'গাভী'));
      expect((cow.nameEn, cow.meaningEn), ('Al-Baqarah', 'The Cow'));
      expect(repo.meta(17).otherNames, ['বনী ইসরাঈল']);
    });

    test('a first place has the gloss of its surah, in every tense', () async {
      final repo = await QuranRepo.load(language: AppLanguage.bn);
      final glosses = <int, String>{};
      for (var s = 1; s <= 114; s++) {
        final ayahs = (await json('bn/surah/${'$s'.padLeft(3, '0')}.json') as Map)['ayahs'] as List;
        for (final (a, ayah) in ayahs.indexed) {
          for (final (w, gloss) in (ayah['g'] as List).indexed) {
            glosses[WordLoc(s, a + 1, w + 1).packed] = gloss as String;
          }
        }
      }
      for (final lemma in repo.lemmas) {
        for (final word in [
          await repo.firstWord(lemma),
          repo.firstWordIfReady(lemma),
          if (lemma.isVerb)
            for (final tense in ['PERF', 'IMPF', 'IMPV'])
              ?await repo.firstWordOfTense(lemma, tense),
        ]) {
          expect(word!.gloss, glosses[word.loc.packed], reason: '${lemma.key} ${word.loc}');
        }
      }
    });
  });

  group('English', () {
    test('opens no Bangla file', () async {
      for (final language in <FutureOr<AppLanguage>?>[
        null,
        AppLanguage.en,
        Future.value(AppLanguage.en),
      ]) {
        final repo = await QuranRepo.load(bundle: bundle, language: language, firstSurah: 2);
        await repo.surah(1);
        await repo.warmUp();
        await RootDictionary.of(repo).loadSearch();
        await repo.occurrences(repo.lemmas.first);
        RootDictionary.of(repo).search('বিশ্বাস');
        await repo.setLanguage(AppLanguage.en);
        expect(repo.language.value, AppLanguage.en);
        expect(repo.meta(2).name, 'Al-Baqarah');
        expect(repo.meta(2).meaning, 'The Cow');
        expect(repo.meta(2).otherNames, isEmpty);
        expect(repo.lemmas.every((lemma) => lemma.gloss == lemma.glossEn), isTrue);
      }
      expect(bundle.read.where((file) => file.startsWith('bn/')), isEmpty);
      expect(bundle.read, contains('search.json'));
    });

    test('is the start if the choice cannot be read', () async {
      final repo = await QuranRepo.load(
        bundle: bundle,
        language: Future<AppLanguage>.delayed(Duration.zero, () => throw StateError('no file')),
      );
      expect(repo.language.value, AppLanguage.en);
    });
  });

  group('Bangla', () {
    test('at the start, with the first surah', () async {
      final repo = await QuranRepo.load(
        bundle: bundle,
        language: Future.value(AppLanguage.bn),
        firstSurah: Future.value(1),
      );
      expect(repo.language.value, AppLanguage.bn);
      expect(bundle.read.where((file) => file.startsWith('bn/')).toSet(),
          {'bn/lexicon.json', 'bn/surah/001.json'});
      final ayah = repo.surahIfLoaded(1)!.ayah(1);
      expectBangla(ayah.translation, '1:1');
      expectBangla(ayah.words.first.gloss, '1:1:1');
      expect(ayah.words.first.text, isNotEmpty);
    });

    test('and back: the English is the same as before', () async {
      final repo = await QuranRepo.load(firstSurah: 2);
      final dictionary = RootDictionary.of(repo);
      await dictionary.loadSearch();
      final word = await repo.firstWord(repo.lemmas.first);
      final meanings = [for (final lemma in repo.lemmas) lemma.gloss];
      final names = [for (final surah in repo.surahs) (surah.name, surah.meaning)];
      final summary = dictionary.summaryOf(repo.rootByLetters('أمن')!);
      final baqarah = repo.surahIfLoaded(2)!, fatihah = await repo.surah(1);
      await repo.surah(2); // the last one that was used
      final lemma = repo.lemmaByKey('آمَنَ|أمن')!;
      final index = await repo.loadSearchIndex();
      expect(index.bangla, isNull);

      final heard = <AppLanguage>[];
      repo.language.addListener(() {
        heard.add(repo.language.value);
        // Everything is there when the listeners are told.
        expect(repo.surahIfLoaded(2), isNotNull);
        expect(repo.firstWordIfReady(repo.lemmas.first), isNotNull);
        expect(index.bangla, repo.language.value == AppLanguage.bn ? isNotNull : isNull);
      });
      await repo.setLanguage(AppLanguage.bn);

      expect(heard, [AppLanguage.bn]);
      expect(repo.surahIfLoaded(1), isNull, reason: 'it was English');
      for (final (surah, english) in [(repo.surahIfLoaded(2)!, baqarah), (await repo.surah(1), fatihah)]) {
        for (final (i, ayah) in surah.ayahs.indexed) {
          expectBangla(ayah.translation, ayah.label);
          for (final (k, word) in ayah.words.indexed) {
            final there = english.ayahs[i].words[k];
            expectBangla(word.gloss, word.loc.label);
            expect((word.loc, word.text, word.translit, word.lemmaId, word.mainSegment),
                (there.loc, there.text, there.translit, there.lemmaId, there.mainSegment));
          }
        }
      }
      expect(repo.lemmaByKey('آمَنَ|أمن'), same(lemma));
      expectBangla(lemma.gloss, lemma.key);
      expect(lemma.glossEn, meanings[lemma.id]);
      expectBangla(repo.firstWordIfReady(repo.lemmas.first)!.gloss, 'the first place');
      expectBangla(dictionary.summaryOf(repo.rootByLetters('أمن')!), 'the summary');
      expect(await repo.loadSearchIndex(), same(index));

      await repo.setLanguage(AppLanguage.en);
      expect(heard, [AppLanguage.bn, AppLanguage.en]);
      expect(textsOf(await repo.surah(2)), textsOf(baqarah));
      expect(textsOf(await repo.surah(1)), textsOf(fatihah));
      expect([for (final lemma in repo.lemmas) lemma.gloss], meanings);
      expect([for (final surah in repo.surahs) (surah.name, surah.meaning)], names);
      expect((await repo.firstWord(repo.lemmas.first)).gloss, word.gloss);
      expect(dictionary.summaryOf(repo.rootByLetters('أمن')!), summary);
    });

    test('reads for a change only what was in memory', () async {
      final repo = await QuranRepo.load(bundle: bundle);
      await repo.setLanguage(AppLanguage.bn);
      expect(bundle.read.where((file) => file.startsWith('bn/')), ['bn/lexicon.json']);
      await repo.warmUp();
      await repo.loadSearchIndex();
      await repo.loadSearchIndex();
      expect(bundle.read.where((file) => file.startsWith('bn/')),
          ['bn/lexicon.json', 'bn/first.json', 'bn/search.json']);
    });

    test('the last of several changes has its way', () async {
      final repo = await QuranRepo.load(firstSurah: 1);
      var heard = 0;
      repo.language.addListener(() => heard++);
      final there = repo.setLanguage(AppLanguage.bn);
      await repo.setLanguage(AppLanguage.en);
      await there;
      expect((repo.language.value, heard), (AppLanguage.en, 0));
      expect(repo.lemmas.first.gloss, repo.lemmas.first.glossEn);

      await Future.wait([
        repo.setLanguage(AppLanguage.bn),
        repo.setLanguage(AppLanguage.en),
        repo.setLanguage(AppLanguage.bn),
      ]);
      expect((repo.language.value, heard), (AppLanguage.bn, 1));
      expectBangla(repo.surahIfLoaded(1)!.ayah(2).translation, '1:2');
    });

    test('what is being read during a change comes in the new language', () async {
      final repo = await QuranRepo.load(bundle: bundle);
      bundle.held = {'surah/003.json', 'first.json', 'search.json'};
      final surah = repo.surah(3);
      final word = repo.firstWord(repo.lemmas.first);
      final index = repo.loadSearchIndex();
      await repo.setLanguage(AppLanguage.bn);
      bundle.release();
      expectBangla((await surah).ayah(1).translation, '3:1');
      expectBangla((await word).gloss, 'the first place');
      expect((await index).bangla, isNotNull);
      expectBangla(repo.surahIfLoaded(3)!.ayah(1).words.first.gloss, '3:1:1');
    });

    test('a file that cannot be read leaves all as it was', () async {
      for (final missing in ['bn/lexicon.json', 'bn/surah/001.json', 'bn/first.json']) {
        final bundle = _WatchedBundle()..missing = missing;
        final repo = await QuranRepo.load(bundle: bundle, firstSurah: 1);
        await repo.warmUp();
        final english = repo.surahIfLoaded(1);
        await expectLater(repo.setLanguage(AppLanguage.bn), throwsA(isA<FlutterError>()));
        expect(repo.language.value, AppLanguage.en);
        expect(repo.surahIfLoaded(1), same(english));
        expect(repo.meta(1).name, 'Al-Fatihah');
        expect(repo.lemmas.first.gloss, repo.lemmas.first.glossEn);
        bundle.missing = null;
        await repo.setLanguage(AppLanguage.bn);
        expect(repo.language.value, AppLanguage.bn);
      }
    });

    test('is the same without isolates, as on the web', () async {
      final there = await QuranRepo.load(language: AppLanguage.bn);
      final surah = await there.surah(2);
      final words = (await there.loadSearchIndex()).bangla!;
      QuranRepo.useIsolates = false;
      final web = await QuranRepo.load(language: AppLanguage.bn, firstSurah: 2);
      expect(textsOf(web.surahIfLoaded(2)!), textsOf(surah));
      final found = (await web.loadSearchIndex()).bangla!.find(web.lemmas, 'নামাজ পড়া');
      expect(found, isNotEmpty);
      expect(found, words.find(there.lemmas, 'নামাজ পড়া'));
    });
  });
}

/// The app's assets, with a list of the files that were read.
class _WatchedBundle extends AssetBundle {
  final List<String> read = [];

  /// A file that is not there.
  String? missing;

  /// Files that are only given out after [release].
  Set<String> held = {};
  final Completer<void> _released = Completer();
  void release() => _released.complete();

  @override
  Future<ByteData> load(String key) async {
    final file = key.replaceFirst('assets/data/', '');
    read.add(file);
    if (file == missing) throw FlutterError('no $file');
    if (held.contains(file)) await _released.future;
    return rootBundle.load(key);
  }

  @override
  Future<T> loadStructuredData<T>(String key, Future<T> Function(String value) parser) =>
      throw UnimplementedError();
}
