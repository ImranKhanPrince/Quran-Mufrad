import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/features/revise/card_place.dart';

/// Places that the corpus files under another word of their root: "forty" under
/// "four", "iron collars" under "rancor" (PARTED in tool/morphology.py). Since
/// build 1.0.0+9 they are under the word they are. The word they were under
/// stays, with its other places.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late QuranRepo repo;
  setUpAll(() async => repo = await QuranRepo.load());

  /// [typed] with a shadda before its vowel, as the data has it.
  String asStored(String typed) =>
      typed.replaceAllMapped(RegExp('([\u064B-\u0650])\u0651'), (m) => '\u0651${m[1]}');

  Lemma byKey(String key) {
    final lemma = repo.lemmaByKey(asStored(key));
    expect(lemma, isNotNull, reason: key);
    return lemma!;
  }

  // The word they were under, the word they are under, the places.
  const parted = [
    ('أَرْبَع|ربع', 'أَرْبَعِين|ربع', '2:51:4 5:26:5 7:142:10 46:15:19'),
    ('هَوَى|هوي', 'هَوِيَ|هوي', '2:87:22 5:70:14 53:23:19'),
    ('هُود|هود', 'هائِد|هود', '2:111:8 2:135:3 2:140:10'),
    ('قائِم|قوم', 'قِيام|قوم', '4:5:9 5:97:6 51:45:4'),
    ('أَغْنَتْ|غني', 'غَنِيَ|غني', '7:92:6 10:24:37 11:68:3 11:95:3'),
    ('ثَلاث|ثلث', 'ثَلاثِين|ثلث', '7:142:3 46:15:12'),
    ('سَبْع|سبع', 'سَبْعِين|سبع', '7:155:4 9:80:10 69:32:5'),
    ('غِلّ|غلل', 'غُلّ|غلل', '7:157:27 13:5:17 34:33:24 36:8:5 40:71:2 76:4:5'),
    ('حَصِرَتْ|حصر', 'حَصَرَ|حصر', '9:5:10'),
    ('فَرَقْ|فرق', 'فَرِقَ|فرق', '9:56:10'),
    ('بَعُدَتْ|بعد', 'بَعِدَ|بعد', '11:95:9'),
    ('شِعْر|شعر', 'شَعْر|شعر', '16:80:21'),
    ('ثانِي|ثني', 'ثانٍ|ثني', '22:9:1'),
    ('شُحّ|شحح', 'شَحِيح|شحح', '33:19:1 33:19:22'),
    ('تِسْع|تسع', 'تِسْعُون|تسع', '38:23:6'),
    ('خَصِيم|خصم', 'خِصام|خصم', '43:18:7'),
    ('حُلُم|حلم', 'حِلْم|حلم', '52:32:3'),
    ('هَوَى|هوي', 'أَهْوَى|هوي', '53:53:2'),
    ('آنِيَة|أني', 'إِناء|أني', '76:15:3'),
    ('نُصِبَتْ|نصب', 'نَصِبَ|نصب', '94:7:3'),
    ('مَثَل|مثل', 'مِثْل|مثل', '6:38:12 6:160:6 7:194:8 47:10:16 47:38:29 56:23:1 56:61:4 76:28:8'),
    ('أَظْهَرَ|ظهر', 'تَظاهَرُ|ظهر', '28:48:22'),
    ('تَقِيّ|وقي', 'تُقاة|وقي', '3:102:7'),
    ('حَفِيظ|حفظ', 'حافِظ|حفظ', '6:61:7'),
    ('تَمارَ|مري', 'تُمارِ|مري', '42:18:17 53:12:1'),
    ('كَبُرَ|كبر', 'كَبِرَ|كبر', '4:6:19'),
    ('لَبَسْ|لبس', 'لَبِسَ|لبس', '16:14:12 18:31:15 35:12:19 44:53:1'),
    ('بَلَوْ|بلو', 'بَلِيَ|بلو', '20:120:13'),
    ('حَرام|حرم', 'حَرَم|حرم', '28:57:12 29:67:5'),
    ('سُجُود|سجد', 'ساجِد|سجد', '2:125:22 22:26:16'),
    ('لَيْل|ليل', 'لَيْلَة|ليل', '19:10:12 34:18:15 69:7:4 89:2:1'),
  ];
  List<WordLoc> places(String text) => [
    for (final place in text.split(' '))
      if (place.split(':').map(int.parse).toList() case [final s, final a, final w]) WordLoc(s, a, w),
  ];

  test('the 24 new words come last, each with its text, kind, family, count and meaning', () {
    const expected = {
      'أَرْبَعِين|ربع': ('أَرْبَعِين', 'N', 0, 4, 'forty'),
      'هَوِيَ|هوي': ('هَوِيَ', 'V', 1, 3, 'desire'),
      'هائِد|هود': ('هائِد', 'ACT_PCPL', 1, 3, 'a Jew'),
      'قِيام|قوم': ('قِيام', 'VN', 1, 3, 'standing; a means of support'),
      'غَنِيَ|غني': ('غَنِيَ', 'V', 1, 4, 'dwell, flourish'),
      'ثَلاثِين|ثلث': ('ثَلاثِين', 'N', 0, 2, 'thirty'),
      'سَبْعِين|سبع': ('سَبْعِين', 'N', 0, 3, 'seventy'),
      'غُلّ|غلل': ('غُلّ', 'N', 0, 6, 'a shackle, an iron collar'),
      'حَصَرَ|حصر': ('حَصَرَ', 'V', 1, 1, 'besiege'),
      'فَرِقَ|فرق': ('فَرِقَ', 'V', 1, 1, 'be afraid'),
      'بَعِدَ|بعد': ('بَعِدَ', 'V', 1, 1, 'perish'),
      'شَعْر|شعر': ('شَعْر', 'N', 0, 1, 'hair'),
      'ثانٍ|ثني': ('ثانٍ', 'ACT_PCPL', 1, 1, 'twisting, turning away'),
      'شَحِيح|شحح': ('شَحِيح', 'N', 0, 2, 'stingy, miserly'),
      'تِسْعُون|تسع': ('تِسْعُون', 'N', 0, 1, 'ninety'),
      'خِصام|خصم': ('خِصام', 'VN', 3, 1, 'dispute, argument'),
      'حِلْم|حلم': ('حِلْم', 'N', 0, 1, 'the mind, reason'),
      'أَهْوَى|هوي': ('أَهْوَى', 'V', 4, 1, 'he overthrew'),
      'إِناء|أني': ('إِناء', 'N', 0, 1, 'a vessel'),
      'نَصِبَ|نصب': ('نَصِبَ', 'V', 1, 1, 'toil, strive'),
      'كَبِرَ|كبر': ('كَبِرَ', 'V', 1, 1, 'grow up'),
      'لَبِسَ|لبس': ('لَبِسَ', 'V', 1, 4, 'wear'),
      'بَلِيَ|بلو': ('بَلِيَ', 'V', 1, 1, 'decay, wear out'),
      'حَرَم|حرم': ('حَرَم', 'N', 0, 2, 'a sanctuary'),
    };
    expect(repo.lemmas.skip(4697).map((l) => l.key), expected.keys.map(asStored));
    for (final MapEntry(:key, value: (text, kind, form, count, gloss)) in expected.entries) {
      final lemma = byKey(key);
      expect((lemma.text, lemma.kind, lemma.form, lemma.count, lemma.gloss),
          (asStored(text), kind, form, count, gloss), reason: key);
      expect(lemma.isCitation, isTrue, reason: key);
      expect(lemmaTwinNote(repo, lemma), isEmpty, reason: key);
    }
  });

  test('each place is under the word it is, and not under the old one', () async {
    for (final (old, now, at) in parted) {
      final was = byKey(old), lemma = byKey(now);
      expect(lemma.rootId, was.rootId, reason: now);
      final found = await repo.occurrences(lemma);
      expect(found, containsAll(places(at)), reason: now);
      if (lemma.id >= 4697) expect(found, places(at), reason: now);
      for (final loc in places(at)) {
        final word = await repo.wordAt(loc);
        expect(word.lemmaId, lemma.id, reason: loc.label);
        expect(word.tags.verbForm, lemma.form, reason: loc.label);
        expect(await repo.occurrences(was), isNot(contains(loc)), reason: loc.label);
      }
      expect(was.count, greaterThan(0), reason: old);
      expect(was.otherForms, isEmpty, reason: old);
    }
  });

  test('the new verbs show their imperfect', () {
    // غَنِيَ stands only in the jussive (لَمْ يَغْنَوْا۟); its imperfect is given by hand.
    for (final (key, imperfect) in const [
      ('غَنِيَ|غني', 'يَغْنَى'),
      ('كَبِرَ|كبر', 'يَكْبَرُ'),
      ('لَبِسَ|لبس', 'يَلْبَسُ'),
      ('بَلِيَ|بلو', 'يَبْلَىٰ'),
    ]) {
      expect(byKey(key).imperfect, asStored(imperfect), reason: key);
    }
  });

  test('the plurals that went to their singular have its kind and gender', () async {
    for (final at in ['2:125:22', '22:26:16']) {
      final tags = (await repo.wordAt(places(at).single)).tags;
      expect((tags.has('ACT_PCPL'), tags.has('MP')), (true, true), reason: at);
    }
    for (final at in places('19:10:12 34:18:15 69:7:4 89:2:1')) {
      expect((await repo.wordAt(at)).tags.has('FP'), isTrue, reason: at.label);
    }
  });

  test('the word that stays means what its own places say', () {
    const expected = {
      'أَرْبَع|ربع': 'four',
      'هَوَى|هوي': 'fall, go down; incline',
      'هُود|هود': 'Hud',
      'قائِم|قوم': 'standing',
      'أَغْنَتْ|غني': 'avail; enrich',
      'ثَلاث|ثلث': 'three',
      'سَبْع|سبع': 'seven',
      'غِلّ|غلل': 'rancor',
      'حَصِرَتْ|حصر': 'be constricted, be reluctant',
      'فَرَقْ|فرق': 'parted',
      'بَعُدَتْ|بعد': 'was far',
      'شِعْر|شعر': 'poetry',
      'ثانِي|ثني': 'the second',
      'شُحّ|شحح': 'stinginess',
      'تِسْع|تسع': 'nine',
      'خَصِيم|خصم': 'an opponent',
      'حُلُم|حلم': 'a dream; puberty',
      'آنِيَة|أني': 'boiling',
      'نُصِبَتْ|نصب': 'set up, fix',
      'مَثَل|مثل': 'example',
      'أَظْهَرَ|ظهر': 'to make prevail; to reveal',
      'تَقِيّ|وقي': 'righteous',
      'حَفِيظ|حفظ': 'a guardian',
      'تَمارَ|مري': 'doubt',
      'كَبُرَ|كبر': 'is great, is hard to bear',
      'لَبَسْ|لبس': 'mix',
      'بَلَوْ|بلو': 'tests',
      'حَرام|حرم': 'sacred',
      'سُجُود|سجد': 'the prostration',
      'لَيْل|ليل': 'night',
    };
    expect(expected.keys.toSet(), {for (final (old, _, _) in parted) old});
    for (final MapEntry(:key, :value) in expected.entries) {
      expect(byKey(key).gloss, value, reason: key);
    }
  });

  test('a card of the old word saved at such a place keeps its notes and marks, '
      'and opens at a place that has the word', () async {
    for (final (old, now, at) in parted) {
      final was = byKey(old);
      for (final loc in places(at)) {
        final storage = MemoryStorage();
        final first = await UserStore.open(repo: repo, storage: storage, autosave: false);
        first.collect(was, at: loc);
        first.setNote(was, 'my note');
        first.toggleFlag(was, Flag.root);
        // Saved and read again, as at a start after the update.
        await first.flush();
        final store = await UserStore.open(repo: repo, storage: storage, autosave: false);
        final entry = store.entries.single;
        expect((entry.lemma.key, entry.note), (was.key, 'my note'), reason: loc.label);
        expect(entry.sources, [loc]);
        expect(store.markOf(was).knows(Flag.root), isTrue, reason: old);
        expect(store.entryOf(byKey(now)), isNull, reason: now);
        final card = await store.cardLocation(entry);
        expect(card, isNot(loc), reason: loc.label);
        expect((await repo.wordAt(card)).lemmaId, was.id, reason: loc.label);
        expect((await loadCardPlace(repo, store, was)).word.lemmaId, was.id);
      }
    }
  });
}
