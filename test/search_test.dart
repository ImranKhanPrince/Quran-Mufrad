import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/features/library/library_filter.dart';

final _brackets = RegExp(r'\([^)]*\)|\[[^\]]*\]');

/// Search in the dictionary, over the index made by tool/search_index.py.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late QuranRepo repo;
  late RootDictionary dictionary;
  setUpAll(() async {
    repo = await QuranRepo.load();
    dictionary = RootDictionary.of(repo);
    await dictionary.loadSearch();
  });

  /// Root letters, or the word itself where there is no root.
  String name(RootMatch m) => m.root?.letters ?? m.via!.text;
  List<String> names(String query) => dictionary.search(query).map(name).toList();
  RootMatch first(String query) => dictionary.search(query).first;
  Lemma lemma(String key) => repo.lemmaByKey(key) ?? fail('no word $key');
  bool isOf(RootMatch m, Lemma l) =>
      l.hasRoot ? m.root?.id == l.rootId : m.root == null && m.via!.id == l.id;

  group('Arabic', () {
    test('a spelling of a word that was listed a second time finds the one entry it is now', () {
      var checked = 0;
      for (final line in File('test/support/moved_keys.txt').readAsLinesSync()) {
        final [gone, stays] = line.split('\t');
        final word = gone.split('|').first;
        // Each is also how another word is written: بادِي of 11:27, and بُنَىَّ "my little son".
        if (word == 'بادي' || word == 'بُنَىّ') continue;
        final entry = lemma(stays);
        // As the dictionary had it, with its signs and without.
        for (final typed in [word, stripMarks(word)]) {
          final rows = dictionary.search(typed);
          final at = rows.indexWhere((m) => isOf(m, entry));
          // These are also how other words are written, or a root, which come first.
          final others = typed == 'عصي' || word == 'رِب' || word == 'فِئَت';
          expect(at, inInclusiveRange(0, others ? 1 : 0), reason: typed);
          // Without its signs فتى is also how its root is typed, and so are شهب and
          // خضر: that can be the row of the root, which names no word.
          final isRoot = foldArabic(typed) == foldArabic(entry.key.split('|').last);
          if (isRoot && rows[at].via == null) continue;
          expect(rows[at].via?.key, stays, reason: typed);
        }
        checked++;
      }
      expect(checked, 90);
    });

    test('the two words of بدو that look alike are each found', () {
      expect(first('بادي').root!.letters, 'بدو');
      expect(first('بادِي').via!.count, 1);
      expect(first('البادِ').via, lemma('باد|بدو'));
    });

    test('a word as it stands in the Quran, or as it is typed today, leads to its root', () {
      const expected = {
        'يؤمنون': ('أمن', 'آمَنَ'),
        'يُؤْمِنُونَ': ('أمن', 'آمَنَ'),
        'المتقين': ('وقي', 'مُتَّقي'),
        'الصراط': ('صرط', 'صِراط'),
        'الكتاب': ('كتب', 'كِتاب'),
        'الكتب': ('كتب', 'كِتاب'),
        'الرحمن': ('رحم', 'رَحْمٰن'),
        'يوقنون': ('يقن', 'أَيْقَنَ'),
        'نستعين': ('عون', 'اسْتَعانَ'),
        'اهدنا': ('هدي', 'هَدَى'),
        'ملائكة': ('ملك', 'مَلَك'),
        'الملائكة': ('ملك', 'مَلَك'),
        'مومن': ('أمن', 'مُؤْمِن'),
        'مؤمن': ('أمن', 'مُؤْمِن'),
        'السموات': ('سمو', 'سَماء'),
        'السماوات': ('سمو', 'سَماء'),
        // Copied from an ayah, with its pause sign.
        'ٱلْمُتَّقِينَ ۛ': ('وقي', 'مُتَّقي'),
        'ٱلصَّلَوٰةَ': ('صلو', 'صَلاة'),
        // Letters the Quran leaves out or writes small.
        'الصلاة': ('صلو', 'صَلاة'),
        'الليل': ('ليل', 'لَيْل'),
        'النبيين': ('نبأ', 'نَبِيّ'),
        'هداهم': ('هدي', 'هَدَى'),
        'القرآن': ('قرأ', 'قُرْءان'),
        'الربا': ('ربو', 'رِبا'),
        'يا أيها': ('أيي', 'أَيّ'),
        // A Persian or Urdu keyboard.
        'کتاب': ('كتب', 'كِتاب'),
      };
      for (final MapEntry(key: query, value: (root, word)) in expected.entries) {
        final match = first(query);
        expect(match.root?.letters, root, reason: query);
        expect(match.kind, RootMatchKind.word, reason: query);
        expect(stripMarks(match.via!.text), stripMarks(word), reason: query);
      }
    });

    test('the row of a root names the word that was typed, not another of the root', () {
      // ذِكْرَى letter for letter, and no ذِكْر with "my"; the noun of لَا جَرَمَ; forms that no
      // rule makes: يَذَّكَّرُ, بَنُوا۟, ٱلْعُلَى.
      const expected = {
        'ذِكْرَى': 'ذِكْرَى|ذكر', 'جَرَمَ': 'جَرَم|جرم', 'أَقَلَّ': 'أَقَلّ|قلل', 'أَحَقَّ': 'أَحَقّ|حقق', //
        'أَشَقُّ ۖ': 'أَشَقّ|شقق', 'يَذَّكَّرُ': 'تَذَكَّرَ|ذكر', 'بَنُوٓا۟': 'ابْن|بني',
        'ٱلْعُلَىٰ': 'عُلْيا|علو',
      };
      for (final MapEntry(key: query, value: key) in expected.entries) {
        expect(first(query).via, repo.lemmaByKey(key), reason: query);
        expect(repo.lemmaByKey(key), isNotNull, reason: key);
      }
      // "About what", before the uncle that is written with the same letters.
      expect(first('عَمَّ').via!.key, 'عَن|');
    });

    test('root letters with hamza in any spelling', () {
      const expected = {
        'سءل': 'سأل',
        'سأل': 'سأل',
        'سال': 'سأل',
        'ء م ن': 'أمن',
        'أ م ن': 'أمن',
        'امن': 'أمن',
        'شيء': 'شيأ',
        'شئ': 'شيأ',
        'هدى': 'هدي',
      };
      for (final MapEntry(key: query, value: root) in expected.entries) {
        final match = first(query);
        expect(match.root?.letters, root, reason: query);
        expect(match.kind, RootMatchKind.root, reason: query);
        expect(match.via, isNull);
      }
    });

    test('words without a root', () {
      const expected = {
        'جهنم': 'جَهَنَّم',
        'الذي': 'الَّذِي',
        'الذين': 'الَّذِي',
        'موسى': 'مُوسَى',
        'إبراهيم': 'إِبْراهِيم',
        'في': 'فِي',
        'ما': 'ما',
        'أولئك': 'ذا',
      };
      for (final MapEntry(key: query, value: word) in expected.entries) {
        final match = first(query);
        expect(match.root, isNull, reason: query);
        expect(match.kind, RootMatchKind.word, reason: query);
        expect(stripMarks(match.via!.text), stripMarks(word), reason: query);
      }
    });

    test('every form of the Quran finds its own word', () async {
      final index = await repo.loadSearchIndex();
      final typed = <String, Lemma>{};
      for (final meta in repo.surahs) {
        for (final ayah in (await repo.surah(meta.number)).ayahs) {
          for (final word in ayah.words) {
            final lemma = repo.lemmaOf(word);
            if (lemma == null) continue;
            // The folding of the build and that of the app agree.
            final folded = foldArabic(word.text).replaceAll(' ', '');
            expect(index.forms[lemma.id], contains(' $folded '), reason: word.loc.label);
            typed.putIfAbsent(word.text, () => lemma);
          }
        }
      }
      expect(typed.length, greaterThan(20000));
      var i = 0, asked = 0, atOnce = 0;
      typed.forEach((text, lemma) {
        if (i++ % 60 != 0) return;
        final matches = dictionary.search(text);
        final at = matches.indexWhere((m) => isOf(m, lemma));
        expect(at, inInclusiveRange(0, 5), reason: text);
        asked++;
        if (at == 0) atOnce++;
      });
      // Nearly always as the first. Not أَلَّا, which is أَنْ and لا.
      expect(atOnce, greaterThan(asked * 0.98));
    });

    test('every spelling that could be of several words finds its own first', () async {
      final index = await repo.loadSearchIndex();
      int resultOf(Lemma l) => l.hasRoot ? l.rootId : -1 - l.id;
      int idOf(RootMatch m) => m.root?.id ?? -1 - m.via!.id;
      final byForm = <String, Set<int>>{};
      for (final l in repo.lemmas) {
        for (final form in index.forms[l.id].split(' ')) {
          (byForm[form] ??= {}).add(resultOf(l));
        }
      }
      for (final r in repo.roots) {
        (byForm[foldArabic(r.letters)] ??= {}).add(r.id);
      }
      final signed = <String, Set<int>>{}, bare = <String, Set<int>>{};
      for (final meta in repo.surahs) {
        for (final ayah in (await repo.surah(meta.number)).ayahs) {
          for (final word in ayah.words) {
            final lemma = repo.lemmaOf(word);
            if (lemma == null) continue;
            final folded = foldArabic(word.text).replaceAll(' ', '');
            if (byForm[folded]!.length < 2) continue;
            (signed[word.text] ??= {}).add(resultOf(lemma));
            (bare[folded] ??= {}).add(resultOf(lemma));
          }
        }
      }
      expect(signed.length, greaterThan(700));
      List<String> wrong(Map<String, Set<int>> typed) => [
            for (final MapEntry(key: text, value: own) in typed.entries)
              if (!own.contains(idOf(first(text)))) text,
          ];
      expect(wrong(signed), isEmpty);
      // Without signs it is a root (نقص) or a more frequent word (هاد).
      expect(wrong(bare).length, lessThan(45), reason: '${wrong(bare)}');
    }, timeout: const Timeout(Duration(minutes: 2)));

    test('what is typed with its signs is that very word', () {
      const expected = {
        'بُكْمٌ': 'بكم', 'ٱلْبَابَ': 'بوب', 'ٱلْبَابِ ۚ': 'بوب', 'جُزْءًۭا': 'جزأ', 'جُزْءًا ۚ': 'جزأ',
        'مَنًّۭا': 'منن', 'مَنًّۢا': 'منن', 'تَمُنُّوا۟': 'منن', 'يُرِدْ': 'رود', 'يُرِدِ': 'رود',
        'خَافَتْ': 'خوف', 'وَلِـِّۧىَ': 'ولي', 'وَلَّىٰ': 'ولي', 'إِلًّۭا': 'ألل', 'لَيْلًا': 'ليل',
        'لَيْلًۭا': 'ليل', 'عَـٰلِيَهَا': 'علو', 'عَـٰلِيَهُمْ': 'علو', 'وَهَمَّ': 'همم', 'قُدَّ': 'قدد',
        'تَعُدُّوا۟': 'عدد', 'لُّدًّۭا': 'لدد', 'أَيُّنَآ': 'أيي', 'يُجَارُ': 'جور', 'لَهْوٌۭ': 'لهو',
        'لَهْوَ': 'لهو', 'فَانٍۢ': 'فني', 'نُقِرَ': 'نقر', 'لَّمًّۭا': 'لمم',
        // With the letters of today, or one word beside another.
        'الإيمان': 'أمن', 'الايمان': 'أمن', 'ٱلْإِيمَـٰن': 'أمن', 'إِيمَـٰنِكُمْ': 'أمن', 'هَادٍ': 'هدي',
        'هادٍ': 'هدي', 'نَقُصُّ': 'قصص', 'عَدَا': 'عدو',
        // One letter for the alif and the wave over it.
        'ج\u064E\u0622ء\u064E': 'جيأ',
      };
      for (final MapEntry(key: query, value: root) in expected.entries) {
        expect(first(query).root?.letters, root, reason: query);
      }
      const rootless = {
        'نَعَمْ': 'نَعَم|', 'قَـٰرُونَ': 'قارُون|', 'فَأَيْنَ': 'أَيْن|', 'وَأَمَّا': 'أَمّا|', 'فَأَمَّا': 'أَمّا|',
        'وَلَمَّا': 'لَمّا|', 'إِذًۭا': 'إِذًا|', 'أَلَّا': 'أَن|', 'أَلَمْ': 'لَم|',
      };
      for (final MapEntry(key: query, value: key) in rootless.entries) {
        expect(isOf(first(query), lemma(key)), isTrue, reason: '$query: ${name(first(query))}');
      }
      // The word of the root is shown that was typed.
      expect(first('ٱلْإِيمَـٰن').via, lemma('إِيمان|أمن'));
      expect(first('الايمان').via, lemma('إِيمان|أمن'));
      expect(stripMarks(first('هَادٍ').via!.text), 'هاد');
    });

    test('the letters of a root are first unless they are far more often another word', () {
      for (final letters in ['ملك', 'علم', 'نقص', 'وصل', 'يسر', 'يمن', 'كتب', 'قول', 'رحم']) {
        expect(first(letters).kind, RootMatchKind.root, reason: letters);
        expect(names(letters).first, letters);
      }
      const words = {'لهم': 'ل|', 'وقد': 'قَد|', 'بسم': 'اسْم|سمو', 'قيل': 'قالَ|قول'};
      for (final MapEntry(key: query, value: key) in words.entries) {
        expect(isOf(first(query), lemma(key)), isTrue, reason: query);
      }
      expect(names('لهم'), contains('لهم'));
    });

    test('each word of a phrase has its best answer before the rest', () {
      expect(names('من ربهم').take(2), ['ربب', 'مِن']);
      expect(names('قل هو الله').take(3), unorderedEquals(['قول', 'هُوَ', 'أله']));
    });

    test('every word of the short lists is there', () {
      for (final key in SearchRules.keysOfOtherStems) {
        expect(repo.lemmaByKey(key), isNotNull, reason: key);
      }
    });

    test('of several words spelled alike the likely one is the first', () {
      const expected = {
        'عَلَيْهِمْ': 'عَلَى|', 'عليهم': 'عَلَى|', 'مِن': 'مِن|', 'من': 'مِن|', 'مِّنْ': 'مِن|',
        'هُمْ': 'هُمْ|', 'هم': 'هُمْ|', 'كلا': 'كَلّا|', 'كَلَّا': 'كَلّا|', 'كلّا': 'كَلّا|', 'إن': 'إِنّ|',
        'إلا': 'إِلّا|', 'ألا': 'أَلا|', 'فيه': 'فِي|', 'له': 'ل|', 'قد': 'قَد|', 'لم': 'لَم|',
        'لما': 'لَمّا|', 'إني': 'إِنّ|', 'الى': 'إِلَى|', 'أما': 'أَمّا|', 'أو': 'أَو|', 'أم': 'أَم|',
        // Not the rare roots بسم, سنه and جزأ, which these are not spelled like.
        'بِسْمِ': 'اسْم|سمو', 'سنة': 'سَنَة|سنو', 'جزاء': 'جَزاء|جزي',
      };
      for (final MapEntry(key: query, value: key) in expected.entries) {
        expect(isOf(first(query), lemma(key)), isTrue, reason: query);
      }
    });

    test('vowel signs and the seat of a hamza count when they are typed', () {
      const expected = {
        'مَن': 'مَن|', 'وَمَن': 'مَن|', 'وَمِن': 'مِن|', 'مَنَّ': 'مَنَّ|منن', 'هَمَّ': 'هَمَّ|همم',
        'أَنَّ': 'أَنّ|', 'أَنْ': 'أَن|', 'أَن': 'أَن|', 'إِنَّ': 'إِنّ|', 'إِنْ': 'إِن|', 'وَإِن': 'إِن|',
        'لَمَّا': 'لَمّا|', 'أَمَّا': 'أَمّا|', 'قُلْ': 'قالَ|قول', 'قِيلَ': 'قالَ|قول', 'قَلَّ': 'قَلَّ|قلل',
      };
      for (final MapEntry(key: query, value: key) in expected.entries) {
        expect(isOf(first(query), lemma(key)), isTrue, reason: query);
      }
      expect(isOf(first('أن'), lemma('أَن|')), isTrue);
      // They also tell which word of the root it is.
      const words = {
        'مَلِك': 'مَلِك|ملك', 'مَلَك': 'مَلَك|ملك', 'مُلْك': 'مُلْك|ملك', 'جِنَّة': 'جِنَّة|جنن',
        'جَنَّة': 'جَنَّة|جنن', 'عِلْمٌ': 'عِلْم|علم', 'عَلَّمَ': 'عَلَّمَ|علم', 'ذِكْر': 'ذِكْر|ذكر',
        'كُتِبَ': 'كَتَبَ|كتب', 'كُتُبٌ': 'كِتاب|كتب',
      };
      for (final MapEntry(key: query, value: key) in words.entries) {
        expect(first(query).via, lemma(key), reason: query);
      }
      // Without them the letters are those of the root.
      expect(first('ملك').kind, RootMatchKind.root);
      expect(first('علم').kind, RootMatchKind.root);
      expect(first('أَمن').kind, RootMatchKind.root);
    });

    test('the root itself, then that very word, then beginnings', () {
      final matches = dictionary.search('ملك');
      expect(matches.first.kind, RootMatchKind.root);
      // كتم starts with it, كتب too; the more used first.
      final roots = dictionary.search('كت').takeWhile((m) => m.kind == RootMatchKind.root).toList();
      expect(roots.map(name), containsAllInOrder(['كتب', 'كتم']));
      // قَالَ before قَلَّ, which is rarer.
      expect(names('قل').take(2), ['قول', 'قلل']);
      // A hamza that was typed is meant.
      expect(names('ماء').first, 'موه');
      expect(names('ماء').last, 'ما');
      expect(names('أب').first, 'أبو');
      expect(names('اب').first, 'أبو');
      expect(names('ألا'), contains('أَلا'));
      expect(names('إلا').indexOf('إِلّا'), lessThan(names('إلا').indexOf('لا')));
    });

    test('words are found while they are typed', () {
      for (final start in ['المت', 'المتق', 'المتقي']) {
        expect(names(start), contains('وقي'), reason: start);
      }
      expect(names('يؤم'), contains('أمن'));
    });

    test('one or two letters do not match inside words', () {
      for (final q in ['ا', 'ي', 'من', 'في', 'ال', 'مؤ']) {
        final letters = foldForSearch(q);
        for (final m in dictionary.search(q)) {
          if (m.kind == RootMatchKind.root) {
            expect(foldForSearch(m.root!.letters), startsWith(letters), reason: q);
          } else {
            // The whole word, in one of its forms, or the start of a dictionary word.
            final whole = dictionary.search(foldForSearch(m.via!.text));
            expect(whole, isNotEmpty);
          }
        }
        expect(names(q).length, lessThan(80), reason: q);
      }
      expect(names('في'), hasLength(lessThan(6)));
      expect(names('امن'), isNot(contains('ثمن')));
    });

    test('a prefix the Quran does not have there, and several words', () {
      expect(first('بالمتقين').root!.letters, 'وقي');
      // After ل the article has lost its alif.
      expect(first('للقلم').root!.letters, 'قلم');
      expect(first('وللقلب').root!.letters, 'قلب');
      expect(first('للحمد').root!.letters, 'حمد');
      // A word that begins with ل is not cut.
      expect(SearchRules.withoutPrefixes('لليل'), ['ليل']);
      expect(names('لليل'), ['ليل']);
      expect(names('الصراط المستقيم'), ['صرط', 'قوم']);
      // Letters inside a word, only when nothing else fits.
      expect(names('تقون'), ['وقي']);
      expect(dictionary.search('زءزء'), isEmpty);
    });
  });

  group('English', () {
    test('any inflection, with or without its pronoun', () {
      const expected = {
        'said': 'قول',
        'say': 'قول',
        'to say': 'قول',
        'to believe': 'أمن',
        'he believed': 'أمن',
        'believ': 'أمن',
        'book': 'كتب',
        'The Book': 'كتب',
        'heaven': 'سمو',
        'grass': 'أبب',
        'good deeds': 'صلح',
      };
      for (final MapEntry(key: query, value: root) in expected.entries) {
        final match = first(query);
        expect(match.root?.letters, root, reason: query);
        expect(match.kind, RootMatchKind.meaning, reason: query);
        expect(match.via, isNotNull, reason: query);
        expect(match.english, isNotEmpty, reason: query);
      }
      expect(first('said').english, 'said');
      expect(first('believ').english, startsWith('believ'));
    });

    test('a word without a root', () {
      final hell = dictionary.search('hell');
      final jahannam = hell.singleWhere((m) => stripMarks(m.via!.text) == 'جهنم');
      expect(jahannam.root, isNull);
      expect(jahannam.english, 'Hell');
      expect(hell.indexOf(jahannam), lessThan(3));
      // "hellfire" only starts with it.
      expect(names('hell').indexOf('جحم'), greaterThan(hell.indexOf(jahannam)));
    });

    test('whole words first, short ones never as a beginning', () {
      final book = dictionary.search('book');
      final beginnings = book.indexWhere((m) => m.english != 'book');
      expect(book.skip(beginnings).every((m) => m.english.startsWith('book') && m.english != 'book'), isTrue);
      for (final q in ['a', 'in', 'he', 'i']) {
        for (final m in dictionary.search(q)) {
          expect(m.english.toLowerCase(), q);
        }
        expect(names(q), hasLength(lessThan(30)), reason: q);
      }
      expect(names('in').first, 'فِي');
      expect(names('from').first, 'مِن');
      // The usual meaning of a word before one of its neighbours.
      final said = names('said');
      expect(said.first, 'قول');
    });

    test('a gloss counts only where it is a real share of the word', () async {
      // Not مُوسَى, 5 of 136 places, or أَهْل, 1 of 127.
      expect(names('said'), ['قول']);
      expect(names('book'), ['كتب', 'سفر', 'زبر']);
      expect(names('mercy'), ['رحم', 'روح']);
      expect(names('fear').take(3), ['وقي', 'خوف', 'خشي']);
      expect(names('fear').skip(3), unorderedEquals(['حذر', 'رهب', 'وجل', 'شفق', 'فزع']));
      expect(names('spent'), ['نفق']);
      // Nor مَوْلَى, 1 of 21.
      expect(names('lord'), ['ربب', 'خلف', 'أخذ', 'صفو']);
      expect(names('water').first, 'موه');
      // شِرْب among them: "a turn to drink, a share of water".
      expect(names('water'), unorderedEquals(['موه', 'سقي', 'حمم', 'عين', 'شرب', 'غسل', 'ورد']));
      expect(names('he'), isNot(contains('كون')));
      for (final q in ['know', 'give', 'he', 'believ']) {
        expect(names(q), isNot(contains('أله')), reason: q);
      }
    });

    test('a rare form of a usual meaning still counts', () async {
      // "knew" is 17 of 382 places, "known" 6: both are "know".
      expect(names('knew'), contains('علم'));
      expect((await repo.loadSearchIndex()).meanings[repo.lemmaByKey('عَلِمَ|علم')!.id],
          allOf(contains(' knew=17 '), contains(' known=6 ')));
    });

    test('a frequent word is found by an English word it has only now and then', () async {
      // "torment" is 4 of 322 places of عَذاب, and nobody has it more often.
      const expected = {
        'torment': 'عذب',
        'conscious': 'وقي',
        'god conscious': 'وقي',
        'God-conscious': 'وقي',
        'yourself': 'نفس',
        'self': 'نفس',
        'master': 'ربب',
        'day of judgment': 'يوم',
      };
      for (final MapEntry(key: query, value: root) in expected.entries) {
        expect(names(query), contains(root), reason: query);
      }
      expect(names('why'), containsAll(['لَوْلا', 'ما']));
      // Not by the words of its neighbours, however often it stands beside them.
      final allah = (await repo.loadSearchIndex()).meanings[repo.lemmaByKey('اللَّه|أله')!.id];
      expect(allah, ' allah=2692 allahs=7 ');
    });

    test('nothing a gloss says is out of reach', () async {
      final missing = <String>{};
      final words = <String>{};
      for (final meta in repo.surahs) {
        for (final ayah in (await repo.surah(meta.number)).ayahs) {
          for (final word in ayah.words) {
            if (word.hasLemma) words.addAll(englishWords(word.gloss.replaceAll(_brackets, '')));
          }
        }
      }
      final index = await repo.loadSearchIndex();
      final all = index.meanings.join().replaceAll(RegExp('=[0-9]+'), '');
      for (final word in words) {
        if (!index.functionWords.contains(word) && !all.contains(' $word ')) missing.add(word);
      }
      expect(words.length, greaterThan(4000));
      expect(missing, isEmpty);
      // And the gloss that is shown finds its word.
      final read = <String, TypedEnglish>{};
      for (final l in repo.lemmas) {
        for (final word in englishWords(l.gloss)) {
          if (index.functionWords.contains(word)) continue;
          final typed = read[word] ??= index.read(word);
          expect(index.meaningOf(l, typed, starts: false), isNotNull, reason: '${l.key}: $word');
        }
      }
    });

    test('people and books by their English names', () {
      const expected = {
        'Moses': 'مُوسَى', 'Abraham': 'إِبْراهِيم', 'Jesus': 'عِيسَى', 'Christ': 'مَسِيح',
        'Mary': 'مَرْيَم', 'Noah': 'نُوح', 'Lot': 'لُوط', 'Joseph': 'يُوسُف', 'Jacob': 'يَعْقُوب',
        'Isaac': 'إِسْحاق', 'Ishaq': 'إِسْحاق', 'Ishmael': 'إِسْماعِيل', 'Ismail': 'إِسْماعِيل',
        'David': 'داوُد', 'Solomon': 'سُلَيْمان', 'Aaron': 'هارُون', 'Zechariah': 'زَكَرِيّا',
        'Zachariah': 'زَكَرِيّا', 'John': 'يَحْيَى', 'Job': 'أَيُّوب', 'Jonah': 'يُونُس',
        'Elijah': 'إِلْياس', 'Ilyas': 'إِلْياس', 'Elisha': 'الْيَسَع', 'Ezra': 'عُزَيْر',
        'Saul': 'طالُوت', 'Goliath': 'جالُوت', 'Pharaoh': 'فِرْعَوْن', 'Korah': 'قارُون',
        'Gabriel': 'جِبْرِيل', 'Michael': 'مِيكال', 'Satan': 'شَيْطان', 'Torah': 'تَوْراة',
        'Gospel': 'إِنجِيل', 'Psalms': 'زَبُور', 'Koran': 'قُرْءان', 'Midian': 'مَدْيَن',
        'Sheba': 'سَبَإ', 'Gog': 'يَأْجُوج', 'Magog': 'مَأْجُوج', 'Byzantines': 'رُوم',
        'Quraysh': 'قُرَيْش', 'Medina': 'يَثْرِب', 'Kaaba': 'كَعْبَة', 'Ramadan': 'رَمَضان',
      };
      for (final MapEntry(key: query, value: word) in expected.entries) {
        final match = first(query);
        expect(foldArabic(match.via!.text), foldArabic(word), reason: query);
        expect(match.english, query);
      }
      expect(dictionary.search('Mecca').map((m) => stripMarks(m.via!.text)), ['بكة', 'مكة']);
    });

    test('words that the glosses put in other words', () {
      const expected = {
        'mosque': 'مَسْجِد|سجد', 'mosques': 'مَسْجِد|سجد', 'qibla': 'قِبْلَة|قبل',
        'qiblah': 'قِبْلَة|قبل', 'zakat': 'زَكاة|زكو', 'alms': 'زَكاة|زكو', 'salah': 'صَلاة|صلو',
        'clothes': 'لِباس|لبس', 'village': 'قَرْيَة|قري', 'villages': 'قَرْيَة|قري',
        'boat': 'فُلْك|فلك', 'savior': 'عاصِم|عصم', 'saviour': 'عاصِم|عصم', 'whale': 'حُوت|حوت',
        'begin': 'بَدَأَ|بدأ', 'begins': 'بَدَأَ|بدأ', 'beginning': 'بَدَأَ|بدأ',
        'started': 'بَدَأَ|بدأ', 'taqwa': 'تَقْوَى|وقي', 'iman': 'إِيمان|أمن', 'sabr': 'صَبْر|صبر',
        'kufr': 'كُفْر|كفر', 'shirk': 'شِرْك|شرك', 'riba': 'رِبا|ربو', 'woman': 'امْرَأَت|مرأ',
        'go': 'ذَهَبَ|ذهب', 'jahannam': 'جَهَنَّم|',
      };
      for (final MapEntry(key: query, value: key) in expected.entries) {
        expect(isOf(first(query), lemma(key)), isTrue, reason: query);
      }
      // It is said why: "a town, also “village”".
      expect(first('village').english, 'village');
      expect(first('mosq').english, 'mosque');
    });

    test('every pair of the table leads to its word', () async {
      final index = await repo.loadSearchIndex();
      for (final MapEntry(key: typed, value: targets) in searchTable.entries) {
        final matches = dictionary.search(typed);
        expect(matches, isNotEmpty, reason: typed);
        final keys = [for (final t in targets) if (t.contains('|')) lemma(t)];
        // Its words come first, and nothing else before the last of them.
        final roots = {for (final l in keys) l.hasRoot ? l.rootId : -1 - l.id};
        for (final l in keys) {
          expect(matches.take(roots.length + 1).any((m) => isOf(m, l)), isTrue,
              reason: '$typed: ${l.text}');
        }
        if (keys.isNotEmpty) {
          expect(keys.any((l) => isOf(matches.first, l)), isTrue, reason: typed);
        }
        for (final target in targets.where((t) => !t.contains('|'))) {
          expect(index.meanings.any((m) => m.contains(' $target')), isTrue,
              reason: '$typed: $target');
          expect(matches.map((m) => englishStem(m.english)), contains(englishStem(target)),
              reason: typed);
        }
      }
    });

    test('British spellings', () {
      const same = {
        'favour': 'favor', 'favours': 'favors', 'honour': 'honor', 'honoured': 'honored',
        'neighbour': 'neighbor', 'neighbouring': 'neighboring', 'colour': 'color',
        'labour': 'labor', 'behaviour': 'behavior', 'recognised': 'recognized',
        'travelling': 'traveling',
      };
      for (final MapEntry(key: british, value: american) in same.entries) {
        expect(names(british), isNotEmpty, reason: british);
        expect(names(british), names(american), reason: british);
      }
      expect(names('judgement').first, 'حكم');
      expect(names('judgement').toSet(), {...names('judgment'), 'رشد'});
      for (final word in ['four', 'hour', 'your', 'pour', 'devour', 'journey', 'source', 'rise']) {
        final spelled = SearchRules.americanSpelling(word);
        expect(spelled == word || names(spelled).isEmpty, isTrue, reason: word);
      }
    });

    test('another form of a word that no gloss has', () {
      const expected = {'dogs': 'كلب', 'bees': 'نحل', 'teeth': 'سنن', 'gentleness': 'يسر'};
      for (final MapEntry(key: query, value: root) in expected.entries) {
        expect(names(query), contains(root), reason: query);
      }
      expect(names('bees'), ['نحل']); // not "been"
      // Not for a word they have.
      expect(names('spent'), ['نفق']);
      expect(names('drink'), isNot(contains('سكر')));
      expect(englishStem('news'), 'news');
    });

    test('a word that means just this before those that also have it', () {
      expect(names('open').first, 'فتح');
      const firsts = {
        'hell': 'جَهَنَّم', 'wall': 'جدر', 'cloud': 'سحب', 'body': 'جسد', 'consult': 'شور',
'repentance': 'توب', 'heal': 'شفي', 'books': 'كتب',
      };
      for (final MapEntry(key: query, value: name) in firsts.entries) {
        expect(stripMarks(names(query).first), stripMarks(name), reason: query);
      }
      expect(first('repentance').via, lemma('تَوْبَة|توب'));
      expect(names('new').first, 'جدد'); // not "news"
    });

    test('the table brings nothing into the searches that were right', () async {
      final index = await repo.loadSearchIndex();
      const queries = {
        'said': 'قول', 'book': 'كتب', 'mercy': 'رحم', 'fear': 'وقي', 'spend': 'نفق', 'spent': 'نفق',
        'lord': 'ربب', 'give': 'أتي', 'know': 'علم', 'he': 'هُوَ', 'water': 'موه', 'torment': 'رجز',
        'conscious': 'وعي', 'god conscious': 'وقي', 'yourself': 'لدن', 'self': 'غني',
        'master': 'ملك', 'why': 'لَوْلا', 'day of judgment': 'فصل', 'rope': 'حبل', 'husband': 'بعل',
        'foot': 'رجل', 'open': 'فتح',
      };
      for (final MapEntry(key: query, value: name) in queries.entries) {
        final matches = dictionary.search(query);
        expect(stripMarks(names(query).first), stripMarks(name), reason: query);
        final typed = SearchRules.tellingWords(englishWords(query), index);
        for (final m in matches) {
          final said = '${index.meanings[m.via!.id]} ${englishWords(m.via!.gloss).join(' ')}';
          expect(typed.every((w) => said.contains(' $w')), isTrue,
              reason: '$query: ${m.via!.text}');
        }
      }
    });

    test('the Library finds collected words by the same rules, and no others', () async {
      final index = await repo.loadSearchIndex();
      List<Lemma> found(List<String> collected, String search) => [
            for (final e in filterWords(
              repo,
              [
                for (final key in collected)
                  WordEntry(
                    lemma: lemma(key),
                    status: WordStatus.learning,
                    root: false,
                    family: false,
                    meaning: false,
                    note: '',
                    sources: const [],
                    addedAt: 0,
                    updatedAt: 0,
                    sched: newSched(0),
                  ),
              ],
              LibraryFilter(search: search),
              index: index,
            ))
              e.lemma,
          ];
      const collected = ['مَسْجِد|سجد', 'لَوْن|لون', 'بَدَأَ|بدأ', 'كَلْب|كلب', 'تَقْوَى|وقي', 'كِتاب|كتب'];
      const expected = {
        'mosque': 'مَسْجِد|سجد', 'colour': 'لَوْن|لون', 'beginning': 'بَدَأَ|بدأ', 'dogs': 'كَلْب|كلب',
        'taqwa': 'تَقْوَى|وقي', 'taqw': 'تَقْوَى|وقي', 'the book': 'كِتاب|كتب',
      };
      for (final MapEntry(key: search, value: key) in expected.entries) {
        expect(found(collected, search), [lemma(key)], reason: search);
      }
      expect(found(['كِتاب|كتب'], 'mosque'), isEmpty);
    });

    test('several words that no word means together are looked for one by one', () {
      final roots = names('mercy of the lord');
      expect(roots.take(2), unorderedEquals(['رحم', 'ربب']));
      // A phrase that a word has stays a phrase.
      expect(names('day of judgment'), allOf(contains('يوم'), isNot(contains('قضي'))));
      expect(dictionary.search('zzzz xyzz'), isEmpty);
    });

    test('meanings the glosses leave out', () {
      const expected = {
        'lead': 'هدي', 'turn': 'ولي', 'good': 'خير', 'butterfly': 'فرش', 'elder': 'شيخ',
      };
      for (final MapEntry(key: query, value: root) in expected.entries) {
        expect(names(query), contains(root), reason: query);
      }
      expect(names('lead').first, 'هدي');
      // And the table brings nothing beside them: "should" is not "shoulder".
      expect(names('should'), isNot(contains('نكب')));
    });

    test('no two rows of the Library look alike', () {
      WordEntry entry(Lemma lemma, [WordStatus status = WordStatus.learning]) => WordEntry(
            lemma: lemma,
            status: status,
            root: false,
            family: false,
            meaning: false,
            note: '',
            sources: const [],
            addedAt: 0,
            updatedAt: 0,
            sched: newSched(0),
          );
      String line(Lemma lemma) => describeEntry(entry(lemma), repo: repo);
      expect(line(lemma('كِتاب|كتب')), 'noun');
      expect(line(lemma('رَبّ|ربب')), 'noun');
      // Its places of another family are no matter here.
      expect(line(lemma('أَغْنَتْ|غني')), 'Family IV · verb');
      expect(line(lemma('جاءَ|جيأ')), 'Family I · verb');
      final book = lemma('كِتاب|كتب');
      expect(describeEntry(entry(book, WordStatus.remembered), repo: repo), 'noun · remembered');
      for (final root in repo.roots) {
        final words = repo.lemmasOfRoot(root);
        expect({for (final l in words) '${l.text} ${line(l)}'}, hasLength(words.length),
            reason: root.letters);
      }
      final results = dictionary.search('كتاب');
      expect(results.where((m) => m.root?.letters == 'كتب'), hasLength(1));
    });

    test('nothing to look for', () {
      for (final q in ['', '  ', '?', 'zzzz', 'َ']) {
        expect(dictionary.search(q), isEmpty, reason: '"$q"');
      }
    });
  });

  test('the notes of the user come after an exact root and before the rest', () {
    final nfq = repo.rootByLetters('نفق')!;
    String note(RootInfo r) => r == nfq ? 'a tunnel; see أمن, to believe' : '';
    expect(dictionary.search('believe', noteOf: note).first.kind, RootMatchKind.note);
    final byRoot = dictionary.search('أمن', noteOf: note);
    expect(byRoot.take(2).map((m) => m.root!.letters), ['أمن', 'نفق']);
    // One letter only where a word of the note starts.
    expect(dictionary.search('u', noteOf: note).where((m) => m.root == nfq), isEmpty);
    expect(dictionary.search('t', noteOf: note).first.root, nfq);
  });

  test('before the index is there, dictionary words are found', () async {
    final early = RootDictionary.of(await QuranRepo.load());
    expect(early.searchReady.value, isFalse);
    expect(early.search('مؤمن').first.root!.letters, 'أمن');
    expect(early.search('to believe').map((m) => m.root?.letters), contains('أمن'));
    expect(early.search('المتقين').where((m) => m.kind == RootMatchKind.root), isEmpty);
    var ready = 0;
    early.searchReady.addListener(() => ready++);
    await Future.wait([early.loadSearch(), early.loadSearch()]);
    await early.loadSearch();
    expect(ready, 1);
    expect(early.search('المتقين').first.root!.letters, 'وقي');
  });

  group('spellings that could be more than one word', () {
    /// Every spelling of the mushaf without its signs, with the dictionary words
    /// written so and the number of their places. Counts taken on the data.
    late final Map<String, Map<Lemma, int>> placesWrittenSo;
    setUpAll(() async {
      final out = <String, Map<Lemma, int>>{};
      for (final meta in repo.surahs) {
        for (final ayah in (await repo.surah(meta.number)).ayahs) {
          for (final word in ayah.words) {
            final l = repo.lemmaOf(word);
            if (l == null) continue;
            final bare = stripMarks(word.text).replaceAll('ٱ', 'ا').replaceAll(' ', '');
            final own = out.putIfAbsent(bare, () => {});
            own[l] = (own[l] ?? 0) + 1;
          }
        }
      }
      placesWrittenSo = out;
    });

    void expectTheMostWrittenFirst(String query) {
      final own = placesWrittenSo[query]!;
      final most = own.keys.reduce((a, b) => own[b]! > own[a]! ? b : a);
      expect(isOf(first(query), most), isTrue, reason: '$query is ${most.key}');
    }

    test('without signs the word with the most places written so is first', () {
      // أولى "those of", not أَوَّل or أَوْلَى; عم "about what", not "uncle";
      // صفا "in rows", not the hill; غلا "rancour", not a verb.
      for (final query in ['أولى', 'جزؤا', 'عم', 'صفا', 'غلا']) {
        expectTheMostWrittenFirst(query);
      }
      expect(first('أولى').via, lemma('ذُو|'));
    });

    test('as the letters stand before as they are with a hamza', () {
      // انا is أَنَّا, بدعا is بِدْعًا, فان is فَانٍ, وانه is وَٱنْهَ.
      for (final query in ['انا', 'بدعا', 'فان', 'وانه']) {
        expectTheMostWrittenFirst(query);
      }
      // A hamza left out still finds the word, where the letters are no other.
      expect(first('الي').via, lemma('إِلَى|'));
      expect(first('اني').root, isNot(repo.rootByLetters('فني')));
      // And a far more frequent word stays first.
      expect(first('ان').via, lemma('إِنّ|'));
      expect(first('ام').via, lemma('أَم|'));
    });

    test('the written spellings of the table are as the data has them', () {
      // Take these again if dictionary words are merged.
      for (final MapEntry(key: spelling, value: key) in SearchRules.spellingsWrittenSo.entries) {
        if (placesWrittenSo.containsKey(spelling)) {
          expectTheMostWrittenFirst(spelling);
          final own = placesWrittenSo[spelling]!;
          final most = own.keys.reduce((a, b) => own[b]! > own[a]! ? b : a);
          expect(lemma(key), most, reason: spelling);
        }
      }
    });

    test('أَمْرِى and أُمِرُوٓا۟ typed without the hamza are of أمر, not "a man"', () {
      // ٱمْرِئٍ has 5 places and its seat; the entry it is in has more, with its
      // other cases, which must not outweigh "my affair" (8) for these letters.
      expect(first('امري').via, lemma('أَمْر|أمر'));
      expect(first('امرى').via, lemma('أَمْر|أمر'));
      expect(first('امروا').via, lemma('أَمَرَ|أمر'));
      expect(names('امري').take(2), ['أمر', 'مرأ']);
      // With its seat, and with its signs, it is the man.
      expect(first('امرئ').via, lemma('امْرِئ|مرأ'));
      expect(first('ٱمْرِئٍ').via, lemma('امْرِئ|مرأ'));
      expect(first('ٱمْرُؤٌا۟').via, lemma('امْرِئ|مرأ'));
    });

    Future<Word> wordAt(String place) {
      final [surah, ayah, word] = place.split(':').map(int.parse).toList();
      return repo.wordAt(WordLoc(surah, ayah, word));
    }

    Future<void> expectNamedAt(List<String> places) async {
      for (final place in places) {
        final word = await wordAt(place);
        expect(first(word.text).via, repo.lemmaOf(word), reason: '$place ${word.text}');
      }
    }

    test('مَالِ with its signs is ما, written as one with the word after it', () async {
      expect((await wordAt('18:49:10')).text, 'مَالِ');
      await expectNamedAt(['18:49:10', '25:7:2']);
      // Without the signs it is wealth, as before.
      expect(first('مال').root, repo.rootByLetters('مول'));
    });

    test('a row names the word that was typed: the first place of one', () async {
      await expectNamedAt([
        '4:65:8', '4:94:19', '7:123:7', '9:114:8', '20:81:17', '37:152:1', '75:11:3', //
      ]);
    });

    test('a row names the word that was typed: by the table', () async {
      const places = [
        '4:12:53', '7:17:2', '7:196:2', '9:62:9', '10:53:2', '11:13:7', '11:76:11', //
        '18:110:22', '19:93:8', '19:95:2', '20:10:11', '27:39:6', '28:82:3', '36:56:4',
        '46:20:2', '53:24:4', '68:49:3', '70:38:6', '77:41:4',
      ];
      await expectNamedAt(places);
      // The table has these and no others, each with the word of its place.
      final pause = RegExp('[\\s\u06D6-\u06DC]');
      expect({
        for (final place in places)
          (await wordAt(place)).text.replaceAll(pause, ''): repo.lemmaOf(await wordAt(place))!.key,
      }, SearchRules.spellingsNamedSo);
    });
  });

  group('folding', () {
    test('hamza', () {
      for (final h in ['أ', 'إ', 'ؤ', 'ئ', 'ء', 'ـٔ']) {
        expect(foldArabic(h), 'ء', reason: h);
        expect(foldForSearch('س$h'), 'سا', reason: h);
      }
      expect(foldArabic('آمَنَ'), foldArabic('ءَامَنَ'));
      expect(foldForSearch('آمَنَ'), 'امن');
      // The wave over a long alif is not a hamza.
      expect(foldArabic('جَا\u0653ءَ'), 'جاء');
      expect(foldArabic('ٱلَّذِىٓ'), 'الذي');
    });

    test('Latin', () {
      expect(foldForSearch("  Yu'minūna  Al-Ḥajj "), 'yuminuna al hajj');
      expect(englishWords("Allah's mercy, (and) more"), ['allahs', 'mercy', 'and', 'more']);
    });
  });
}
