import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/features/revise/card_place.dart';
import 'package:mufradat/features/dictionary/occurrence_rows.dart';

/// The dictionary form of verbs, and the glosses, as built by
/// tool/build_assets.py and tool/verb_citation.py.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late QuranRepo repo;
  setUpAll(() async => repo = await QuranRepo.load());

  Lemma byKey(String key) {
    final lemma = repo.lemmaByKey(key);
    expect(lemma, isNotNull, reason: key);
    return lemma!;
  }

  SarfCell cell(Lemma lemma, String label) =>
      sarfOf(repo, lemma).singleWhere((c) => c.label == label);

  test('saved keys are those of the first release, in the same order', () {
    // Never regenerate this file: it is what users have saved. A new dictionary
    // word may only be added at its end. The words that the dictionary had twice
    // are gone from it (test/support/moved_keys.txt).
    final saved = File('test/support/lemma_keys.txt').readAsLinesSync();
    expect(saved.toSet(), hasLength(saved.length));
    final gone = {
      for (final line in File('test/support/moved_keys.txt').readAsLinesSync()) line.split('\t').first,
    };
    final keys = saved.where((k) => !gone.contains(k)).toList();
    expect(repo.lemmas.map((l) => l.key).toList(), keys);
    for (final l in repo.lemmas) {
      expect(repo.lemmaByKey(l.key), same(l));
    }
  });

  test('verbs show the perfect, 3rd person masculine singular', () {
    const expected = {
      'أَحْبَبْ|حبب': 'أَحَبَّ',
      'جَرَيْ|جري': 'جَرَى',
      'عَقَلُ|عقل': 'عَقَلَ',
      'مَلَكَتْ|ملك': 'مَلَكَ',
      'أَرَيْ|رأي': 'أَرَى',
      'تَوَكَّلْ|وكل': 'تَوَكَّلَ',
      'يَحْزُن|حزن': 'حَزِنَ',
      'ذاقُ|ذوق': 'ذاقَ',
      'أَغْنَتْ|غني': 'أَغْنَى',
      'يَشْعُرُ|شعر': 'شَعَرَ',
      'أُغْرِقُ|غرق': 'أَغْرَقَ',
      'بَلَوْ|بلو': 'بَلَا',
      // Restored, not only given a final fatha.
      'مَكَّ|مكن': 'مَكَّنَ',
      'عَنِ|عنت': 'عَنِتَ',
      'لُمْ|لوم': 'لامَ',
      // From root and family.
      'يُوقِنُ|يقن': 'أَيْقَنَ',
      'اسْتَعِينُ|عون': 'اسْتَعانَ',
      'تَدَّخِرُ|ذخر': 'ادَّخَرَ',
      'اؤْتُمِنَ|أمن': 'ائْتَمَنَ',
      'حادَّ|حدد': 'حادَّ',
      // The middle vowel from the dictionaries.
      'يَقْرَبُ|قرب': 'قَرِبَ',
      'يَهْبِطُ|هبط': 'هَبَطَ',
      'يَطَأُ|وطأ': 'وَطِئَ',
      // Already right.
      'آمَنَ|أمن': 'آمَنَ',
      'قالَ|قول': 'قالَ',
      'كَبُرَ|كبر': 'كَبُرَ',
      'لَيْسَ|ليس': 'لَيْسَ',
    };
    for (final MapEntry(:key, :value) in expected.entries) {
      final lemma = byKey(key);
      expect(lemma.text, value);
      expect(lemma.isCitation, isTrue, reason: key);
      expect(lemmaTextLabel(lemma), 'Dictionary word');
    }
  });

  test('every verb ends like a perfect or says what it is', () {
    for (final l in repo.lemmas) {
      if (!l.isVerb) {
        expect(l.isCitation, isTrue, reason: l.key);
        continue;
      }
      if (!l.isCitation) continue;
      expect(l.text, matches(RegExp('[\u064E\u0649\u0627]\$')), reason: l.key);
      expect(l.text, isNot(contains(RegExp('[\u0671\u0670\u06D6-\u06ED\u0640]'))), reason: l.key);
      // A perfect has no damma but as the middle vowel of family I.
      if (l.text.contains('\u064F')) {
        expect(l.text, matches(RegExp('^.\u064E.\u064F.\u064E\$')), reason: l.key);
      }
    }
  });

  test('a verb without a certain dictionary form is labelled as what it is', () {
    final flagged = {
      for (final l in repo.lemmas)
        if (!l.isCitation) l.text: lemmaTextLabel(l),
    };
    expect(flagged, {
      'يَذَرُ': 'Imperfect',
      'يَلْهَثُ': 'Imperfect',
      'هاتِ': 'Command',
      'تَعالَ': 'Command',
      'دَعْ': 'Command',
      'اخْسَأْ': 'Command',
      'يُحْمَى': 'Passive imperfect',
      'يُهْرَعُ': 'Passive imperfect',
      'يُغاثُ': 'Passive imperfect',
      'سُعِدَ': 'Passive perfect',
      'نُصِبَ': 'Passive perfect',
    });
  });

  test('the conjugation row has a perfect only where the Quran has one', () {
    final ahabba = byKey('أَحْبَبْ|حبب');
    expect(cell(ahabba, 'Perfect').text, 'أَحَبَّ');
    expect(cell(ahabba, 'Imperfect').text, 'يُحِبُّ');

    final ayqana = byKey('يُوقِنُ|يقن');
    expect(ayqana.hasPerfect, isFalse);
    expect(cell(ayqana, 'Perfect').text, isNull);
    expect(cell(ayqana, 'Imperfect').text, 'يُوقِنُ');

    expect(cell(byKey('يَذَرَ|وذر'), 'Perfect').text, isNull);
    expect(cell(byKey('يَذَرَ|وذر'), 'Imperfect').text, 'يَذَرُ');
    expect(cell(byKey('يَبْخَسْ|بخس'), 'Imperfect').note, '3rd masc. sing., jussive');
  });

  test('a perfect never stands beside the imperfect of another verb', () {
    // يَحْزَنُ belongs to حَزِنَ; يَحْزُنُ, in the same entry, to حَزَنَ.
    expect(byKey('يَحْزُن|حزن').imperfect, 'يَحْزَنُ');
    // يَقْدُمُ belongs to قَدَمَ.
    expect(byKey('قَدِمْ|قدم').imperfect, isEmpty);
  });

  test('no verb is listed twice', () {
    expect(lemmaTwinNote(repo, byKey('حادَّ|حدد')), isEmpty);
    expect(lemmaTwinNote(repo, byKey('أَغْنَتْ|غني')), '4 places are family I');
    expect(lemmaTwinNote(repo, byKey('آمَنَ|أمن')), isEmpty);
    expect(
        repo.lemmas
            .where((l) => l.isVerb && l.otherForms.isEmpty && lemmaTwinNote(repo, l).isNotEmpty),
        isEmpty);
  });

  test('two verbs of family IV that the corpus files under family I', () async {
    // يُضَلُّ بِهِ ٱلَّذِينَ كَفَرُوا۟, the passive of أَضَلَّ: ضَلَّ takes no object.
    // فَمَآ أَبْقَىٰ, "He left none": the perfect of بَقِيَ is بَقِيَ.
    for (final (loc, key, tense, passive) in [
      (const WordLoc(9, 37, 6), 'أَضَلَّ|ضلل', 'IMPF', true),
      (const WordLoc(53, 51, 3), 'تُبْقِي|بقي', 'PERF', false),
    ]) {
      final word = await repo.wordAt(loc);
      final lemma = byKey(key);
      expect(word.lemmaId, lemma.id, reason: loc.label);
      expect((lemma.form, lemma.formAt(loc), word.tags.verbForm), (4, 4, 4), reason: loc.label);
      expect((word.tags.has(tense), word.tags.has('PASS')), (true, passive), reason: loc.label);
      expect(await repo.occurrences(lemma), contains(loc));
    }
    final abqa = byKey('تُبْقِي|بقي');
    expect((abqa.text, abqa.count, abqa.hasPerfect, abqa.gloss), ('أَبْقَى', 2, true, 'spare, let remain'));
    expect(cell(abqa, 'Perfect').text, 'أَبْقَى');
    // The places of its perfect and imperfect are in the order of the Quran.
    expect(await repo.occurrences(abqa), [const WordLoc(53, 51, 3), const WordLoc(74, 28, 2)]);
    expect((await repo.firstWordOfTense(abqa, 'PERF'))!.loc, const WordLoc(53, 51, 3));
    for (final key in ['ضَلَّ|ضلل', 'بَقِيَ|بقي']) {
      expect(byKey(key).otherForms, isEmpty, reason: key);
    }
  });

  test('glosses leave out the English of a prefixed و or ف', () {
    expect(byKey('أَبّ|أبب').gloss, 'grass');
    expect(byKey('تَبَسَّمَ|بسم').gloss, 'he smiled');
    // The word itself means it.
    expect(byKey('أَو|').gloss, 'or');
    expect(byKey('ثُمّ|').gloss, 'then');
    final conjunction = RegExp(r'^(and|so|then|but|or)\b');
    expect(repo.lemmas.where((l) => conjunction.hasMatch(l.gloss)).length, lessThan(30));
  });

  test('the family is that of the form shown, also where the corpus has another', () {
    const expected = {
      'سَوَّى|سوي': 2, // سَوَّى
      'أَطاعَ|طوع': 4, // أَطاعَ
      'يَتَضَرَّعُ|ضرع': 5, // تَضَرَّعَ
      'تَجَلَّى|جلو': 5, // تَجَلَّى
      'صَدَّ|صدد': 1, // صَدَّ
      'يَتَمَنَّ|مني': 5, // تَمَنَّى
      'تَتَجافَى|جفو': 6, // تَجافَى
      'دَنا|دنو': 1, // دَنَا
      'تَمارَ|مري': 6, // تَمارَى
      'تَدَلَّى|دلو': 5, // تَدَلَّى
      'تَعاطَى|عطو': 6, // تَعاطَى
      'افْتَرَى|فري': 8, // افْتَرَى
      'تَنادَ|ندي': 6, // تَنادَى
      'تَحَرَّ|حري': 5, // تَحَرَّى
      'تَلَهَّى|لهو': 5, // تَلَهَّى
      'دَسَّى|دسو': 2, // دَسَّى
      'تَلَظَّى|لظي': 5, // تَلَظَّى
      'تَعالَ|علو': 6, // تَعالَ, the command of تَعالَى
      'يُغاثُ|غيث': 1, // "be given rain", of غَيْث, and not أَغاثَ, "to help"
    };
    for (final MapEntry(:key, :value) in expected.entries) {
      expect(byKey(key).form, value, reason: key);
    }
    // The form shown is IV, and so are 39 of its 43 places.
    expect(byKey('أَغْنَتْ|غني').form, 4);
  });

  test('an entry with verbs of two families says so, and which place is which', () async {
    const expected = {
      'أَغْنَتْ|غني': (4, '4 places are family I', [(7, 92, 1), (10, 24, 1), (11, 68, 1), (11, 95, 1)]),
      'رَأَى|رأي': (
        1,
        '4 places are family IV',
        [(3, 152, 4), (4, 105, 4), (8, 43, 4), (79, 20, 4)],
      ),
      'صَبَرَ|صبر': (1, '1 place is family IV', [(2, 175, 4)]),
      'جاءَ|جيأ': (1, '1 place is family IV', [(19, 23, 4)]),
      'هَوَى|هوي': (1, '1 place is family IV', [(53, 53, 4)]),
      'وَدَّ|ودد': (1, '1 place is family III', [(58, 22, 3)]),
      'لَبِثَ|لبث': (1, '1 place is family V', [(33, 14, 5)]),
      'نَذَرْ|نذر': (1, '1 place is family IV', [(21, 45, 4)]),
      'بَدا|بدو': (1, '2 places are family IV', [(5, 101, 4), (5, 101, 4)]),
      'لَمَسُ|لمس': (1, '2 places are family III', [(4, 43, 3), (5, 6, 3)]),
      'عَمِيَ|عمي': (1, '1 place is family IV', [(47, 23, 4)]),
      'فَطَرَ|فطر': (1, '2 places are family V', [(19, 90, 5), (42, 5, 5)]),
      'أَظْهَرَ|ظهر': (4, '1 place is family VI', [(28, 48, 6)]),
      'دَنا|دنو': (1, '1 place is family IV', [(33, 59, 4)]),
      'تَمارَ|مري': (6, '2 places are family III', [(42, 18, 3), (53, 12, 3)]),
      // Places that are nouns have the family 0.
      'أَوْفَى|وفي': (4, '2 places are nouns', [(9, 111, 0), (53, 41, 0)]),
      'أَحْصَى|حصي': (4, '1 place is a noun', [(18, 12, 0)]),
      'أَرْبَى|ربو': (4, '1 place is a noun', [(16, 92, 0)]),
    };
    expect(repo.lemmas.where((l) => l.otherForms.isNotEmpty).map((l) => l.key).toSet(),
        expected.keys.toSet());
    for (final MapEntry(:key, value: (form, note, places)) in expected.entries) {
      final lemma = byKey(key);
      expect(lemma.form, form, reason: key);
      expect(lemmaTwinNote(repo, lemma), note);
      final found = [
        for (final loc in await repo.occurrences(lemma))
          if (lemma.formAt(loc) != form) (loc.surah, loc.ayah, lemma.formAt(loc)),
      ];
      expect(found, places, reason: key);
    }
    // In the list of places each of them says what it is.
    expect(otherFamilyAt(byKey('أَغْنَتْ|غني'), const WordLoc(7, 48, 9)), '');
    expect(otherFamilyAt(byKey('أَغْنَتْ|غني'), const WordLoc(7, 92, 6)), 'Family I');
    expect(otherFamilyAt(byKey('أَوْفَى|وفي'), const WordLoc(9, 111, 25)), 'No verb family');
    // Its gloss is not that of a place where it is a noun, "best (in) calculating".
    expect(byKey('أَحْصَى|حصي').gloss, 'keep count');
  });

  test('دَلَّى, "he made fall", is a word of its own and not دَلَّ, "to show"', () async {
    final dalla = byKey('دَلَّى|دلو');
    expect((dalla.text, dalla.form, dalla.count), ('دَلَّى', 2, 1));
    expect(dalla.gloss, 'he made fall');
    expect(await repo.occurrences(dalla), [const WordLoc(7, 22, 1)]);
    final word = await repo.wordAt(const WordLoc(7, 22, 1));
    expect((word.lemmaId, word.tags.verbForm), (dalla.id, 2));

    final showed = byKey('دَلَّ|دلل');
    expect(showed.count, 6);
    expect(showed.otherForms, isEmpty);
    expect(showed.gloss, 'direct');
    expect(await repo.occurrences(showed), isNot(contains(const WordLoc(7, 22, 1))));
    expect(repo.rootByLetters('دلل')!.count, 7);
    expect(repo.rootByLetters('دلو')!.count, 5);

    // Who collected it at 7:22 before it was moved keeps his card, at a place
    // that still has the word.
    final store = await UserStore.open(repo: repo, storage: MemoryStorage(), autosave: false);
    store.collect(showed, at: const WordLoc(7, 22, 1));
    expect(await store.cardLocation(store.entryOf(showed)!), const WordLoc(20, 40, 6));
    expect(cardPlaceIfLoaded(repo, store, showed), isNull);
    expect((await loadCardPlace(repo, store, showed)).word.lemmaId, showed.id);
  });

  test('أَدْعِيَآء, "adopted sons", is the plural of دَعِيّ and not of دُعاء, "the call"', () async {
    const places = [WordLoc(33, 4, 18), WordLoc(33, 37, 40)];
    final son = byKey('دَعِيّ|دعو');
    expect((son.text, son.form, son.kind, son.count), ('دَعِيّ', 0, 'N', 2));
    expect(son.gloss.toLowerCase(), contains('adopted son'));
    expect(await repo.occurrences(son), places);
    for (final loc in places) {
      expect((await repo.wordAt(loc)).lemmaId, son.id);
    }

    final call = byKey('دُعاء|دعو');
    expect(call.gloss, contains('call'));
    expect(call.count, 20);
    for (final loc in places) {
      expect(await repo.occurrences(call), isNot(contains(loc)));
      // A card of دُعاء that was collected here still opens, at a place that has it.
      final store = await UserStore.open(repo: repo, storage: MemoryStorage(), autosave: false);
      store.collect(call, at: loc);
      final card = await store.cardLocation(store.entryOf(call)!);
      expect((await repo.wordAt(card)).lemmaId, call.id);
      expect(cardPlaceIfLoaded(repo, store, call), isNull);
      expect((await loadCardPlace(repo, store, call)).word.lemmaId, call.id);
    }
  });

  test('no imperfect is taken from a verb with the nūn of emphasis', () {
    // نَصْبِرَ was cut from وَلَنَصْبِرَنَّ, and shown as "we endure".
    expect(byKey('صَبَرَ|صبر').imperfect, 'تَصْبِرُ');
    for (final l in repo.lemmas) {
      if (!l.imperfectTag.endsWith('MOOD:IND')) continue;
      expect(l.imperfect, isNot(endsWith('\u064E')), reason: '${l.key} ${l.imperfect}');
    }
  });

  test('a verb whose only imperfect cannot be shown as it stands has it by hand', () async {
    // Each is the form of its place but for the person and the ending.
    const expected = {
      'أَنسَى|نسي': ('يُنسِى', (6, 68, 15)), // يُنسِيَنَّكَ
      'زَيَّنَ|زين': ('يُزَيِّنُ', (15, 39, 5)), // لَأُزَيِّنَنَّ
      'حَبِطَ|حبط': ('يَحْبَطُ', (39, 65, 10)), // لَيَحْبَطَنَّ
      'يُبَطِّئَ|بطأ': ('يُبَطِّئُ', (4, 72, 4)), // لَّيُبَطِّئَنَّ
      'أَحْضَرَتْ|حضر': ('يُحْضِرُ', (19, 68, 5)), // لَنُحْضِرَنَّهُمْ
      'يَجْرِمَ|جرم': ('يَجْرِمُ', (5, 2, 28)), // يَجْرِمَنَّكُمْ
      'أَغْرَيْ|غرو': ('يُغْرِى', (33, 60, 12)), // لَنُغْرِيَنَّكَ
      'يُصَلَّبُ|صلب': ('يُصَلِّبُ', (7, 124, 7)), // لَأُصَلِّبَنَّكُمْ
      'قَطَّعَ|قطع': ('يُقَطِّعُ', (7, 124, 1)), // لَأُقَطِّعَنَّ
      'مَكَّ|مكن': ('يُمَكِّنُ', (24, 55, 16)), // وَلَيُمَكِّنَنَّ
      'مُلِئَتْ|ملأ': ('يَمْلَأُ', (7, 18, 9)), // لَأَمْلَأَنَّ
      'أَسْكَن|سكن': ('يُسْكِنُ', (14, 14, 1)), // وَلَنُسْكِنَنَّكُمُ
      'اسْتَخَفَّ|خفف': ('يَسْتَخِفُّ', (30, 60, 7)), // يَسْتَخِفَّنَّكَ
      'أَحْتَنِكَ|حنك': ('يَحْتَنِكُ', (17, 62, 12)), // لَأَحْتَنِكَنَّ
      'حَرِّقُ|حرق': ('يُحَرِّقُ', (20, 97, 23)), // لَّنُحَرِّقَنَّهُۥ
      'يَحْطِمَ|حطم': ('يَحْطِمُ', (27, 18, 14)), // يَحْطِمَنَّكُمْ
      'نَسْفَعًۢ|سفع': ('يَسْفَعُ', (96, 15, 5)), // لَنَسْفَعًۢا
      'يُنازِعُ|نزع': ('يُنَٰزِعُ', (22, 67, 8)), // يُنَـٰزِعُنَّكَ
      'تَرْقَى|رقي': ('يَرْقَىٰ', (17, 93, 8)), // أَوْ تَرْقَىٰ, of the 2nd person
    };
    for (final MapEntry(:key, value: (form, (surah, ayah, word))) in expected.entries) {
      final lemma = byKey(key);
      expect((lemma.imperfect, lemma.imperfectTag), (form, '3MS|MOOD:IND'), reason: key);
      final place = await repo.wordAt(WordLoc(surah, ayah, word));
      expect((place.lemmaId, place.tags.has('IMPF')), (lemma.id, true), reason: key);
    }
  });

  test('أَرْسَى, "he made firm", is family IV and in the past', () async {
    final arsa = byKey('أَرْسَى|رسو');
    expect((arsa.form, arsa.hasPerfect, arsa.imperfect), (4, true, ''));
    final tags = (await repo.wordAt(const WordLoc(79, 32, 2))).tags;
    expect((tags.has('PERF'), tags.has('3MS'), tags.verbForm), (true, true, 4));
  });

  test('wrong tags of the corpus are corrected', () async {
    const expected = {
      (79, 32, 2): 'PERF VF:4 3MS', // أَرْسَىٰهَا
      (4, 105, 10): 'PERF VF:4 3MS', // أَرَىٰكَ
      (65, 7, 20): 'PERF 3MS', // ءَاتَىٰهَا
      (79, 22, 3): 'IMPF 3MS', // يَسْعَىٰ
      (59, 9, 2): 'PERF 3MP', // تَبَوَّءُو
      (11, 55, 3): 'IMPV 2MP', // فَكِيدُونِى
      (7, 17, 2): '1S', // لَـَٔاتِيَنَّهُم
      (36, 54, 3): 'IMPF PASS 3FS MOOD:IND', // تُظْلَمُ
      (28, 56, 3): '2MS', // تَهْدِى
      (63, 4, 3): '3FS', // تُعْجِبُكَ
      (12, 111, 11): 'MOOD:IND', // يُفْتَرَىٰ
      (6, 50, 20): 'MOOD:IND', // إِلَّا مَا يُوحَىٰٓ
      (41, 6, 6): 'MOOD:IND', // يُوحَىٰٓ
      (2, 87, 22): 'MOOD:IND', // بِمَا لَا تَهْوَىٰٓ
      (36, 78, 8): 'MOOD:IND', // مَن يُحْىِ ٱلْعِظَـٰمَ
      (11, 105, 2): 'MOOD:IND', // يَوْمَ يَأْتِ
      (50, 41, 3): 'MOOD:IND', // يَوْمَ يُنَادِ
      (60, 12, 10): 'MOOD:SUBJ', // أَن لَّا يُشْرِكْنَ
      (60, 12, 28): 'MOOD:SUBJ', // وَلَا يَعْصِينَكَ
      (4, 65, 12): 'MOOD:SUBJ', // حَتَّىٰ ... ثُمَّ لَا يَجِدُوا۟
      (17, 69, 18): 'MOOD:SUBJ', // ثُمَّ لَا تَجِدُوا۟
      (57, 23, 7): 'MOOD:SUBJ', // لِّكَيْلَا ... وَلَا تَفْرَحُوا۟
      (17, 39, 14): 'MOOD:SUBJ', // فَتُلْقَىٰ
      (17, 93, 8): 'MOOD:SUBJ', // أَوْ تَرْقَىٰ
      (69, 18, 4): '3FS', // لَا تَخْفَىٰ مِنكُمْ خَافِيَةٌ
      (24, 32, 11): 'MOOD:JUS', // يُغْنِهِمُ
      (35, 16, 4): 'MOOD:JUS', // وَيَأْتِ
      (33, 59, 8): 'MOOD:JUS', // يُدْنِينَ
      (2, 233, 23): 'MOOD:JUS', // لَا تُضَآرَّ
      (12, 101, 18): 'IMPV 2MS', // تَوَفَّنِى
      (12, 49, 8): 'VF:1 PASS', // يُغَاثُ
      // Read both ways, and as the corpus has them.
      (9, 120, 15): 'MOOD:JUS', // وَلَا يَرْغَبُوا۟
      (7, 169, 26): 'MOOD:JUS', // أَن لَّا يَقُولُوا۟
    };
    for (final MapEntry(key: (s, a, w), value: tags) in expected.entries) {
      final word = await repo.wordAt(WordLoc(s, a, w));
      for (final tag in tags.split(' ')) {
        expect(word.tags.has(tag), isTrue, reason: '$s:$a:$w ${word.text} $tag');
      }
    }
    for (final (s, a, w) in [(17, 97, 26), (23, 82, 3), (3, 159, 5), (18, 13, 10), (6, 80, 4)]) {
      final word = await repo.wordAt(WordLoc(s, a, w));
      expect(word.tags.has('PASS'), isFalse, reason: '$s:$a:$w ${word.text}');
    }
    // "More numerous": a noun, not "he increased".
    expect((await repo.wordAt(const WordLoc(16, 92, 18))).tags.pos, 'N');
  });

  test('participles and verbal nouns have the family of their verb', () async {
    const participle = 'ACT_PCPL', passive = 'PASS_PCPL', verbal = 'VN';
    const expected = {
      'مُعْتَدي|عدو': (8, participle),
      'مُبارَكَة|برك': (3, passive),
      'مُخْتال|خيل': (8, participle),
      'مُؤْصَدَة|وصد': (4, passive),
      'مُضاعَفَة|ضعف': (3, passive),
      'مُفَصَّلَة|فصل': (2, passive),
      'تَذْكِير|ذكر': (2, verbal),
      'مُتَجاوِرَة|جور': (6, participle),
      'مُقْنِعِي|قنع': (4, participle),
      'مُعْتَرّ|عرر': (8, participle),
      'مُضْطَرّ|ضرر': (8, passive),
      'مُهْلِك|هلك': (4, participle),
      'مُبَشِّرَة|بشر': (2, participle),
      'مُسْوَدَّة|سود': (9, participle),
      'مُرْتاب|ريب': (8, participle),
      'مُنبَثّ|بثث': (7, participle),
      'مُهاجِرَة|هجر': (3, participle),
      'قِتال|قتل': (3, verbal),
      'ظالِم|ظلم': (1, participle),
      'تَكاثُر|كثر': (6, verbal),
      'لاقِي|لقي': (1, participle),
      // Of verbs that the Quran does not have.
      'لِواذ|لوذ': (3, verbal),
      'مِساس|مسس': (3, verbal),
      'قِصاص|قصص': (3, verbal),
      'جِهار|جهر': (3, verbal),
      // Plurals and a name, which are of no family.
      'ضِعاف|ضعف': (0, 'N'),
      'سِراع|سرع': (0, 'N'),
      'حِداد|حدد': (0, 'N'),
      'رِعاء|رعي': (0, 'N'),
      'تَراقِي|ترق': (0, 'N'),
      'مَجُوس|مجس': (0, 'PN'),
      'مُحَمَّد|حمد': (0, 'PN'),
    };
    for (final MapEntry(:key, value: (form, kind)) in expected.entries) {
      final lemma = byKey(key);
      expect((lemma.form, lemma.kind), (form, kind), reason: key);
      // The panel reads the tags of the place.
      for (final loc in await repo.occurrences(lemma)) {
        final tags = (await repo.wordAt(loc)).tags;
        expect(tags.verbForm, form, reason: '$key ${loc.label}');
        for (final k in [participle, passive, verbal]) {
          expect(tags.has(k), k == kind, reason: '$key ${loc.label}');
        }
      }
    }
  });

  test('a pattern outside the ten families gets none of their numbers', () async {
    const expected = {
      'اشْمَأَزَّتْ|شمز': 13,
      'اطْمَأَنَّ|طمأن': 13,
      'مُطْمَئِنّ|طمأن': 13,
      'مُطْمَئِنَّة|طمأن': 13,
      'تَقْشَعِرُّ|قشعر': 13,
      'وَسْوَسَ|وسوس': 12,
      'حَصْحَصَ|حصحص': 12,
      'عَسْعَسَ|عسعس': 12,
      'دَمْدَمَ|دمدم': 12,
      'زُلْزِلُ|زلزل': 12,
      'زُحْزِحَ|زحزح': 12,
      'مُزَحْزِح|زحزح': 12,
      'كُبْكِبُ|كبكب': 12,
      'بُعْثِرَ|بعثر': 12,
      'مُقَنطَرَة|قنطر': 12,
      'مُذَبْذَب|ذبذب': 12,
      'مُهَيْمِن|همن': 12,
      'مُصَيْطِر|سطر': 12,
      'مُدْهامَّتان|دهم': 11,
    };
    expect({for (final l in repo.lemmas) if (l.form > 10) l.key: l.form}, {
      for (final MapEntry(:key, :value) in expected.entries) byKey(key).key: value,
    });
    for (final root in repo.roots.where((r) => r.letters.length > 3)) {
      for (final l in repo.lemmasOfRoot(root)) {
        expect(l.form, anyOf(0, greaterThan(10)), reason: l.key);
      }
    }
    for (final form in [11, 12, 13]) {
      final family = familyInfo(form)!;
      expect(family.isOutside, isTrue);
      expect(family.title, 'Outside the ten families');
      expect(family.short, contains('pattern'));
    }
    expect(familyInfo(12)!.short, 'a four-letter pattern');
    expect(familyInfo(14), isNull);
    expect(allFamilies.map((f) => f.title), hasLength(10));
    expect(allFamilies.any((f) => f.isOutside), isFalse);

    // The family can still be marked as known.
    final store = await UserStore.open(repo: repo, storage: MemoryStorage(), autosave: false);
    final verb = byKey('اشْمَأَزَّتْ|شمز');
    expect(store.markOf(verb).applicable(Flag.family), isTrue);
    store.toggleFlag(verb, Flag.family);
    expect(store.markOf(verb).knows(Flag.family), isTrue);
  });

  test('names have a capital, ordinary words none', () {
    const expected = {
      'مُوسَى|': 'Musa',
      'إِبْراهِيم|': 'Ibrahim',
      'مَرْيَم|': 'Maryam',
      'تَوْراة|': 'the Taurat',
      'سَيْناء|': 'Mount Sinai',
      'أَحْقاف|حقف': 'Al-Ahqaf',
      'نَصْرانِيّ|نصر': 'a Christian',
      'جَهَنَّم|': 'Hell',
      'تَسْنِيم|سنم': 'Tasneem',
      'كَوْثَر|كثر': 'Al-Kauthar',
      'عِلِّيّ|علو': 'Illiyin',
      'رَبّ|ربب': 'Lord',
      'اللَّهُمَّ|أله': 'O Allah',
      // Capitals of reverence, or of a first word.
      'كِتاب|كتب': 'a book',
      'رَسُول|رسل': 'a messenger',
      'عَلِيم|علم': 'all-knower',
      'مُؤْمِن|أمن': 'a believer',
    };
    for (final MapEntry(:key, :value) in expected.entries) {
      expect(byKey(key).gloss, value, reason: key);
    }
    final lower = repo.lemmas.where((l) => l.kind == 'PN' && l.gloss == l.gloss.toLowerCase());
    // شَيْطان, "devil", and جاهِلِيَّة.
    expect(lower.map((l) => l.gloss), ['devil', 'ignorance']);
  });

  test('the gloss is that of the dictionary form where the Quran has it', () {
    const expected = {
      'قالَ|قول': 'he said',
      'كَفَرَ|كفر': 'disbelieved',
      'آثَرَ|أثر': 'preferred',
      'قَلْب|قلب': 'heart',
      'مُؤْمِن|أمن': 'a believer',
      'بَسَطَ|بسط': 'extends',
      'لَبِثَ|لبث': 'he remained',
      'عَذاب|عذب': 'a punishment',
      'اللَّه|أله': 'Allah',
      'لٰكِن|': 'but',
    };
    for (final MapEntry(:key, :value) in expected.entries) {
      expect(byKey(key).gloss, value, reason: key);
    }
  });

  test('the gloss is the sense the word has at most places', () {
    const expected = {
      'حَبْل|حبل': 'a rope', // not "jugular vein"
      'بَعْل|بعل': 'a husband', // not "Baal"
      'قَدَم|قدم': 'a foot',
      'هَواء|هوي': 'the desire',
      'زَكاة|زكو': 'zakah',
      'زُبُر|زبر': 'the scriptures',
      'خَلْف|خلف': 'behind',
      'عَيْن|عين': 'eye',
      'بَرّ|برر': 'the land',
      'فَتَحَ|فتح': 'opened',
      'خَسَفَ|خسف': 'he will cause to swallow',
      'أَحْيا|حيي': 'gives life',
      'نَقَضَتْ|نقض': 'break',
      // The same as ever.
      'كِتاب|كتب': 'a book',
      'رَبّ|ربب': 'Lord',
      'آمَنَ|أمن': 'believed',
      'عَلِمَ|علم': 'knows',
      'يَوْم|يوم': 'day',
      'أَرْض|أرض': 'earth',
      'سَماء|سمو': 'heaven',
      'رَحْمَة|رحم': 'mercy',
      'جَعَلَ|جعل': 'made',
      'نَفْس|نفس': 'soul',
    };
    for (final MapEntry(:key, :value) in expected.entries) {
      expect(byKey(key).gloss, value, reason: key);
    }
  });

  test('a verb shown as active does not have the English of its passive', () {
    const expected = {
      'أَشْرَكَ|شرك': 'associates partners', // not "partners (were) associated"
      'أَطْفَأَ|طفأ': 'extinguish', // not "it (was) extinguished"
      'تَلَى|تلو': 'recite', // not "are recited"
      // The gloss of أَضَلَّ ٱللَّهُ is "is let astray (by) Allah".
      'أَضَلَّ|ضلل': 'led astray',
      'ادّارَكَ|درك': 'overtook one another', // not "is arrested"
      // One place only, "it (is) scattered": chosen by hand.
      'تَذْرُو|ذرو': 'scatter',
    };
    for (final MapEntry(:key, :value) in expected.entries) {
      expect(byKey(key).gloss, value, reason: key);
    }
  });

  test('the gloss of a word in the text keeps its conjunction', () async {
    final word = await repo.wordAt(const WordLoc(80, 31, 2));
    expect(word.gloss.toLowerCase(), startsWith('and'));
  });
}
