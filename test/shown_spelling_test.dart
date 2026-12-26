import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/features/library/library_filter.dart';
import 'package:mufradat/features/revise/card_place.dart';

/// Nouns and particles are shown as the word stands alone, by the tables of
/// tool/spelling.py, and are still saved under what the corpus has.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late QuranRepo repo;
  setUpAll(() async => repo = await QuranRepo.load());

  /// The keys of builds 1.0.0+2 and 1.0.0+3.
  List<String> oldKeys() =>
      File('test/support/lemma_keys.txt').readAsLinesSync().take(4786).toList();

  /// [typed] with the marks in the order of the data: a shadda before its vowel.
  /// An editor may keep them the other way round.
  String asStored(String typed) =>
      typed.replaceAllMapped(RegExp('([\u064B-\u0650])\u0651'), (m) => '\u0651${m[1]}');

  Lemma byKey(String key) {
    final lemma = repo.lemmaByKey(asStored(key));
    expect(lemma, isNotNull, reason: key);
    return lemma!;
  }

  String wordOf(String key) => key.substring(0, key.indexOf('|'));
  Iterable<Lemma> others() => repo.lemmas.where((l) => !l.isVerb);

  group('the key', () {
    test('of every word of the earlier builds is what it was, in the same order', () {
      final keys = oldKeys();
      expect(keys.last, asStored('دَلَّى|دلو'));
      expect(repo.lemmas.take(keys.length).map((l) => l.key), keys);
    });

    test('is apart from the spelling and the root that are shown', () {
      final changed = others().where((l) => l.text != wordOf(l.key));
      expect(changed.length, 127);
      expect(byKey('عِبادَت|عبد').text, 'عِبادَة');
      expect(byKey('مُغِيرَة|غير').text, 'مُغِيرَة');
      // All other words are shown as the corpus has them.
      expect(byKey('كِتاب|كتب').text, 'كِتاب');
      expect(byKey('مِن|').text, 'مِن');
    });

    test('of an old save opens every word, and is written again', () async {
      final keys = oldKeys();
      const record = {
        's': 'l', 'r': 1, 'f': 0, 'm': 1, 'n': 'mine', 'src': [2003002], 'a': 5, 'u': 6,
        'b': 2, 'd': 7, 'rv': 3, 'lp': 1, 'lr': 6,
      };
      Future<UserStore> open([String? document]) => UserStore.open(
            repo: repo,
            storage: MemoryStorage(document),
            autosave: false,
          );
      final template = await open();
      template.collect(repo.lemmas.first);
      final document = jsonDecode(template.exportJson()) as Map<String, dynamic>;
      document['words'] = {for (final key in keys) key: record};

      final store = await open(jsonEncode(document));
      expect(store.notice.value, isNull);
      expect(store.entries.map((e) => e.lemma.key).toSet(), keys.toSet());
      expect(store.entries.every((e) => e.note == 'mine'), isTrue);
      expect((jsonDecode(store.exportJson())['words'] as Map).keys.toSet(), keys.toSet());
    });
  });

  group('the word shown', () {
    void check(Map<String, String> expected) {
      for (final MapEntry(:key, :value) in expected.entries) {
        expect(byKey(key).text, asStored(value), reason: key);
        expect(lemmaTextLabel(byKey(key)), 'Dictionary word');
      }
    }

    test('is the ordinary singular, not one made from the plural', () {
      check(const {
        'ظُلُمَة|ظلم': 'ظُلْمَة',
        'خُطُوَة|خطو': 'خُطْوَة',
        'حُرُمَة|حرم': 'حُرْمَة',
        'شَهَوَة|شهو': 'شَهْوَة',
        'غَمَرَة|غمر': 'غَمْرَة',
        'هَمَزَة|همز': 'هَمْزَة',
        'حُجُرَة|حجر': 'حُجْرَة',
        'غُرُفَة|غرف': 'غُرْفَة',
        // Right as they are.
        'صَدُقَة|صدق': 'صَدُقَة',
        'بَرَكَة|برك': 'بَرَكَة',
        'قُرُبَة|قرب': 'قُرُبَة', // a reading of 9:99
      });
    });

    test('ends in an open ta only where that is a letter of the word', () {
      expect({for (final l in others()) if (l.text.endsWith('ت')) l.text}, {
        'مَوْت', 'تَحْت', 'مَيِّت', 'سَبْت', 'هارُوت', 'مارُوت', 'قانِت', 'بَيْت', 'مِيقات',
        'عَرَفات', 'مَرْضات', 'طالُوت', 'تابُوت', 'جالُوت', 'طاغُوت', 'تَثْبِيت', 'نَبات', 'أُخْت',
        'مَقْت', 'بِنْت', 'عَنَت', 'جِبْت', 'لَيْت', 'مُقِيت', 'مَوْقُوت', 'سُحْت', 'مَلَكُوت', 'مَيْت', 'مَمات',
        'بَيات', 'حُوت', 'وَقْت', 'صامِت', 'ثابِت', 'ثُبُوت', 'رُفات', 'صَوْت', 'أَمْت', 'مُخْبِت',
        'هَيْهات', 'زَيْت', 'أَشْتات', 'سُبات', 'فُرات', 'عِفْرِيت', 'عَنكَبُوت', 'فَوْت', 'أَقْوات',
        'اللّات', 'مُنشَآت', 'ياقُوت', 'تَفاوُت', 'كِفات',
      }.map(asStored).toSet());
      check(const {
        'أُمْنِيَّت|مني': 'أُمْنِيَّة',
        'امْرَأَت|مرأ': 'امْرَأَة',
        'مِنسَأَت|نسأ': 'مِنسَأَة',
        'مَوْتَت|موت': 'مَوْتَة',
        'جِمالَت|جمل': 'جِمالَة',
      });
    });

    test('is no stump and has no silent letter', () {
      check(const {
        'رِب|ربو': 'رِبا',
        'أَيْيد|أيد': 'أَيْد',
        'إِلاف|ألف': 'إِيلاف',
        'رَبّانِيِّن|ربب': 'رَبّانِيّ',
        'امْرُؤٌا|مرأ': 'امْرُؤ',
        'قَوارِيرا|قرر': 'قَوارِير',
        'مُحْى|حيي': 'مُحْيِي',
        'مَجْرى|جري': 'مَجْرَى',
        'مَوْءُدَة|وأد': 'مَوْءُودَة',
        'بَصطَة|بسط': 'بَسْطَة',
        'ه|': 'ها',
      });
    });

    test('is a singular, not a plural or a dual cut before a pronoun', () {
      check(const {
        'مُلاقُوا|لقي': 'مُلاقٍ',
        'مُوَفُّو|وفي': 'مُوَفٍّ',
        'مُنَجُّو|نجو': 'مُنَجٍّ',
        'مُواقِعُو|وقع': 'مُواقِع',
        'ناسِكُو|نسك': 'ناسِك',
        'ناكِسُوا|نكس': 'ناكِس',
        'ذائِقُوا|ذوق': 'ذائِق',
        'صالُوا|صلي': 'صالٍ',
        'ظالِمِي|ظلم': 'ظالِم',
        'حاضِرِي|حضر': 'حاضِر',
        'رادِّي|ردد': 'رادّ',
        'مُهْلِكِي|هلك': 'مُهْلِك',
        'عابِرِي|عبر': 'عابِر',
        'مُحِلِّي|حلل': 'مُحِلّ',
        'مُقْنِعِي|قنع': 'مُقْنِع',
        'كِتابِي|كتب': 'كِتاب', // with "my"
        'حَسْرَتَى|حسر': 'حَسْرَة',
        'نَعْلَي|نعل': 'نَعْل',
        'كَفَّي|كفف': 'كَفّ',
        'والِدَي|ولد': 'والِد',
        // Whole duals.
        'أَبَوان|أبو': 'أَبَوان',
        'أُنثَيَيْن|أنث': 'أُنثَيَيْن',
      });
      // The waw of these two is a letter of the word: هُزُوًا, كُفُوًا.
      final cut = RegExp('\u064Fو(ا)?\$');
      expect({for (final l in others()) if (cut.hasMatch(l.text) && l.hasRoot) l.text},
          {'هُزُو', 'كُفُو'});
    });

    test('has its hamza on the seat of the bare word', () {
      check(const {
        'مُسْتَهْزِء|هزأ': 'مُسْتَهْزِئ',
        'قِثّائ|قثأ': 'قِثّاء',
        'هَنِيئ|هنأ': 'هَنِيء',
        'مَرِيئ|مرأ': 'مَرِيء',
        'أَحِبّاؤ|حبب': 'أَحِبّاء',
        'مَلْجَإ|لجأ': 'مَلْجَأ',
        'حَمَإ|حمأ': 'حَمَأ',
        'مُبَرَّء|برأ': 'مُبَرَّأ',
        'سَبَإ|سبأ': 'سَبَأ',
        'أَرْجائ|رجو': 'أَرْجاء',
        'رَءُوف|رأف': 'رَءُوف',
      });
      // After a long a or i a hamza at the end stands on the line, after a short
      // vowel on the letter of that vowel.
      final wrong = RegExp('[اي][أإؤئ]\$|\u064E[إؤئء]\$|\u0650[أإؤء]\$');
      expect({for (final l in others()) if (wrong.hasMatch(l.text)) l.text}, isEmpty);
    });

    test('has the tanween of a word on a weak letter that is written without it', () {
      final tanween = {for (final l in others()) if (l.text.contains('\u064D')) l.text};
      expect(tanween, {
        'باغٍ', 'عادٍ', 'مُوصٍ', 'داعٍ', 'تَراضٍ', 'حامٍ', 'عالٍ', 'ناجٍ', 'هادٍ', 'مُتَعالٍ', 'مُسْتَخْفٍ',
        'والٍ', 'واقٍ', 'وادٍ', 'باقٍ', 'مُفْتَرٍ', 'مُهْتَدٍ', 'قاضٍ', 'بادٍ', 'زانٍ', 'جازٍ', 'جَوابٍ',
        'صالٍ', 'كافٍ', 'تَلاقٍ', 'تَنادٍ', 'جَوارٍ', 'مُعْتَدٍ', 'مُنادٍ', 'فانٍ', 'آنٍ', 'دانٍ', 'مُلاقٍ',
        'راقٍ', 'مُوَفٍّ', 'مُنَجٍّ',
      }.map(asStored).toSet());
      // "Transgressor" is not the people of Hud, and هادٍ not the entry هادِي.
      expect(byKey('عاد|عدو').text, 'عادٍ');
      expect(repo.lemmas.where((l) => l.text == 'عاد').single.kind, 'PN');
      expect(byKey('هادِي|هدي').text, 'هادِي');
    });

    test('has a ya with its dots where it is a ya', () {
      final asLongA = RegExp('[\u0650\u0652]ى|[^\u064B\u064E]ى\$|ى\u0651');
      expect({for (final l in others()) if (asLongA.hasMatch(l.text)) l.text}, isEmpty);
      check(const {
        'شَىْء|شيأ': 'شَيْء',
        'خِزْى|خزي': 'خِزْي',
        'وَحْى|وحي': 'وَحْي',
        'رَأْى|رأي': 'رَأْي',
        'غَلْى|غلي': 'غَلْي',
        'طَىّ|طوي': 'طَيّ',
        'هُدًى|هدي': 'هُدًى',
      });
    });

    test('has a shadda before its vowel, like every other word', () {
      final wrong = RegExp('[\u064B-\u0650]\u0651');
      expect({for (final l in repo.lemmas) if (wrong.hasMatch(l.text)) l.key}, {'هُنَّ|'});
    });

    test('stands in the conjugation row of its family', () {
      String? cell(String key, String label) =>
          sarfOf(repo, byKey(key)).singleWhere((c) => c.label == label).text;
      expect(cell('هاد|هدي', 'Active participle'), 'هادٍ');
      expect(cell('تَلاق|لقي', 'Verbal noun'), 'تَلاقٍ');
      expect(cell('مَوْءُدَة|وأد', 'Passive participle'), 'مَوْءُودَة');
    });
  });

  group('هَوًى, "desire", and هَواء, "empty"', () {
    late Lemma desire, empty;
    setUp(() {
      desire = byKey('هَواء|هوي');
      empty = byKey('هَوَآء|هوي');
    });

    test('are two words', () async {
      expect((desire.text, desire.count, empty.text, empty.count), ('هَوًى', 10, 'هَواء', 1));
      expect(empty.gloss, 'empty');
      expect(desire.gloss, contains('desire'));
      expect(oldKeys(), isNot(contains(empty.key)));
      expect(empty.id, greaterThanOrEqualTo(4786), reason: 'the others keep their numbers');

      const at = WordLoc(14, 43, 9);
      expect(await repo.occurrences(empty), [at]);
      expect((await repo.wordAt(at)).lemmaId, empty.id);
      final places = await repo.occurrences(desire);
      expect(places, hasLength(10));
      for (final loc in places) {
        expect(foldArabic((await repo.wordAt(loc)).main.form), startsWith('هوي'));
      }
      expect(repo.rootByLetters('هوي')!.lemmaIds, containsAll([desire.id, empty.id]));
    });

    test('a card collected at 14:43 before they were parted still opens', () async {
      final store = await UserStore.open(repo: repo, storage: MemoryStorage(), autosave: false);
      store
        ..collect(desire, at: const WordLoc(14, 43, 9))
        ..setNote(desire, 'mine');
      final again = await UserStore.open(
          repo: repo, storage: MemoryStorage(store.exportJson()), autosave: false);
      final entry = again.entryOf(desire)!;
      expect(entry.note, 'mine');
      expect(await again.cardLocation(entry), const WordLoc(4, 135, 25));
      expect((await loadCardPlace(repo, again, desire)).word.lemmaId, desire.id);
      expect(again.entryOf(empty), isNull);
    });
  });

  test('بَنُون, "sons, children", and بُنَيّ, "a little son", are two words', () async {
    final sons = byKey('بُنَىّ|بني'), son = byKey('بُنَيّ|بني');
    expect((sons.text, sons.count, sons.gloss), ('بَنُون', 74, 'sons, children'));
    expect((son.text, son.count, son.gloss), (asStored('بُنَيّ'), 6, 'a little son'));
    expect(oldKeys(), isNot(contains(son.key)));
    expect([for (final loc in await repo.occurrences(son)) loc.label],
        ['11:42:13', '12:5:2', '31:13:7', '31:16:1', '31:17:1', '37:102:6']);
    for (final lemma in [sons, son]) {
      for (final loc in await repo.occurrences(lemma)) {
        final vowel = (await repo.wordAt(loc)).main.form[1];
        expect(vowel, lemma == son ? '\u064F' : '\u064E', reason: loc.label);
      }
    }
  });

  test('two words of a root that look the same say so', () {
    final twins = {
      for (final l in others())
        if (l.hasRoot && lemmaTwinNote(repo, l).isNotEmpty) l.key,
    };
    expect(twins, {
      'مُلاقُوا|لقي', 'مُلاق|لقي', 'والِد|ولد', 'والِدَي|ولد', 'حَسْرَة|حسر', 'حَسْرَت|حسر',
      'حَسْرَتَى|حسر', 'فِئَة|فأي', 'فِئَت|فأي', 'رِبا|ربو', 'رِب|ربو', 'أَمانَت|أمن', 'أَمانَة|أمن',
      'شَهَوَة|شهو', 'شَهْوَة|شهو', 'غَمَرَة|غمر', 'غَمْرَة|غمر', 'صال|صلي', 'صالُوا|صلي', 'ظالِم|ظلم',
      'ظالِمِي|ظلم', 'حاضِر|حضر', 'حاضِرِي|حضر', 'رادّ|ردد', 'رادِّي|ردد', 'مُهْلِك|هلك', 'مُهْلِكِي|هلك',
      'كِتاب|كتب', 'كِتابِي|كتب', 'غُرْفَة|غرف', 'غُرُفَة|غرف',
      // Alike but for the kasra before the ي, which the Madinah font does not draw.
      'مُهْتَدي|هدي', 'مُهْتَدِي|هدي', 'عالي|علو', 'عالِي|علو', 'بادي|بدو', 'بادِي|بدو',
    }.map(asStored).toSet());
    expect(lemmaTwinNote(repo, byKey('والِدَي|ولد')), 'listed twice');
    expect(lemmaTwinNote(repo, byKey('مُهْتَد|هدي')), isEmpty);
    expect(lemmaTwinNote(repo, byKey('هاد|هدي')), isEmpty);
    // A noun and a verb of the same letters are two words.
    expect(lemmaTwinNote(repo, byKey('عِبادَت|عبد')), isEmpty);
  });

  test('مُغِيرَة, "raiding", is on the page of غور', () {
    final word = byKey('مُغِيرَة|غير');
    final ghawr = repo.rootByLetters('غور')!, ghayr = repo.rootByLetters('غير')!;
    expect(repo.rootOf(word), ghawr);
    expect(ghawr.lemmaIds, contains(word.id));
    expect(ghayr.lemmaIds, isNot(contains(word.id)));
    expect(lemmasByFamily(repo, ghawr).map((g) => g.form), [4, 0]);
    // The figure of a root is that of its words.
    for (final root in repo.roots) {
      expect(repo.lemmasOfRoot(root).fold(0, (n, l) => n + l.count), root.count,
          reason: root.letters);
    }
  });

  group('a search', () {
    late RootDictionary dictionary;
    late SearchIndex index;
    setUpAll(() async {
      dictionary = RootDictionary.of(repo);
      await dictionary.loadSearch();
      index = await repo.loadSearchIndex();
    });

    test('knows every word by the spelling shown and by the one before', () {
      for (final lemma in others()) {
        final forms = index.forms[lemma.id];
        expect(forms, startsWith(' ${foldArabic(lemma.text)} '), reason: lemma.key);
        // هَواء is now the name of another word of that root, which it finds.
        if (lemma.key == 'هَواء|هوي') continue;
        expect(forms, contains(' ${foldArabic(wordOf(lemma.key))} '), reason: lemma.key);
      }
    });

    test('knows every English word of the meaning shown', () {
      // Some meanings are worded by hand: "sin", where the places say "sins".
      for (final lemma in repo.lemmas) {
        for (final word in englishWords(lemma.gloss)) {
          if (index.functionWords.contains(word)) continue;
          expect(index.meanings[lemma.id], matches(RegExp(' $word[ =]')), reason: lemma.key);
        }
      }
    });

    test('finds them in the Dictionary', () {
      for (final (query, root) in const [
        ('عبادة', 'عبد'), ('عبادت', 'عبد'), ('ملاقوا', 'لقي'), ('مستهزئ', 'هزأ'), ('قاض', 'قضي'),
        // With the ya, as it is written after the article.
        ('قاضي', 'قضي'), ('ناجي', 'نجو'), ('والي', 'ولي'), ('مغيرة', 'غور'), ('هوى', 'هوي'),
      ]) {
        final found = [for (final m in dictionary.search(query)) m.root?.letters];
        expect(found, contains(root), reason: query);
      }
      expect(dictionary.search('هواء').first.via!.key, 'هَوَآء|هوي');
    });

    test('finds them in the Library', () async {
      final store = await UserStore.open(repo: repo, storage: MemoryStorage(), autosave: false);
      final keys = {'عِبادَت|عبد', 'قاض|قضي', 'أَيْيد|أيد', 'والِدَي|ولد'};
      keys.map(byKey).forEach(store.collect);
      for (final (query, key) in const [
        ('عِبادَة', 'عِبادَت|عبد'), ('عبادت', 'عِبادَت|عبد'), ('قاضي', 'قاض|قضي'), ('قاض', 'قاض|قضي'),
        ('أيد', 'أَيْيد|أيد'), ('أييد', 'أَيْيد|أيد'), ('والد', 'والِدَي|ولد'),
        ('والدي', 'والِدَي|ولد'),
      ]) {
        final found =
            filterWords(repo, store.entries, LibraryFilter(search: query), index: index);
        expect(found.map((e) => e.lemma.key), [key], reason: query);
      }
    });
  });

  test('a piece has the small ya of its word on the stroke the word has', () async {
    const onStroke = '\u0640\u06E7', loose = '\u06E6';
    var count = 0;
    for (final meta in repo.surahs) {
      for (final ayah in (await repo.surah(meta.number)).ayahs) {
        for (final word in ayah.words) {
          final pieces = word.segments.map((s) => s.form).join(' ');
          // There it ends the first piece, whose lam would look like a kaf.
          final has = word.text.contains(onStroke) && word.loc != const WordLoc(7, 196, 2);
          expect(pieces.contains(onStroke), has, reason: word.loc.label);
          if (!has) continue;
          count++;
          expect(pieces, isNot(contains(loose)), reason: word.loc.label);
        }
      }
    }
    expect(count, 37);
    // The mushaf has it loose here.
    final ilaf = await repo.wordAt(const WordLoc(106, 2, 1));
    expect(ilaf.segments.first.form, 'إِۦلَٰفِ');
    expect((await repo.wordAt(const WordLoc(2, 61, 52))).main.form, asStored('نَّبِيِّـۧنَ'));
  });
}
