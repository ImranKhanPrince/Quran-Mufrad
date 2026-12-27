import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';

/// What the panel calls the pieces of a word, and the mood of a verb: over the
/// whole Quran, and at the places that tool/morphology.py corrects.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late QuranRepo repo;
  final words = <Word>[];
  setUpAll(() async {
    repo = await QuranRepo.load();
    for (var s = 1; s <= 114; s++) {
      for (final ayah in (await repo.surah(s)).ayahs) {
        words.addAll(ayah.words);
      }
    }
  });

  /// "7:12:3" and so on, for lists that fail readably.
  String at(Word w) => '${w.loc.surah}:${w.loc.ayah}:${w.loc.word}';

  List<Word> places(String list) => [
        for (final place in list.trim().split(RegExp(r'\s+')))
          words.firstWhere((w) => at(w) == place),
      ];

  /// Every piece whose tags pass [test], with its label.
  Iterable<(Word, Segment, String)> pieces(bool Function(TagSet) test) sync* {
    for (final w in words) {
      for (final (i, s) in w.segments.indexed) {
        if (test(s.tags)) yield (w, s, segmentLabel(w, i));
      }
    }
  }

  test('the hamza in front of a question is a particle, مَن and ما are nouns', () {
    final hamza = pieces((t) => t.has('INTG') && t.isPrefix).toList();
    expect(hamza, hasLength(507));
    expect({for (final (_, _, label) in hamza) label}, {'question particle'});

    // مَن, ما, كَيْفَ, أَيْنَ and the like stand alone and stay nouns.
    final asking = pieces((t) => t.pos == 'N' && t.has('INTG') && !t.isPrefix).toList();
    expect(asking, isNotEmpty);
    expect({for (final (_, _, label) in asking) label}, {'noun'});
  });

  test('the كُمْ of أَرَءَيْتَكُمْ is no noun', () {
    final found = pieces((t) => t.has('ADDR') && t.isSuffix);
    expect({for (final (_, _, label) in found) label}, {'address suffix'});
    expect([for (final (w, _, _) in found.where((f) => f.$2.tags.pos == 'N')) at(w)],
        ['6:40:2', '6:47:2', '17:62:2']);
  });

  test('the nūn of emphasis is not called a lām', () {
    final nuns = pieces((t) => t.has('EMPH') && t.isSuffix).toList();
    expect(nuns, hasLength(244));
    expect({for (final (_, _, label) in nuns) label}, {'nūn of emphasis'});
    // Two are written as an alif with tanwīn: وَلَيَكُونًا, لَنَسْفَعًۢا.
    expect([for (final (w, s, _) in nuns) if (!s.form.contains('ن')) at(w)], ['12:32:17', '96:15:5']);

    final lams = pieces((t) => t.pos == 'P' && t.has('EMPH') && t.isPrefix).toList();
    expect({for (final (_, _, label) in lams) label}, {'emphatic lām'});
    expect({for (final (_, s, _) in lams) stripMarks(s.form)}, {'ل'});
  });

  test('a verb with the nūn of emphasis claims no mood', () {
    var count = 0;
    for (final w in words) {
      if (w.tags.pos != 'V' || !w.tags.has('IMPF')) continue;
      final emphatic = w.segments.any((s) => s.tags.has('EMPH') && s.tags.isSuffix);
      final mood = grammarFacts(w)[3];
      expect(mood.label, 'Mood');
      expect(mood.value == 'With the nūn of emphasis', emphatic, reason: at(w));
      if (emphatic) {
        expect(mood.arabic, 'نُون التَّوْكِيد');
        count++;
      } else {
        expect(mood.isKnown, isTrue, reason: at(w));
      }
    }
    expect(count, 244);
  });

  test('the first ending with the person of its verb is the subject', () {
    final objects = <String>[];
    for (final w in words) {
      if (w.tags.pos != 'V') continue;
      final i = w.mainSegment + 1;
      if (i >= w.segments.length) continue;
      final ending = w.segments[i].tags;
      if (!ending.has('PRON') || !ending.isSuffix) continue;
      final verb = Pgn.of(w.tags)!, pgn = Pgn.of(ending)!;
      if (verb.person != pgn.person || verb.number != pgn.number) continue;
      // هُوَ and هِيَ have no ending of their own: the pronoun is the object.
      if (verb.person == 3 && verb.number == 'S') continue;
      if (!segmentLabel(w, i).startsWith('subject pronoun')) objects.add(at(w));
    }
    // أَرَىٰنِىٓ, "I see myself", twice.
    expect(objects, ['12:36:8', '12:36:14']);

    for (final w in places('3:143:10 59:9:2 28:23:19 66:10:16')) {
      expect(segmentLabel(w, w.mainSegment + 1), startsWith('subject pronoun'), reason: at(w));
    }
    // رَأَيْتُمُوهُ: "you" saw "him".
    final seen = places('3:143:10').single;
    expect(segmentLabel(seen, seen.segments.length - 1), 'object pronoun · 3rd masc. sing.');
  });

  String kindOf(String place, String letters) {
    final w = places(place).single;
    for (final (i, s) in w.segments.indexed) {
      if (stripMarks(s.form) == letters) return segmentLabel(w, i);
    }
    fail('$place ${w.text} has no $letters');
  }

  test('لا with a command not to is a prohibition, and only there', () {
    for (final place in [
      '31:13:8', '9:40:19', '2:282:15', '17:37:1', '20:117:8', // the last with a nūn
      '2:233:22', '2:282:111', // لَا تُضَآرَّ
    ]) {
      expect(kindOf(place, 'لا'), 'prohibition particle', reason: place);
    }
    for (final place in [
      '2:272:27', '2:279:16', '20:97:9', '57:23:6', //
      '6:25:18', '35:14:3', '7:193:5', // "if you call them they do not hear"
    ]) {
      expect(kindOf(place, 'لا'), 'negative particle', reason: place);
    }
    expect(grammarFacts(places('31:13:8').single).single.value, 'Prohibition particle');

    // Every one of them has a jussive, or the nūn, in what follows. Not in 49:11,
    // وَلَا نِسَآءٌ مِّن نِّسَآءٍ, where the verb is the one said before.
    var before = <String>[];
    for (final w in words) {
      for (final s in w.segments) {
        if (s.tags.pos == 'V') {
          if (before.isNotEmpty) {
            expect(s.tags.value('MOOD'), isIn(['JUS', 'EMPH']), reason: '${before.first} ${at(w)}');
          }
          before = [];
        } else if (s.tags.has('PRO') && at(w) != '49:11:14') {
          before = [at(w)];
        }
      }
    }
  });

  test('other particles are what they do at their place', () {
    expect(kindOf('22:29:2', 'ل'), 'lām of command');
    expect(kindOf('17:39:14', 'ف'), 'particle of cause');
    expect(kindOf('7:102:6', 'إن'), 'particle of certainty');
    expect({for (final (_, _, label) in pieces((t) => t.has('IMPV') && t.pos == 'P')) label},
        {'lām of command'});
    // No piece is only "particle".
    expect([for (final (w, _, label) in pieces((t) => t.pos == 'P')) if (label == 'particle') at(w)],
        isEmpty);
  });

  test('no noun has a case that its ending rules out', () {
    final signs = RegExp('[\u06D6-\u06ED\u0640\u0653]');
    var duals = 0;
    for (final w in words) {
      final tags = w.tags;
      if (tags.pos != 'N' || tags.has('PRON')) continue;
      final form = w.main.form.replaceAll(signs, '');
      final status = grammarFacts(w).first.value;
      if (Pgn.of(tags)?.number == 'D' && (tags.has('NOM') || tags.has('ACC') || tags.has('GEN'))) {
        duals++;
        // ـَانِ or ـَا against ـَيْنِ or ـَىْ.
        expect(tags.has('NOM'), RegExp('[\u0627\u0670](نِ)?\$').hasMatch(form), reason: at(w));
      }
      if (form.endsWith('\u064C')) expect(status, startsWith('Nominative'), reason: at(w));
      if (form.endsWith('\u064D') && tags.has('NOM')) {
        // قَاضٍ, آتٍ, and أَيْدٍ of 7:195: the tanwīn stands for the missing ya.
        expect(tags.has('ACT_PCPL') || at(w) == '7:195:7', isTrue, reason: at(w));
      }
    }
    expect(duals, greaterThan(200));
  });

  test('the case of the nouns that the corpus has wrong', () {
    for (final (status, list) in const [
      (
        'Genitive',
        '9:2:9 10:37:14 11:24:2 18:33:2 21:28:4 34:12:16 49:1:7 55:17:2 26:198:5 '
            '23:50:9 80:18:2 12:36:17 13:8:6 10:21:7 58:13:5'
      ),
      (
        'Accusative',
        '11:40:12 12:100:2 18:32:7 25:53:4 28:15:10 35:1:9 40:11:4 10:2:3 14:35:10 '
            '27:60:13 69:25:10 12:43:14 '
            // Called: "my Lord", "O my people", "O our father".
            '12:101:1 11:28:2 12:97:2 36:60:4 33:30:1 39:53:2'
      ),
      ('Nominative', '4:8:7 9:67:2 18:46:6 38:31:5 55:12:4 57:13:4 49:9:2 7:160:18 9:10:10 46:32:14'),
    ]) {
      for (final w in places(list)) {
        expect(grammarFacts(w).first.value, startsWith(status), reason: at(w));
      }
    }
    // One word, one case, wherever he calls on his Lord.
    final lord = [for (final w in words) if (RegExp('^رَ?ّ?بِّ\$').hasMatch(w.text)) w];
    for (final w in lord) {
      if (w.segments.length == 2 && w.segments.last.form.isEmpty) {
        expect(w.tags.has('ACC'), isTrue, reason: at(w));
      }
    }
  });

  test('the case of the nouns whose ending leaves it open, by the sentence', () {
    for (final (status, list) in const [
      // إِنَّ ٱبْنِى, خَلَقَ ٱلسَّمَـٰوَٰتِ, فَإِنَّ جَهَنَّمَ, ءَاتَيْنَا مُوسَى ٱلْكِتَـٰبَ, أَبَآ أَحَدٍ.
      ('Accusative', '11:45:7 14:19:6 13:29:4 17:63:7 27:15:3 11:110:3 21:60:3 33:40:4 38:30:3'),
      // نَبَإِ مُوسَىٰ وَفِرْعَوْنَ, سُبْحَانَ رَبِّى, ءَالِ فِرْعَوْنَ, أَىُّ ٱلْحِزْبَيْنِ.
      ('Genitive', '28:3:5 28:3:6 17:93:21 40:28:6 37:114:5 18:12:5 53:7:3 8:67:14'),
      // وَلِكُلِّ قَوْمٍ هَادٍ, مَا عِندَ ٱللَّهِ بَاقٍ, جَآءَهُمُ ٱلْهُدَىٰ, وَجَنَى ٱلْجَنَّتَيْنِ.
      ('Nominative', '13:7:15 16:96:7 57:26:11 13:32:13 17:94:8 55:54:7 47:12:21 45:11:2'),
    ]) {
      for (final w in places(list)) {
        expect(grammarFacts(w).first.value, startsWith(status), reason: at(w));
      }
    }
    // An adjective, a noun joined by وَ and a noun after a verb, by the rules of
    // tool/case_checks.py.
    for (final (status, list) in const [
      // عَمِلُوا۟ ٱلسَّيِّـَٔاتِ, يُذْهِبْنَ ٱلسَّيِّـَٔاتِ, وَلِتَبْلُغُوٓا۟ أَجَلًۭا مُّسَمًّۭى, وَزَكَرِيَّآ إِذْ نَادَىٰ.
      (
        'Accusative',
        '11:78:9 11:114:11 16:45:4 28:84:14 29:7:7 47:2:16 48:5:13 43:32:16 40:67:28 35:42:9 '
            '25:70:11 26:51:7 29:12:9 40:45:3 42:45:19 21:89:1 37:105:3'
      ),
      // وَلَوْلَآ أَجَلٌۭ مُّسَمًّۭى.
      ('Nominative', '29:53:5'),
      // بِٱلْعُرْوَةِ ٱلْوُثْقَىٰ, بِثَمَنٍۭ بَخْسٍۢ دَرَٰهِمَ, أُو۟لِىٓ أَجْنِحَةٍۢ مَّثْنَىٰ وَثُلَـٰثَ.
      (
        'Genitive',
        '31:22:11 10:10:9 3:87:9 12:20:4 12:46:15 34:13:7 35:1:12 35:1:13 37:46:1 56:18:2 58:7:30'
      ),
    ]) {
      for (final w in places(list)) {
        expect(grammarFacts(w).first.value, startsWith(status), reason: at(w));
      }
    }
    // A kasra that is no genitive: the word has lost a ya, its own or the one of "my".
    for (final (status, list) in const [
      // وَإِلَيْهِ مَـَٔابِ, فَحَقَّ وَعِيدِ, ٱلْعَـٰكِفُ فِيهِ وَٱلْبَادِ, إِنَّ ذَٰلِكَ لَمُحْىِ, هُوَ صَالِ, وَمِنْ ءَايَـٰتِهِ ٱلْجَوَارِ.
      ('Nominative', '13:36:25 50:14:9 22:25:16 30:50:13 41:39:16 37:163:4 42:32:3 55:24:2'),
      // أَنزَلَ ٱلْكِتَـٰبَ بِٱلْحَقِّ وَٱلْمِيزَانَ, whose fatha shows it.
      ('Accusative', '42:17:6 57:25:8'),
    ]) {
      for (final w in places(list)) {
        expect(grammarFacts(w).first.value, startsWith(status), reason: at(w));
      }
    }
    // The same words have the same case at all their places.
    var heavens = 0, deeds = 0;
    for (var i = 1; i < words.length; i++) {
      final (w, before) = (words[i], words[i - 1]);
      if (w.loc.ayah != before.loc.ayah || w.loc.surah != before.loc.surah) continue;
      final (text, governor) = (stripMarks(w.text), stripMarks(before.text));
      // خَلَقَ ٱلسَّمَـٰوَٰتِ, not فِى خَلْقِ ٱلسَّمَـٰوَٰتِ.
      final heaven = text.startsWith('ٱلسم') && governor == 'خلق' && before.tags.pos == 'V';
      final deed = text.startsWith('ٱلصلح') && governor == 'وعملوا';
      if (heaven) heavens++;
      if (deed) deeds++;
      if (heaven || deed) expect(w.tags.has('ACC'), isTrue, reason: at(w));
    }
    expect((heavens, deeds), (23, 53));
  });

  test('the second half of a number from eleven to nineteen has no case', () {
    // ٱثْنَتَا عَشْرَةَ, ٱثْنَىْ عَشَرَ, أَحَدَ عَشَرَ and تِسْعَةَ عَشَرَ: the second half is built.
    final second = places('2:60:12 5:12:10 7:160:3 7:160:19 9:36:7 12:4:9 74:30:3');
    for (final w in second) {
      expect(['NOM', 'ACC', 'GEN'].where(w.tags.has), isEmpty, reason: at(w));
      // So the panel says nothing of one.
      expect(grammarFacts(w).first.isKnown, isFalse, reason: at(w));
    }
    // The first half has the case of its place.
    for (final (tag, list) in const [
      ('NOM', '2:60:11 7:160:18 9:36:6 74:30:2'),
      ('ACC', '5:12:9 7:160:2 12:4:8'),
    ]) {
      for (final w in places(list)) {
        expect(w.tags.has(tag), isTrue, reason: at(w));
      }
    }
  });

  test('"my" is a piece of the word also where its ya is not written', () {
    // مَـَٔابِ, وَعِيدِ, وَنُذُرِ, like مَتَابِ, which the corpus has right.
    for (final w in places(
      '13:30:28 13:36:25 50:14:9 50:45:13 54:16:4 54:18:6 54:21:4 54:30:4 54:37:9 54:39:3',
    )) {
      final last = w.segments.length - 1;
      expect(segmentLabel(w, last), 'possessive pronoun · 1st sing.', reason: at(w));
    }
  });

  test('the number and the gender of the nouns that the corpus has wrong', () {
    String fact(Word w, String label) =>
        grammarFacts(w).firstWhere((f) => f.label == label).value;
    for (final (number, list) in const [
      // بَعْضِ ٱلْأَعْجَمِينَ, وَٱلْبُدْنَ, ءَاثَـٰرِ, بِرَآدِّى رِزْقِهِمْ, شَتَّىٰ, أَهْلِيهِمْ, بِرِسَـٰلَـٰتِى.
      (
        'Plural',
        '26:198:5 22:36:1 30:50:3 16:71:11 20:53:19 59:14:18 92:4:3 42:45:19 48:11:8 48:12:9 '
            '66:6:6 7:144:7 5:6:12 33:26:8 69:44:5 75:15:3 75:26:4 6:94:3 34:46:9'
      ),
      // ذَا ٱلْأَيْدِ, "strength"; وَجَنَّتُ نَعِيمٍ.
      ('Singular', '38:17:9 51:47:3 56:89:3'),
      ('Dual', '20:12:5 27:44:11 24:45:16'),
    ]) {
      for (final w in places(list)) {
        expect(fact(w, 'Number'), number, reason: at(w));
      }
    }
    // A word has one gender, wherever it stands.
    for (final (gender, keys) in const [
      ('Masculine', ['نَبات|نبت', 'وِزْر|وزر', 'أَيْيد|أيد']),
      (
        'Feminine',
        [
          'دَعْوَى|دعو', 'نَجْوَى|نجو', 'تَقْوَى|وقي', 'طُوبَى|طيب', 'شُورَى|شور', 'سُوٓأَى|سوأ', //
          'طَغْوَى|طغي', 'سُقْيا|سقي', 'عَصا|عصو', 'حَرْب|حرب', 'قَدَم|قدم', 'ساق|سوق', 'عِير|عير',
          'إِبِل|أبل', 'نَحْل|نحل', 'كَأْس|كأس', 'رِجْل|رجل', 'نَعْلَي|نعل',
        ]
      ),
    ]) {
      for (final key in keys) {
        final id = repo.lemmaByKey(key)!.id;
        for (final w in words.where((w) => w.lemmaId == id)) {
          expect(fact(w, 'Gender'), gender, reason: '$key ${at(w)}');
        }
      }
    }
  });

  test('رُبَمَا is a preposition and has no case', () {
    final w = places('15:2:1').single;
    expect([segmentLabel(w, 0), segmentLabel(w, 1)], ['preposition', 'preventive mā']);
    expect(grammarFacts(w).single.value, 'Preposition');
    expect(repo.lemmaByKey('رُب|')!.pos, 'P');
  });

  test('وَأَقْنَىٰ is a verb', () {
    final w = places('53:48:4').single;
    expect((w.tags.pos, w.tags.has('PERF'), w.tags.has('VF:4')), ('V', true, true));
    final lemma = repo.lemmas[w.lemmaId];
    expect((lemma.key, lemma.pos, lemma.form), ('أَقْنَى|قني', 'V', 4));
  });

  test('two words that the corpus cuts in the wrong place', () {
    // "My record": the last letter is not "his".
    final record = places('69:25:10').single;
    expect(record.segments.map((s) => s.form), places('69:19:9').single.segments.map((s) => s.form));
    expect(segmentLabel(record, 1), 'possessive pronoun · 1st sing.');
    // "O two companions of the prison": a dual, without "my".
    for (final w in places('12:39:1 12:41:1')) {
      expect(w.segments.map((s) => s.form), ['يَٰ', 'صَٰحِبَىِ']);
      expect([for (final f in grammarFacts(w).take(2)) f.value], ['Accusative · naṣb', 'Dual']);
    }
  });

  test('مَن and ما are relative only where they are', () {
    for (final (place, tag) in [
      ('24:52:1', 'COND'), // وَمَن يُطِعِ ٱللَّهَ
      ('35:2:1', 'COND'), // مَّا يَفْتَحِ ٱللَّهُ
      ('10:31:2', 'INTG'), // قُلْ مَن يَرْزُقُكُم
      ('15:57:2', 'INTG'), // قَالَ فَمَا خَطْبُكُمْ
      ('40:16:10', 'INTG'), // لِّمَنِ ٱلْمُلْكُ ٱلْيَوْمَ
    ]) {
      final word = places(place).single;
      expect((word.tags.pos, word.tags.has(tag), word.tags.has('REL')), ('N', true, false),
          reason: place);
    }
    for (final place in ['57:4:31', '9:124:2', '41:20:3']) {
      expect(kindOf(place, 'ما'), 'supplemental particle', reason: place);
    }
  });

  /// The meaning of every piece of the word at [place].
  List<String> meanings(String place) {
    final w = places(place).single;
    return [for (var i = 0; i < w.segments.length; i++) segmentMeaning(w, i)];
  }

  test('an attached particle says what it means', () {
    for (final (place, expected) in [
      ('1:1:1', ['with, by, in', '']), // بِسْمِ
      ('1:2:2', ['for, to', '']), // لِلَّهِ
      ('2:17:2', ['like, as', '']), // كَمَثَلِ
      ('36:2:1', ['by', 'the', '']), // وَٱلْقُرْءَانِ, an oath
      ('12:73:2', ['by', '']), // تَٱللَّهِ
      ('1:5:3', ['and', '']), // وَإِيَّاكَ
      ('2:22:12', ['and, then', '']), // فَأَخْرَجَ
      ('2:10:4', ['then, so', '', '']), // فَزَادَهُمُ
      ('2:8:9', ['while', '']), // وَمَا
      ('10:71:22', ['with', '', '']), // وَشُرَكَآءَكُمْ
      ('2:23:9', ['then', '', '']), // فَأْتُوا۟
      ('2:35:16', ['so', '', '']), // فَتَكُونَا
      ('2:20:17', ['surely', '']), // لَذَهَبَ
      ('2:76:18', ['so that, to', '', '', '']), // لِيُحَآجُّوكُم
      ('2:185:17', ['then', 'let', '', '']), // فَلْيَصُمْهُ
      ('2:142:1', ['will', '']), // سَيَقُولُ
      ('2:21:1', ['O', '', '']), // يَـٰٓأَيُّهَا
      ('3:26:2', ['', 'O']), // ٱللَّهُمَّ
      ('2:6:6', ['whether', '', '', '']), // ءَأَنذَرْتَهُمْ
      ('2:4:10', ['and', 'with, by, in', 'the', '']), // وَبِٱلْـَٔاخِرَةِ
      ('2:2:7', ['for, to', 'the', '']), // لِّلْمُتَّقِينَ
      ('2:150:15', ['so that, to', '', 'not']), // لِئَلَّا
      ('2:229:19', ['', 'not']), // أَلَّا
      ('6:151:8', ['', 'do not']), // أَلَّا
      ('18:48:13', ['', 'will not']), // أَلَّن
      ('72:16:1', ['and', '', 'if']), // وَأَلَّوِ
    ]) {
      expect(meanings(place), expected, reason: place);
    }
  });

  test('a piece with no certain meaning has none', () {
    for (final (place, expected) in [
      ('2:2:1', ['', '', '']), // ذَٰلِكَ: distance lām, address suffix
      ('2:44:9', ['', '', '']), // أَفَلَا: hamza, supplemental fā, لَا itself
      ('2:11:9', ['', '']), // إِنَّمَا: preventive mā
      ('38:70:5', ['', '']), // أَنَّمَآ: the corpus says "not", it is preventive mā
      ('7:12:4', ['', '']), // أَلَّا تَسْجُدَ: the لا only adds stress
      ('20:93:1', ['', '']), // أَلَّا تَتَّبِعَنِ
      ('2:221:11', ['', '']), // وَلَوْ: "even if", not "while if"
      ('4:46:11', ['', '']), // وَٱسْمَعْ: no "while" before a command
      ('3:142:12', ['', '']), // وَيَعْلَمَ: no "with" before a verb
      ('28:82:7', ['', '']), // وَيْكَأَنَّ
      ('4:78:1', ['', '']), // أَيْنَمَا
    ]) {
      expect(meanings(place), expected, reason: place);
    }
    // The nūn of emphasis and hā of attention, wherever they stand.
    for (final w in words) {
      for (final (i, s) in w.segments.indexed) {
        if (s.tags.has('ATT') || (s.tags.has('EMPH') && s.tags.isSuffix)) {
          expect(segmentMeaning(w, i), '', reason: at(w));
        }
      }
    }
  });

  test('the extra بِ only adds stress; the one that has a meaning keeps it', () {
    String ba(String place) {
      final w = places(place).single;
      final i = w.segments.indexWhere((s) => '${s.tags}' == 'P|P|PREF' && stripMarks(s.form) == 'ب');
      return segmentMeaning(w, i);
    }

    // After مَا and لَيْسَ, after كَفَىٰ and يَكْفِ, and joined to one such (69:42).
    for (final place in [
      '2:8:11', '2:74:35', '2:267:20', '4:6:36', '5:43:15', '7:172:14', '12:103:6', '16:71:11', //
      '36:81:6', '41:53:14', '69:41:3', '69:42:2', '88:22:3', '95:8:3',
    ]) {
      expect(ba(place), 'only for stress', reason: place);
    }
    // After the same words, with its meaning: إِلَّا بِٱللَّهِ, إِلَّا بِإِذْنِ ٱللَّهِ, بِنِعْمَتِ رَبِّكَ,
    // بِتَأْوِيلِ ٱلْأَحْلَـٰمِ, أَعْلَمَ بِٱلشَّـٰكِرِينَ, خَبِيرًا بِذُنُوبِ, مَا بِصَاحِبِهِم.
    for (final place in [
      '1:1:1', '11:88:31', '2:102:50', '52:29:4', '12:44:6', '6:53:15', '17:17:10', '7:184:4', //
    ]) {
      expect(ba(place), 'with, by, in', reason: place);
    }
    // Where readers differ it says what it said.
    for (final place in ['2:195:7', '22:25:20', '4:123:2']) {
      expect(ba(place), 'with, by, in', reason: place);
    }
    // Where the بِ is the word's main piece there is no bracket: وَكَفَىٰ بِهِۦ, أَسْمِعْ بِهِمْ.
    for (final place in ['4:50:8', '19:38:2']) {
      expect(ba(place), '', reason: place);
    }
    // Every place of the table is a word with such a بِ.
    var stressing = 0;
    for (final w in words) {
      for (final (i, _) in w.segments.indexed) {
        if (segmentMeaning(w, i) == 'only for stress') stressing++;
      }
    }
    expect(stressing, 133);
  });

  test('a وَ that only joins or begins a sentence is not "while"', () {
    for (final place in ['4:103:8', '4:173:18', '5:13:12', '5:72:28']) {
      expect(kindOf(place, 'و'), 'conjunction', reason: place);
      expect(meanings(place).first, 'and', reason: place);
    }
    for (final place in ['4:21:1', '4:97:26', '4:151:5']) {
      expect(meanings(place).first, 'and', reason: place);
    }
    // The وَ of وَقَدْ in the same ayah is the one that says "while".
    expect(meanings('4:21:3').first, 'while');
  });

  test('the main piece has no meaning of its own, and the others are particles', () {
    var withMeaning = 0;
    for (final w in words) {
      // Its meaning is the answer the user may be guessing.
      expect(segmentMeaning(w, w.mainSegment), '', reason: at(w));
      for (final (i, s) in w.segments.indexed) {
        final meaning = segmentMeaning(w, i);
        if (meaning.isEmpty) continue;
        withMeaning++;
        expect(s.tags.pos, 'P', reason: at(w));
        expect(meaning.split(', ').length, lessThanOrEqualTo(3));
        expect(meaning == 'O' || meaning == meaning.toLowerCase(), isTrue, reason: meaning);
      }
      // Every attached article, preposition and conjunction says something.
      for (final (i, s) in w.segments.indexed) {
        if (i == w.mainSegment) continue;
        if (const {'P|DET|PREF', 'P|P|PREF', 'P|CONJ|PREF'}.contains('${s.tags}')) {
          expect(segmentMeaning(w, i), isNotEmpty, reason: at(w));
        }
      }
    }
    expect(withMeaning, greaterThan(20000));
  });
}
