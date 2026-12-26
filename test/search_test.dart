import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';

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

  group('Arabic', () {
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
      var i = 0;
      typed.forEach((text, lemma) {
        if (i++ % 60 != 0) return;
        final matches = dictionary.search(text);
        final at = matches.indexWhere((m) =>
            lemma.hasRoot ? m.root?.id == lemma.rootId : m.root == null && m.via!.id == lemma.id);
        // كلا is كُلًّا, كُلَا and كِلَا too, all of them before كَلَّا.
        expect(at, inInclusiveRange(0, 5), reason: text);
      });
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
      expect(names('fear'), ['وقي', 'خوف', 'خشي', 'رهب', 'حذر', 'وجل', 'فزع', 'شفق']);
      expect(names('spent'), ['نفق']);
      expect(names('lord'), ['ربب', 'خلف', 'أخذ', 'صفو', 'ولي']);
      expect(names('water'), ['موه', 'حمم', 'سقي', 'عين', 'غسل', 'ورد']);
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
      for (final l in repo.lemmas) {
        for (final word in englishWords(l.gloss)) {
          if (index.functionWords.contains(word)) continue;
          expect(index.meanings[l.id], matches(RegExp(' $word[ =]')), reason: l.key);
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
        expect(stripMarks(match.via!.text), stripMarks(word), reason: query);
        expect(match.english, query);
      }
      expect(dictionary.search('Mecca').map((m) => stripMarks(m.via!.text)), ['بكة', 'مكة']);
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
