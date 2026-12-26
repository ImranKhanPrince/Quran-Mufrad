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

  void check(Map<String, String> expected) {
    for (final MapEntry(:key, :value) in expected.entries) {
      expect(repo.lemmaByKey(key)?.gloss, value, reason: key);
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
      'امْرَأ|مرأ': 'a man', // not "an evil man"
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
      // تَهْوِي; "to desire" is هَوِيَ يَهْوَى.
      'هَوَى|هوي': 'it goes down',
      // Two words that the corpus has as one, see APART in tool/spelling.py.
      'هَواء|هوي': 'the desire',
      'هَوَآء|هوي': 'empty',
      'طائِف|طوف': 'one who goes around, a visitation',
      'حالَ|حول': 'come between',
      'عَصْف|عصف': 'husk',
      'أَسْكَن|سكن': 'have settled',
      'أَلْزَمَ|لزم': 'made them adhere',
      'يُرْهِقَ|رهق': 'he would overburden them',
      'ضارّ|ضرر': 'one who harms',
      'يَذَرَ|وذر': 'leave',
      'مُنكِر|نكر': 'rejecters',
      'مَقْضِيّ|قضي': 'decreed',
      'اخْتَلَطَ|خلط': 'mingles',
      'صَغَتْ|صغو': 'inclined',
      'دَأْب|دأب': 'habit, behavior',
      'كَبِيرَة|كبر': 'great',
      'أَسْرَى|سري': 'travel by night',
      'يَرْغَبُ|رغب': 'desire, turn away from',
    });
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
      'غُرُفَة|غرف': 'a high dwelling',
      'غُرْفَة|غرف': 'a high dwelling',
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
    final joined = RegExp(r'^(and|so|so that|that(?! which| one)|lest|let(?! go)|which|whether|though) \w');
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
      'نَفْس|نفس': 'soul',
      'عَذاب|عذب': 'a punishment',
      'رَسُول|رسل': 'a messenger',
      'آيَة|أيي': 'a sign',
      'نار|نور': 'fire',
      'خَلَقَ|خلق': 'created',
      'جَعَلَ|جعل': 'made',
      'ماء|موه': 'water',
      'نُور|نور': 'a light',
    });
  });
}
