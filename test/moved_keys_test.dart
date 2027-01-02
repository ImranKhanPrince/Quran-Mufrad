import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';

/// The corpus has 38 dictionary words twice, some three times, and files 49 plurals
/// and duals apart from their singular. They are one entry
/// each, under one of their old keys (tool/twins.py). The other keys went, and
/// words may be saved under them: test/support/moved_keys.txt says where each
/// one belongs, a line of the key that goes, a tab and the key that stays. That
/// file only grows: no line is taken out or changed.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late QuranRepo repo;
  setUpAll(() async => repo = await QuranRepo.load());

  final moved = {
    for (final line in File('test/support/moved_keys.txt').readAsLinesSync())
      line.split('\t').first: line.split('\t').last,
  };
  // Every key that there has been, in the order of the dictionary.
  final keys = File('test/support/lemma_keys.txt').readAsLinesSync();

  /// [typed] with the marks in the order of the data: a shadda before its vowel.
  /// An editor may keep them the other way round.
  String asStored(String typed) =>
      typed.replaceAllMapped(RegExp('([\u064B-\u0650])\u0651'), (m) => '\u0651${m[1]}');

  test('the keys are those there were, in their order, without the ones that went', () {
    expect(keys, hasLength(4813));
    expect(moved, hasLength(92));
    expect(moved.values.toSet(), hasLength(84));
    expect(repo.lemmas.map((l) => l.key), keys.where((key) => !moved.containsKey(key)));
    expect(repo.lemmas.map((l) => l.id), Iterable<int>.generate(4721));
  });

  test('the data names the keys that went as the file does', () {
    final lexicon = jsonDecode(File('assets/data/lexicon.json').readAsStringSync()) as Map;
    expect(lexicon['moved'], moved);
    expect(repo.movedKeys, moved);
    expect(() => repo.movedKeys['a'] = 'b', throwsUnsupportedError);
  });

  test('a key that went leads to one that stayed, and to nothing else', () {
    for (final MapEntry(key: gone, value: stays) in moved.entries) {
      expect(keys, contains(gone));
      expect(repo.lemmaByKey(stays), isNotNull, reason: stays);
      expect(moved, isNot(contains(stays)), reason: stays);
      // The dictionary answers only for the keys it has.
      expect(repo.lemmaByKey(gone), isNull, reason: gone);
      expect(repo.currentKey(gone), stays);
    }
    for (final key in keys) {
      expect(repo.lemmaByKey(repo.currentKey(key)), isNotNull, reason: key);
    }
    expect(repo.currentKey('مِن|'), 'مِن|');
    expect(repo.currentKey('nothing'), 'nothing');
  });

  test('every place of a word that went is a place of the word that stayed', () async {
    // The first place of each, as the dictionary had it.
    const first = {
      'داع|دعو': '2:186:9',
      'يُرْضِعْ|رضع': '2:233:2',
      'أَمانَت|أمن': '2:283:17',
      'يُوصِي|وصي': '4:12:22',
      'تُسَوَّى|سوي': '4:42:8',
      'يُطاعُ|طوع': '4:64:6',
      'ظالِمِي|ظلم': '4:97:5',
      'امْرُؤٌا|مرأ': '4:176:8',
      'حَسْرَت|حسر': '6:31:13',
      'تَضَرَّعُ|ضرع': '6:43:5',
      'غَمَرَة|غمر': '6:93:28',
      'أَغْنَى|غني': '7:48:9',
      'شَهْوَة|شهو': '7:81:4',
      'مُهْتَدِي|هدي': '7:178:5',
      'هادِي|هدي': '7:186:5',
      'فِئَت|فأي': '8:19:17',
      'قُرْبَة|قرب': '9:99:18',
      'وادِي|ودي': '9:121:9',
      'عال|علو': '10:83:17',
      'صُدُّ|صدد': '13:33:30',
      'والِدَي|ولد': '14:41:4',
      'رادِّي|ردد': '16:71:11',
      'باق|بقي': '16:96:7',
      'مُفْتَر|فري': '16:101:13',
      'مُهْتَد|هدي': '17:97:5',
      'حاضِر|حضر': '18:49:23',
      'امْرَأ|مرأ': '19:28:6',
      'فَتًى|فتي': '21:60:3',
      'تَمَنَّى|مني': '22:52:11',
      'عالي|علو': '23:46:7',
      'كِتابِي|كتب': '27:28:2',
      'مُهْلِكِي|هلك': '28:59:16',
      'رِب|ربو': '30:39:4',
      'بادي|بدو': '33:20:11',
      'غُرُفَة|غرف': '34:37:22',
      'صال|صلي': '37:163:4',
      'حَسْرَتَى|حسر': '39:56:4',
      'مُعْتَد|عدو': '50:25:3',
      'مُناد|ندي': '50:41:4',
      'يُحادُّ|حدد': '58:5:3',
      'يَفْتَرِي|فري': '60:12:23',
      'مُلاقِي|لقي': '62:8:8',
      'مُلاق|لقي': '69:20:4',
      // Plurals and duals.
      'أَصْحاب|صحب': '2:39:6',
      'رِجال|رجل': '2:228:35',
      'آباء|أبو': '2:133:19',
      'سِنِين|سنو': '7:130:5',
      'بُنَىّ|بني': '2:40:1',
      'عِظام|عظم': '2:259:51',
      'حِجارَة|حجر': '2:24:11',
      'كَوافِر|كفر': '60:10:41',
      'حُكّام|حكم': '2:188:9',
      'فُجّار|فجر': '38:28:13',
      'زُرّاع|زرع': '48:29:41',
      'كُبَراء|كبر': '33:67:6',
      'عِصِيّ|عصو': '20:66:6',
      'أَهْواء|هوي': '2:120:18',
      'مَوالِي|ولي': '4:33:3',
      'نُذُور|نذر': '22:29:5',
      'دَوائِر|دور': '9:98:10',
      'أَخْبار|خبر': '9:94:16',
      'فِتْيَة|فتي': '12:62:2',
      'فَتَيان|فتي': '12:36:4',
      'أُنثَيَيْن|أنث': '4:11:8',
      'أَوْلَيان|ولي': '5:107:14',
      'خَزَنَت|خزن': '39:71:14',
      'رِعاء|رعي': '28:23:24',
      'مَحارِيب|حرب': '34:13:6',
      'أَفْواه|فوه': '3:118:19',
      'أَعْلَوْن|علو': '3:139:6',
      'أَحْمال|حمل': '65:4:16',
      'مَعايِش|عيش': '7:10:8',
      'شَمائِل|شمل': '7:17:11',
      'مَدائِن|مدن': '7:111:6',
      'جُدُر|جدر': '59:14:11',
      'جَوار|جري': '42:32:3',
      'نَواصِي|نصي': '55:41:5',
      'شُهُب|شهب': '72:8:8',
      'أَحْقاب|حقب': '78:23:3',
      'فَواكِه|فكه': '23:19:10',
      'صَوافّ|صفف': '22:36:14',
      'إِخْوَة|أخو': '4:11:46',
      'أَوْدِيَة|ودي': '13:17:6',
      'خُضْر|خضر': '12:43:13',
      'سُود|سود': '35:27:22',
      'صُفْر|صفر': '77:33:3',
      'لُدّ|لدد': '19:97:10',
      'ذُلُل|ذلل': '16:69:9',
      'سِراع|سرع': '50:44:5',
      'ضِعاف|ضعف': '4:9:8',
      'غُيُوب|غيب': '5:109:15',
      'فُرادَى|فرد': '6:94:3',
    };
    expect(first.keys.map(asStored).toSet(), moved.keys.toSet());
    final occurrences = <String, List<WordLoc>>{};
    for (final MapEntry(key: gone, value: place) in first.entries) {
      final [s, a, w] = place.split(':').map(int.parse).toList();
      final lemma = repo.lemmaByKey(moved[asStored(gone)]!)!;
      final word = (await repo.surah(s)).ayahs[a - 1].words[w - 1];
      expect(word.lemmaId, lemma.id, reason: '$gone $place');
      occurrences[lemma.key] ??= await repo.occurrences(lemma);
      expect(occurrences[lemma.key]!.map((l) => '${l.surah}:${l.ayah}:${l.word}'), contains(place));
      expect(occurrences[lemma.key], hasLength(lemma.count), reason: lemma.key);
    }
  });

  test('each word that stayed is shown in its dictionary form, with all its places', () {
    const expected = {
      'كِتاب|كتب': ('كِتاب', 'a book', 261),
      'مُهْتَدي|هدي': ('مُهْتَدٍ', 'a guided one', 21),
      'سَوَّى|سوي': ('سَوَّى', 'proportioned; leveled', 14),
      'ظالِم|ظلم': ('ظالِم', 'the wrongdoer', 131),
      'مُلاقُوا|لقي': ('مُلاقٍ', 'one who will meet', 7),
      'والِد|ولد': ('والِد', 'a father (dual: parents)', 23),
      'يَتَمَنَّ|مني': ('تَمَنَّى', 'he wished', 9),
      'حَسْرَة|حسر': ('حَسْرَة', 'a regret', 9),
      'مُعْتَدي|عدو': ('مُعْتَدٍ', 'a transgressor', 9),
      'حاضِرِي|حضر': ('حاضِر', 'present', 2),
      'غُرْفَة|غرف': ('غُرْفَة', 'a high dwelling; a handful scooped up', 6),
      'فِئَة|فأي': ('فِئَة', 'a group', 11),
      'رِبا|ربو': ('رِبا', 'usury', 8),
      'أَطاعَ|طوع': ('أَطاعَ', 'he obeyed', 74),
      'أَغْنَتْ|غني': ('أَغْنَى', 'avail; enrich', 39),
      'شَهَوَة|شهو': ('شَهْوَة', 'desire, lust', 5),
      'افْتَرَى|فري': ('افْتَرَى', 'invents', 51),
      'صَدَّ|صدد': ('صَدَّ', 'hinder; clamor, laugh aloud', 38),
      'مُنادِي|ندي': ('مُنادٍ', 'a caller', 2),
      'أَوْصا|وصي': ('أَوْصَى', 'instructs', 6),
      'أَرْضَعَتْ|رضع': ('أَرْضَعَ', 'nurse', 6),
      'أَمانَة|أمن': ('أَمانَة', 'a trust', 6),
      'يَتَضَرَّعُ|ضرع': ('تَضَرَّعَ', 'humble oneself', 4),
      'مُهْلِك|هلك': ('مُهْلِك', 'one who destroys', 6),
      'مُفْتَري|فري': ('مُفْتَرٍ', 'one who invents lies', 3),
      'حادَّ|حدد': ('حادَّ', 'oppose', 4),
      'قُرُبَة|قرب': ('قُرْبَة', 'a means of nearness', 2),
      'رادّ|ردد': ('رادّ', 'one who gives back; a repeller', 4),
      'فَتَى|فتي': ('فَتًى', 'a youth; a young servant', 8),
      'عالِي|علو': ('عالٍ', 'high, upper; haughty', 7),
      'هاد|هدي': ('هادٍ', 'guide', 10),
      'واد|ودي': ('وادٍ', 'valley', 10),
      'داعِي|دعو': ('داعٍ', 'caller', 7),
      'باد|بدو': ('بادٍ', 'a desert dweller; a visitor', 2),
      'غَمْرَة|غمر': ('غَمْرَة', 'confusion; agony', 4),
      'امْرِئ|مرأ': ('امْرُؤ', 'person', 7),
      'باقي|بقي': ('باقٍ', 'remaining', 3),
      'صالُوا|صلي': ('صالٍ', 'one who will burn', 3),
      // With their plurals and duals.
      'صاحِب|صحب': ('صاحِب', 'a companion; an inhabitant', 90),
      'رَجُل|رجل': ('رَجُل', 'a man', 55),
      'أَب|أبو': ('أَب', 'a father, a forefather', 110),
      'سَنَة|سنو': ('سَنَة', 'year', 19),
      'ابْن|بني': ('ابْن', 'a son (plural: sons, children)', 137),
      'عَظْم|عظم': ('عَظْم', 'a bone', 15),
      'حَجَر|حجر': ('حَجَر', 'the stone', 12),
      'كافِرَة|كفر': ('كافِرَة', 'disbelieving', 2),
      'حاكِم|حكم': ('حاكِم', 'a judge', 6),
      'فاجِر|فجر': ('فاجِر', 'wicked', 5),
      'زارِع|زرع': ('زارِع', 'a sower, a grower', 2),
      'كَبِير|كبر': ('كَبِير', 'great', 41),
      'عَصا|عصو': ('عَصا', 'staff', 12),
      'هَواء|هوي': ('هَوًى', 'the desire', 27),
      'مَوْلَى|ولي': ('مَوْلَى', 'a protector, an ally; an heir', 21),
      'نَذْر|نذر': ('نَذْر', 'vow', 3),
      'دائِرَة|دور': ('دائِرَة', 'the turn', 4),
      'خَبَر|خبر': ('خَبَر', 'news, information', 5),
      'أُنثَى|أنث': ('أُنثَى', 'female', 30),
      'أَوْلَى|ولي': ('أَوْلَى', 'nearer, more entitled; woe', 12),
      'خازِن|خزن': ('خازِن', 'a keeper, one who stores', 5),
      'راعي|رعي': ('راعي', 'a shepherd; one who looks after', 3),
      'مِحْراب|حرب': ('مِحْراب', 'the prayer chamber', 5),
      'فا|فوه': ('فُوه', 'a mouth', 13),
      'أَعْلَى|علو': ('أَعْلَى', 'the highest', 11),
      'حَمْل|حمل': ('حَمْل', 'a burden; a pregnancy', 8),
      'مَعِيشَة|عيش': ('مَعِيشَة', 'livelihood, a life', 5),
      'شِمال|شمل': ('شِمال', 'left', 10),
      'مَدِينَة|مدن': ('مَدِينَة', 'the city', 17),
      'جِدار|جدر': ('جِدار', 'a wall', 3),
      'جارِيَة|جري': ('جارِيَة', 'flowing; a ship', 6),
      'ناصِيَة|نصي': ('ناصِيَة', 'a forelock', 4),
      'شِهاب|شهب': ('شِهاب', 'a burning flame', 5),
      'حُقُب|حقب': ('حُقُب', 'a long period', 2),
      'فاكِهَة|فكه': ('فاكِهَة', 'fruit', 14),
      'صافَّة|صفف': ('صافَّة', 'lined up; with wings outspread', 4),
      'أَخ|أخو': ('أَخ', 'a brother', 82),
      'أَخْضَر|خضر': ('أَخْضَر', 'green', 6),
      'أَسْوَد|سود': ('أَسْوَد', 'black', 2),
      'صَفْراء|صفر': ('صَفْراء', 'yellow', 2),
      'أَلَدّ|لدد': ('أَلَدّ', 'fiercely quarrelsome', 2),
      'ذَلُول|ذلل': ('ذَلُول', 'tamed; made easy', 3),
      'سَرِيع|سرع': ('سَرِيع', 'swift', 12),
      'ضَعِيف|ضعف': ('ضَعِيف', 'weak', 9),
      'غَيْب|غيب': ('غَيْب', 'unseen', 53),
      'فَرْد|فرد': ('فَرْد', 'alone', 5),
    };
    expect(expected.keys.map(asStored).toSet(), moved.values.toSet());
    for (final MapEntry(:key, value: (shown, meaning, count)) in expected.entries) {
      final lemma = repo.lemmaByKey(asStored(key))!;
      expect((lemma.text, lemma.gloss, lemma.count), (asStored(shown), meaning, count), reason: key);
    }
    // بادِي of 11:27, "at first sight", is another word.
    expect(repo.lemmaByKey('بادِي|بدو')!.count, 1);
  });
}
