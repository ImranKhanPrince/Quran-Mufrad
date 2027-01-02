import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';

/// The meaning of every dictionary word (tool/meanings.py), as the data has it.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late QuranRepo repo;
  setUpAll(() async {
    QuranRepo.useIsolates = false;
    repo = await QuranRepo.load();
  });
  tearDownAll(() => QuranRepo.useIsolates = true);

  /// [typed] with a shadda before its vowel, as the data has it.
  String asStored(String typed) =>
      typed.replaceAllMapped(RegExp('([\u064B-\u0650])\u0651'), (m) => '\u0651${m[1]}');

  void check(Map<String, String> expected) {
    for (final MapEntry(:key, :value) in expected.entries) {
      expect(repo.lemmaByKey(asStored(key))?.gloss, value, reason: key);
    }
  }

  test('a particle does not mean the word that follows it', () {
    check({
      'ف|': 'so, then', // not "they", of فَهُمْ
      'و|': 'and, while', // not "while he", of وَهُوَ
      'ل|': 'for, to', // not "for them"
      'ب|': 'with, by, in', // not "with it"
      'هَل|': 'is? do?',
      'ه|': 'here, lo', // not "here you are", of هَٰٓأَنتُمْ
      'إِيّا|': 'alone', // not "him alone"
      'وَيْ|': 'ah!',
      'مِن|': 'from',
      'عَلَى|': 'on',
      'إِلَى|': 'to',
      'فِي|': 'in',
      'عَن|': 'from',
      'لَم|': 'not',
      'أَنَا|': 'I', // not "I am"
      'هِيَ|': 'she, it',
      'لَيْسَ|ليس': 'is not',
      'حَسْب|حسب': 'sufficient', // not "sufficient for us"
    });
  });

  test('a meaning is that of the word and not of its neighbours', () {
    check({
      'رُوح|روح': 'the spirit', // "holy" at 4 of its 21 places
      'قُدُس|قدس': 'holy',
      'إِرْبَة|أرب': 'desire, need', // not "having no physical desire"
      'يَقْتُرُ|قتر': 'be stingy', // not "are not stingy"
      'أَقْدَم|قدم': 'most ancient', // not "your forefathers"
      'مَوْلُود|ولد': 'born, a child', // not "father", of مَوْلُودٌ لَهُ
      'عَزْم|عزم': 'determination', // not "the matters"
      'مُشْرِك|شرك': 'a polytheist',
      'نُون|نون': 'a fish',
      'وَطَر|وطر': 'a need',
      'وَكَزَ|وكز': 'struck with his fist',
    });
  });

  test('a meaning belongs to the word shown', () {
    check({
      // تَهْوِي; "to desire" is هَوِيَ يَهْوَى, a word of its own.
      'هَوَى|هوي': 'fall, go down; incline', // 20:81, 22:31, 53:1; 14:37
      'هَوِيَ|هوي': 'desire',
      // Two words that the corpus has as one, see APART in tool/spelling.py.
      'هَواء|هوي': 'the desire',
      'هَوَآء|هوي': 'empty',
      'طائِف|طوف': 'one who goes around, a visitation',
      'حالَ|حول': 'come between',
      'أَسْكَن|سكن': 'have settled',
      'أَلْزَمَ|لزم': 'made adhere, compelled',
      'ضارّ|ضرر': 'one who harms',
      'يَذَرَ|وذر': 'leave',
      'مُنكِر|نكر': 'one who rejects',
      'مَقْضِيّ|قضي': 'decreed',
      'اخْتَلَطَ|خلط': 'mingles',
      'صَغَتْ|صغو': 'inclined',
      'دَأْب|دأب': 'habit, behavior',
      'كَبِيرَة|كبر': 'great',
      'أَسْرَى|سري': 'travel by night',
      'يَرْغَبُ|رغب': 'desire, turn away from',
    });
  });

  test('a meaning fits every place, or says each of its senses', () {
    check({
      'عالِي|علو': 'high, upper; haughty', // 11:82, 76:21; 44:31. Not "arrogant"
      'سَمِيّ|سمو': 'a namesake, an equal', // not "name"
      'جَدَل|جدل': 'dispute, argument', // not "quarrelsome"
      'عَنَت|عنت': 'hardship, distress', // not "committing sin"
      'ظِهْرِيّ|ظهر': 'cast behind the back', // not "backs"
      'رَيْحان|روح': 'scented plants; bounty', // 55:12; 56:89
      'عَصْف|عصف': 'husk; blowing violently', // 55:12, 105:5; 77:2
      'غُرْفَة|غرف': 'a high dwelling; a handful scooped up', // 25:75; 2:249
      'فَرَغْ|فرغ': 'finished',
      'يُرْهِقَ|رهق': 'overburdened',
      'اسْتَخَفَّ|خفف': 'found light; fooled', // 16:80; 30:60, 43:54
      'ساق|سوق': 'a shin, a leg; a stem', // 27:44; 48:29
      'فَرْث|فرث': 'the contents of the bowels', // not "bowels"
      'نَسْف|نسف': 'scattering', // not "particles"
      'وَعِيد|وعد': 'a threat, a warning', // three of six are "my threat"
    });
  });

  test('a verb does not keep the persons of one verse', () {
    check({
      'فَتَحَ|فتح': 'opened', // not "we opened"
      'نَجَّى|نجو': 'save', // not "we will save"
      'أَزَلَّ|زلل': 'caused to slip', // not "made them slip"
      'أُفِكَ|أفك': 'turn away, falsify', // not "to turn us away"
      'عَنِ|عنت': 'suffer hardship', // not "distresses you"
      'فَتَنُ|فتن': 'put to the test; tempt, persecute', // not "we tried"
      'يَتَضَرَّعُ|ضرع': 'humble oneself',
      'عَرَضَ|عرض': 'he displayed', // "he" is the person a verb is shown in
    });
    final persons = RegExp(r'\b(you|your|they|them|their|we|us|our|i|me|my|she|her|him|'
        r'themselves|yourselves|yourself)\b');
    for (final l in repo.lemmas.where((l) => l.isVerb)) {
      expect(l.gloss.toLowerCase(), isNot(matches(persons)), reason: l.key);
    }
  });

  test('a verb shown in the active has an active meaning, also if it is only ever passive', () async {
    final passive = RegExp(
        r'^((it|he) )?((is|are|was|were|be|been|being|has|have|will|can|could) )+\w+(ed|en)\b');
    final active = <int>{};
    for (var n = 1; n <= 114; n++) {
      for (final ayah in (await repo.surah(n)).ayahs) {
        for (final w in ayah.words) {
          if (!w.tags.has('PASS')) active.add(w.lemmaId);
        }
      }
    }
    var count = 0;
    for (final l in repo.lemmas.where((l) => l.isVerb && !active.contains(l.id))) {
      if (l.textTags.contains('PASS')) continue; // shown as a passive
      count++;
      expect(l.gloss, isNot(matches(passive)), reason: l.key);
    }
    // نَصَبَ among them since نَصِبَ, "to toil" (94:7), is a word of its own.
    expect(count, 58);
    check({
      'أُشْرِبُ|شرب': 'make drink', // not "they were made to drink"
      'أُهِلَّ|هلل': 'dedicate',
      'يُحْمَدُ|حمد': 'praise',
      'حُلُّ|حلي': 'adorn',
      'ثُوِّبَ|ثوب': 'reward',
      'أَخْزَيْ|خزي': 'disgrace', // not "will be disgraced", of a verb with active places too
      // Shown in the passive, and meaning it.
      'يُحْمَى|حمي': 'it will be heated',
    });
  });

  test('a singular has the meaning of one, a plural that of many', () {
    check({
      'عالَم|علم': 'a world', // not "the worlds"
      'خاسِر|خسر': 'a loser',
      'مُنافِق|نفق': 'a hypocrite',
      'صالِحَة|صلح': 'a righteous deed',
      'رِجْل|رجل': 'a foot',
      'قَلَم|قلم': 'a pen',
      'بَطْن|بطن': 'a belly',
      'صائِمَة|صوم': 'a woman who fasts',
      'مُقْسِط|قسط': 'one who acts justly',
      // Plurals, and nouns of a kind.
      'رَجُل|رجل': 'a man', // not "men"
      'رِهان|رهن': 'pledges',
      'نَخْل|نخل': 'date-palms',
    });
    final many = RegExp(r'^(those|the ones)\b');
    expect([for (final l in repo.lemmas) if (!l.isVerb && many.hasMatch(l.gloss)) l.key],
        [asStored('خَوالِف|خلف')]);
  });

  test('active and passive, and who does what', () {
    check({
      'اسْتَهْوَتْ|هوي': 'enticed', // not "has been enticed"
      'تَذْرُو|ذرو': 'scatter', // not "is scattered"
      'مُحِلِّي|حلل': 'one who permits', // not "being permitted"
      'يُعْجِزَ|عجز': 'frustrate', // not "escape"
      'مُعْجِز|عجز': 'one who frustrates',
      'مُلاقُوا|لقي': 'one who will meet',
      'خالِد|خلد': 'abiding forever',
      'سَمْع|سمع': 'the hearing',
      'صَبَرَ|صبر': 'be patient', // not "patient"
      'ثَقُلَتْ|ثقل': 'be heavy',
      'كَفَى|كفي': 'is sufficient',
    });
  });

  test('the English of what is attached to a noun is left out', () async {
    check({
      'بَصَل|بصل': 'onions', // وَبَصَلِهَا, "its onions"
      'عَصا|عصو': 'staff', // بِعَصَاكَ, "with your staff"
      'إِذْن|أذن': 'permission',
      'مِشْكاة|شكو': 'a niche',
      'حُجَّة|حجج': 'argument', // "any argument"
      // Shown in the singular, where the Quran has only plurals.
      'خَطِيئَة|خطأ': 'a sin',
      'أَثَر|أثر': 'a trace, a footstep',
      'شِرْذِمَة|شرذم': 'a band', // "certainly a band"
      'مُسْتَهْزِء|هزأ': 'a mocker',
      'خُطُوَة|خطو': 'a footstep',
      'حُجُرَة|حجر': 'a private chamber',
      'بِنْت|بني': 'a daughter',
      'مُهْتَدي|هدي': 'a guided one',
      'مُغِيرَة|غير': 'one that charges',
      // Adjectives, whose glosses are nouns: "(in) satisfaction".
      'هَنِيئ|هنأ': 'pleasant, wholesome',
      'مَرِيئ|مرأ': 'wholesome, easy',
      'كُفْران|كفر': 'rejection, ingratitude', // not "rejected"
    });
    // The word in its ayah keeps it.
    final word = await repo.wordAt(const WordLoc(2, 61, 22));
    expect(word.lemmaId, repo.lemmaByKey('بَصَل|بصل')!.id);
    expect(word.gloss, contains('its onions'));
  });

  test('no meaning is cut or carries what is not the word', () {
    final possessive = RegExp(r'^(my|your|his|her|its|our|their) ');
    final sentence = RegExp(r'^(any|surely|certainly|indeed),? \w');
    final joined = RegExp(r'^(and|so|so that|that(?! which| one)|lest|let(?! go| gloat)|which|whether|though) \w');
    final punctuation = RegExp('["“”]|^[\'.,;:]|[\'.,;:]\$');
    for (final l in repo.lemmas) {
      final gloss = l.gloss;
      expect(gloss.trim(), isNotEmpty, reason: l.key);
      expect(gloss, isNot(matches(punctuation)), reason: l.key);
      if (l.rootId < 0 || l.kind == 'PRON') continue; // particles
      expect(gloss, isNot(matches(sentence)), reason: l.key);
      expect(gloss, isNot(matches(joined)), reason: l.key);
      if (!l.isVerb) expect(gloss, isNot(matches(possessive)), reason: l.key);
    }
  });

  test('common words mean what they always did', () {
    check({
      'كِتاب|كتب': 'a book',
      'رَبّ|ربب': 'Lord',
      'قالَ|قول': 'he said',
      'آمَنَ|أمن': 'believed',
      'عَلِمَ|علم': 'knows',
      'يَوْم|يوم': 'day',
      'أَرْض|أرض': 'earth',
      'سَماء|سمو': 'heaven',
      'ناس|أنس': 'the people',
      'رَحْمَة|رحم': 'mercy',
      'قَلْب|قلب': 'heart',
      'نَفْس|نفس': 'self; soul, person',
      'عَذاب|عذب': 'a punishment',
      'رَسُول|رسل': 'a messenger',
      'آيَة|أيي': 'a sign; a verse',
      'نار|نور': 'fire',
      'خَلَقَ|خلق': 'created',
      'جَعَلَ|جعل': 'made',
      'ماء|موه': 'water',
      'نُور|نور': 'a light',
    });
  });
}
