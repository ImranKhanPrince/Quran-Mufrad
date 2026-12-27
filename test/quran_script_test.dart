import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';

/// The two texts of the Quran, one for each font: the same words, and signs
/// that the font can draw.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late QuranRepo repo;
  late QuranScript amiri;
  late QuranScript madinah;
  late List<Word> words;
  late List<List<int>> wordCounts;

  setUpAll(() async {
    repo = await QuranRepo.load();
    amiri = await repo.script(ArabicFont.amiri);
    madinah = await repo.script(ArabicFont.madinah);
    words = [];
    wordCounts = [];
    for (final meta in repo.surahs) {
      final surah = await repo.surah(meta.number);
      wordCounts.add([for (final ayah in surah.ayahs) ayah.words.length]);
      for (final ayah in surah.ayahs) {
        words.addAll(ayah.words);
      }
    }
  });

  Word at(int surah, int ayah, int word) =>
      words.firstWhere((w) => w.loc == WordLoc(surah, ayah, word));

  /// The letters of a word without marks, and without what the two texts write
  /// differently.
  String letters(String text) => text
      .replaceAll(RegExp('[\u064B-\u065F\u0670\u06D6-\u06ED\u0640\u200F\\sء]'), '')
      .replaceAll(RegExp('[ٱأإآ]'), 'ا')
      .replaceAll('ؤ', 'و')
      .replaceAll(RegExp('[ئي]'), 'ى');

  group('madinah.json', () {
    test('has as many words in every ayah', () async {
      final json = jsonDecode(await rootBundle.loadString('assets/data/madinah.json')) as Map;
      final counts = [
        for (final surah in json['surahs'] as List)
          [for (final ayah in surah as List) (ayah as List).length],
      ];
      expect(counts, wordCounts);
      expect(words, hasLength(77429));
    });

    test('has the same word at every place', () {
      final other = [
        for (final word in words)
          if (letters(madinah.textOf(word).text) != letters(word.text)) word.loc.label,
      ];
      // افْتَرَاهُ, which the other text writes ٱفۡتَرَىٰهُ as everywhere else.
      expect(other, ['11:13:3']);
      expect(madinah.textOf(at(2, 2, 4)).text, 'رَيۡبَۛ');
      expect(madinah.textOf(at(114, 6, 3)).text, 'وَٱلنَّاسِ');
    });

    test('the basmala is 1:1', () {
      expect(madinah.basmala.text, 'بِسۡمِ ٱللَّهِ ٱلرَّحۡمَٰنِ ٱلرَّحِيمِ');
      expect(letters(madinah.basmala.text), letters(amiri.basmala.text));
    });

    test('goes with the font it was checked with', () async {
      // Any change to the file, a newer version included, needs new checks; and
      // its licence allows none of ours.
      final font = File('assets/fonts/UthmanicHafs_V22.ttf');
      final sum = await Process.run('shasum', ['-a', '256', font.path]);
      expect(
        sum.stdout,
        startsWith('aa68bffce289b4c0ebac68e90502eb69e42356abcd1603cb2b8e99c2c723f145'),
      );
    }, skip: Platform.isWindows);
  });

  test('a text knows its font, and what a screen reader says', () {
    final word = at(2, 2, 4);
    for (final script in [amiri, madinah]) {
      for (final text in [
        script.textOf(word),
        script.plainTextOf(word),
        script.spell('آمَنَ'),
        script.basmala,
        script.ayahMark(7),
      ]) {
        expect(text.font, script.font);
      }
      expect(script.textOf(word).spoken, word.text);
      expect(script.plainTextOf(word).spoken, 'رَيْبَ');
      expect(script.spell('آمَنَ').spoken, 'آمَنَ');
    }
    expect(amiri.textOf(word).text, word.text);
    expect(amiri.spell('آمَنَ').text, 'آمَنَ');
    expect(amiri.textOf(at(2, 2, 1)), amiri.textOf(at(2, 2, 1)));
    // مِن is the same in both, but not the same thing to draw.
    expect(amiri.spell('مِن'), isNot(madinah.spell('مِن')));
  });

  group('open tanween in Amiri', () {
    final open = RegExp('[\u08F0-\u08F2]');

    test('has a sign of its own; the small meem is for tanween that turns into m', () {
      for (final (loc, drawn) in [
        (at(2, 2, 6), 'هُد\u08F0ى'),
        (at(2, 7, 12), 'عَظِيم\u08F1'),
        (at(2, 20, 24), 'شَىْء\u08F2'),
        (at(4, 58, 25), 'بَصِير\u08F0ا'),
        // Before a ba, in all three cases.
        (at(2, 95, 8), 'عَلِيم\u064C\u06E2'),
        (at(4, 58, 24), 'سَمِيع\u064B\u06E2ا'),
        (at(2, 99, 4), 'ءَايَـٰت\u064D\u06ED'),
      ]) {
        if (!open.hasMatch(drawn)) expect(drawn, loc.text, reason: loc.loc.label);
        expect(amiri.textOf(loc).text, drawn, reason: loc.loc.label);
        expect(amiri.plainTextOf(loc).text, drawn, reason: loc.loc.label);
        expect(amiri.textOf(loc).spoken, loc.text, reason: loc.loc.label);
        expect(amiri.spell(loc.text).spoken, loc.text, reason: loc.loc.label);
      }
    });

    test('stands wherever the mushaf in the Madinah font has it, and nowhere else', () {
      final inMadinah = RegExp('[\u065E\u0657\u0656]');
      var count = 0;
      for (final word in words) {
        final drawn = amiri.textOf(word).text;
        expect(
          open.hasMatch(drawn),
          inMadinah.hasMatch(madinah.textOf(word).text),
          reason: word.loc.label,
        );
        if (!open.hasMatch(drawn)) {
          expect(drawn, word.text, reason: word.loc.label);
          continue;
        }
        count++;
        // One sign for two, and not a letter or another sign touched.
        expect(drawn.length, word.text.length - 1, reason: word.loc.label);
        expect(
          drawn.replaceAll(open, ''),
          word.text.replaceAll(RegExp('[\u064B-\u064D][\u06E2\u06ED]'), ''),
          reason: word.loc.label,
        );
      }
      expect(count, 6643);
    });
  });

  test('the ayah mark: the digits of the Madinah font bring the ring with them', () {
    expect(amiri.ayahMark(282).text, '\u06DD\u0662\u0668\u0662');
    expect(madinah.ayahMark(282).text, '\u0662\u0668\u0662');
  });

  test('only Amiri has high and deep words', () {
    expect(amiri.isHigh(at(2, 2, 4)), isTrue);
    expect(amiri.isHigh(at(2, 2, 1)), isFalse);
    expect(amiri.isDeep(at(2, 142, 21)), isTrue); // مُّسْتَقِيمٍۢ
    expect(words.where((w) => madinah.isHigh(w) || madinah.isDeep(w)), isEmpty);
  });

  group('plainTextOf', () {
    void check(int surah, int ayah, int word, String signs, String plain) {
      final loc = at(surah, ayah, word);
      expect(madinah.textOf(loc).text, contains(RegExp('[$signs]')), reason: loc.loc.label);
      expect(madinah.plainTextOf(loc).text, plain, reason: loc.loc.label);
      expect(letters(amiri.plainTextOf(loc).text), letters(plain), reason: loc.loc.label);
    }

    test('leaves out the signs around the word', () {
      check(2, 5, 5, '\u06D6', 'رَّبِّهِمۡ');
      check(2, 26, 1, '\u06DE', 'إِنَّ'); // the quarter of a hizb
      check(22, 18, 37, '\u06E9', 'يَشَآءُ'); // sajdah, after a space
      check(16, 50, 7, '\u06E9', 'يُؤۡمَرُونَ'); // and without one
      check(7, 206, 11, '\u06E4', 'يَسۡجُدُونَ'); // its line as well
      check(84, 21, 6, '\u06E4', 'يَسۡجُدُونَ');
      check(75, 27, 2, '\u06DC', 'مَنۡ'); // a short pause
      check(36, 52, 6, '\u06DC', 'مَّرۡقَدِنَا'); // and one before another sign
    });

    test('keeps a seen that belongs to the word', () {
      for (final (surah, ayah, word) in [(2, 245, 14), (7, 69, 22), (52, 37, 7)]) {
        expect(madinah.plainTextOf(at(surah, ayah, word)).text, contains('\u06DC'));
      }
      expect(amiri.plainTextOf(at(2, 245, 14)).text, contains('\u06DC'));
    });

    test('leaves nothing over and takes no letter, in any word', () {
      final signs = RegExp('^[\\s\u06DE]|[\\s\u06D6-\u06DE\u06E4\u06E9\u200F]\$');
      for (final script in [amiri, madinah]) {
        for (final word in words) {
          final (whole, plain) = (script.textOf(word).text, script.plainTextOf(word).text);
          expect(plain, isNot(contains(signs)), reason: word.loc.label);
          expect(letters(plain), letters(whole), reason: word.loc.label);
        }
      }
    });
  });

  group('spell', () {
    test('writes the signs of the Madinah font', () {
      for (final (word, spelled) in const [
        ('رَحْمَـٰن', 'رَحۡمَٰن'), // sukun, and no tatweel under a dagger alif
        ('آمَنَ', 'ا\u0653مَنَ'), // the font has no آ
        ('ءَامَنُوا۟', 'ءَامَنُوا\u0652'), // the circle of a silent letter
        ('كِتَٰب', 'كِتَٰب'),
        ('رَحْمٰن', 'رَحۡمَٰن'), // the fatha a dagger alif stands on
        ('أَلِيمٌۭ', 'أَلِيم\u065E'), // open tanween
        ('هُدًۭى', 'هُد\u0657ى'),
        ('شَىْءٍۢ', 'شَىۡء\u0656'),
      ]) {
        expect(madinah.spell(word).text, spelled, reason: word);
      }
      // The one word with a rule of its own.
      final piece = at(
        2,
        72,
        4,
      ).segments.map((s) => s.form).firstWhere((f) => f.contains('\u0654'));
      expect(madinah.spell(piece).text, endsWith('\u0631\u064E\u0670\u0621\u06E1'));
      expect(madinah.textOf(at(2, 72, 4)).text, contains(madinah.spell(piece).text));
    });

    test('gives a silent waw no fatha', () {
      for (final (word, spelled) in const [
        ('ٱلصَّلَوٰةَ', 'ٱلصَّلَوٰةَ'),
        ('زَّكَوٰةَ', 'زَّكَوٰةَ'),
        ('حَيَوٰةِ', 'حَيَوٰةِ'),
        ('رِّبَوٰا۟', 'رِّبَوٰا\u0652'),
        // Spoken: the plurals.
        ('صَلَوَٰتٌ', 'صَلَوَٰتٌ'),
        ('سَمَـٰوَٰتِ', 'سَمَٰوَٰتِ'),
      ]) {
        expect(madinah.spell(word).text, spelled, reason: word);
      }
      // No piece of a word has a spoken waw where the word itself has not.
      final spoken = RegExp('\u0648\u0651?\u064E\u0670');
      final wrong = {
        for (final word in words)
          for (final segment in word.segments)
            if (spoken.hasMatch(madinah.spell(segment.form).text) &&
                !spoken.hasMatch(madinah.textOf(word).text))
              '${word.loc.label} ${segment.form}',
      };
      expect(wrong, isEmpty);
    });

    test('says how a ya at the end of a dictionary word is read', () {
      // The font draws that ya without dots. Where the corpus leaves out the
      // sign before it, the word would read as if it ended in a long a.
      bool inDictionary(String word) => repo.lemmas.any((lemma) => lemma.text == word);
      for (final word in const ['مُتَّقي', 'مُصَلّي', 'غاوي', 'ساهي']) {
        expect(inDictionary(word), isTrue, reason: word);
        expect(
          madinah.spell(word).text,
          '${word.substring(0, word.length - 1)}\u0650\u064A',
          reason: word,
        );
      }
      expect(inDictionary('كَي'), isTrue);
      for (final word in const ['كَي', 'نَعْلَي']) {
        expect(madinah.spell(word).text, endsWith('\u064E\u064A\u06E1'), reason: word);
      }
      // Words that say it already, and other endings, stay as they are.
      for (final word in const ['الَّذِي', 'فِي', 'نَبِيّ', 'لَقِيَ', 'هَدَى']) {
        expect(inDictionary(word), isTrue, reason: word);
        expect(madinah.spell(word).text, word, reason: word);
      }

      // Every dictionary word that ends in a ya now says how: a kasra, a
      // letter at rest, or a fatha with the ya at rest.
      final said = RegExp('[\u0650\u06E1]\u064A\$|\u064E\u064A\u06E1\$');
      var kasra = 0;
      var sukun = 0;
      for (final lemma in repo.lemmas) {
        if (!lemma.text.endsWith('\u064A')) continue;
        final spelled = madinah.spell(lemma.text).text;
        expect(said.hasMatch(spelled), isTrue, reason: lemma.text);
        if (spelled.endsWith('\u0650\u064A') && !lemma.text.endsWith('\u0650\u064A')) kasra++;
        if (spelled.endsWith('\u064A\u06E1')) sukun++;
      }
      expect(kasra, greaterThan(15));
      expect(sukun, greaterThan(0));

      // The rule is for dictionary words: no piece of a word of the Quran and
      // no verb form ends in a ya without its sign.
      final unsaid = RegExp('[\u0621-\u0626\u0628-\u063A\u0641-\u0648]\u0651?\u064A\$|\u064E\u064A\$');
      final others = {
        for (final lemma in repo.lemmas) ...[lemma.imperfect, lemma.imperative],
        for (final word in words)
          for (final segment in word.segments) segment.form,
        for (var form = 1; form <= 13; form++) ?familyInfo(form)?.perfect,
      };
      expect(others.where(unsaid.hasMatch), isEmpty);
    });

    test('uses only signs that stand in the text of that font', () {
      final known = {for (final word in words) ...madinah.textOf(word).text.runes};
      final asked = {
        for (final lemma in repo.lemmas) ...[lemma.text, lemma.imperfect, lemma.imperative],
        for (final word in words)
          for (final segment in word.segments) segment.form,
        for (var form = 1; form <= 13; form++) ?familyInfo(form)?.perfect,
      };
      expect(asked.length, greaterThan(12000));
      for (final word in asked) {
        final spelled = madinah.spell(word).text;
        expect(
          known.containsAll(spelled.runes),
          isTrue,
          reason: '$word ${[for (final r in spelled.runes) r.toRadixString(16)]}',
        );
      }
    });

    test('comes to the real text for nearly every word of the Quran', () {
      var same = 0;
      for (final word in words) {
        final spelled = madinah.spell(amiri.plainTextOf(word).spoken);
        if (spelled == madinah.plainTextOf(word)) same++;
      }
      expect(same / words.length, greaterThan(0.947));
    });
  });
}
