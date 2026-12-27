import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';

/// The corpus has 38 dictionary words twice, some three times. They are one entry
/// each, under one of their old keys (tool/twins.py). The other keys went, and
/// words may be saved under them: test/support/moved_keys.txt says where each
/// one belongs, a line of the key that goes, a tab and the key that stays. That
/// file is never written again.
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
    expect(keys, hasLength(4789));
    expect(moved, hasLength(43));
    expect(moved.values.toSet(), hasLength(38));
    expect(repo.lemmas.map((l) => l.key), keys.where((key) => !moved.containsKey(key)));
    expect(repo.lemmas.map((l) => l.id), Iterable<int>.generate(4746));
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

  test('each of the 38 is shown in its dictionary form, with all its places', () {
    const expected = {
      'كِتاب|كتب': ('كِتاب', 'a book', 261),
      'مُهْتَدي|هدي': ('مُهْتَدٍ', 'a guided one', 21),
      'سَوَّى|سوي': ('سَوَّى', 'proportioned', 14),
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
      'أَغْنَتْ|غني': ('أَغْنَى', 'avail; enrich', 43),
      'شَهَوَة|شهو': ('شَهْوَة', 'desire, lust', 5),
      'افْتَرَى|فري': ('افْتَرَى', 'invents', 51),
      'صَدَّ|صدد': ('صَدَّ', 'hinder', 38),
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
      'فَتَى|فتي': ('فَتًى', 'a youth; a young servant', 4),
      'عالِي|علو': ('عالٍ', 'high, upper; haughty', 7),
      'هاد|هدي': ('هادٍ', 'guide', 10),
      'واد|ودي': ('وادٍ', 'valley', 8),
      'داعِي|دعو': ('داعٍ', 'caller', 7),
      'باد|بدو': ('بادٍ', 'a desert dweller; a visitor', 2),
      'غَمْرَة|غمر': ('غَمْرَة', 'confusion; agony', 4),
      'امْرِئ|مرأ': ('امْرُؤ', 'person', 7),
      'باقي|بقي': ('باقٍ', 'remaining', 3),
      'صالُوا|صلي': ('صالٍ', 'one who will burn', 3),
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
