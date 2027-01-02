/// Turns corpus grammar tags into words a learner reads.
///
/// Nothing here touches Flutter widgets; it is plain data for the UI.
library;

import 'models.dart';
import 'quran_repo.dart';

/// Which fact a [GrammarFact] is, whatever its label says.
enum GrammarKey { status, number, gender, type, tense, person, voice, mood, kind }

/// One labelled fact, e.g. label "Status", value "Genitive · jarr", arabic
/// "مَجْرُور".
///
/// The value is kept in its parts, [main], [further] and [bracket], and put
/// together in [value] only, so that nothing has to take a shown text apart.
class GrammarFact {
  const GrammarFact(
    this.key,
    this.label,
    this.main, {
    this.further = const [],
    this.bracket = '',
    this.bracketIsArticle = false,
    this.arabic = '',
  }) : isUnknown = false;

  /// A fact the corpus says nothing about.
  const GrammarFact.unknown(this.key, this.label)
      : main = '',
        further = const [],
        bracket = '',
        bracketIsArticle = false,
        arabic = '',
        isUnknown = true;

  final GrammarKey key;
  final String label;

  /// "Genitive"; empty when [isUnknown].
  final String main;

  /// What follows [main], e.g. the Arabic term in Latin letters.
  final List<String> further;

  /// What follows in brackets, without them; or empty.
  final String bracket;

  /// Whether [bracket] is the article itself, ال.
  final bool bracketIsArticle;

  /// The corpus does not say.
  final bool isUnknown;

  /// The Arabic grammar term, or empty.
  final String arabic;

  /// The whole value: "Genitive · jarr", "Definite (ال)", or "—" when the
  /// corpus does not say.
  String get value => isUnknown ? '—' : _bracketed([main, ...further].join(' · '), bracket);

  bool get isKnown => !isUnknown;
}

String _bracketed(String name, String bracket) =>
    bracket.isEmpty ? name : '$name ($bracket)';

/// Person, gender and number decoded from a tag such as `3MP`, `MS`, `F`.
class Pgn {
  const Pgn({this.person = 0, this.gender = '', this.number = ''});

  /// 1, 2, 3, or 0 when absent.
  final int person;

  /// `M`, `F` or empty.
  final String gender;

  /// `S`, `D`, `P` or empty.
  final String number;

  static final _re = RegExp(r'^([123])?([MF])?([SDP])?$');

  /// Finds the person/gender/number tag in [tags], if any.
  static Pgn? of(TagSet tags) {
    for (final t in tags.tags.skip(1)) {
      if (t.isEmpty || (t == 'P' && tags.pos == 'P')) continue;
      final m = _re.firstMatch(t);
      if (m == null) continue;
      return Pgn(
        person: int.tryParse(m.group(1) ?? '') ?? 0,
        gender: m.group(2) ?? '',
        number: m.group(3) ?? '',
      );
    }
    return null;
  }

  /// "3rd person masculine plural"
  String get long => [
        if (person > 0) '${const ['', '1st', '2nd', '3rd'][person]} person',
        if (gender == 'M') 'masculine' else if (gender == 'F') 'feminine',
        if (number == 'S') 'singular' else if (number == 'D') 'dual' else if (number == 'P') 'plural',
      ].join(' ');

  /// "3rd masc. plural"
  String get compact => [
        if (person > 0) const ['', '1st', '2nd', '3rd'][person],
        if (gender == 'M') 'masc.' else if (gender == 'F') 'fem.',
        if (number == 'S') 'singular' else if (number == 'D') 'dual' else if (number == 'P') 'plural',
      ].join(' ');

  /// "3rd masc. pl."
  String get short => [
        if (person > 0) const ['', '1st', '2nd', '3rd'][person],
        if (gender == 'M') 'masc.' else if (gender == 'F') 'fem.',
        if (number == 'S') 'sing.' else if (number == 'D') 'dual' else if (number == 'P') 'pl.',
      ].join(' ');
}

/// The one particle whose name has a remark in brackets.
const _accusativeParticle = 'accusative particle';
const _innaAndSisters = 'inna and its sisters';

const _particleLabels = <String, String>{
  'P': 'preposition',
  'CONJ': 'conjunction',
  'DET': 'definite article',
  'NEG': 'negative particle',
  'EMPH': 'emphatic lām',
  'COND': 'conditional particle',
  'INTG': 'question particle',
  'ADDR': 'address suffix',
  'SUB': 'subordinating particle',
  'RES': 'restriction particle',
  'DIST': 'distance lām',
  'ATT': 'attention particle',
  'CERT': 'particle of certainty',
  'VOC': 'vocative particle',
  'RSLT': 'result particle',
  'PRO': 'prohibition particle',
  'PRP': 'lām of purpose',
  'IMPV': 'lām of command',
  'CIRC': 'circumstantial wāw',
  'SUP': 'supplemental particle',
  'PREV': 'preventive mā',
  'FUT': 'future particle',
  'RET': 'retraction particle',
  'EXP': 'exceptive particle',
  'CAUS': 'particle of cause',
  'EXL': 'explanation particle',
  'AMD': 'amendment particle',
  'ANS': 'answer particle',
  'INC': 'inceptive particle',
  'INT': 'particle of interpretation',
  'EXH': 'exhortation particle',
  'SUR': 'surprise particle',
  'AVR': 'aversion particle',
  'INL': 'disconnected letters',
  'EQ': 'equalization particle',
  'COM': 'comitative wāw',
  'REM': 'resumption particle',
  'ACC': '$_accusativeParticle ($_innaAndSisters)',
};

/// The other piece with the tag EMPH: the نّ at the end of a verb, also written
/// as an alif with tanwīn.
const _nunOfEmphasis = 'nūn of emphasis';

const _nounKindLabels = <String, String>{
  'ACT_PCPL': 'active participle',
  'PASS_PCPL': 'passive participle',
  'VN': 'verbal noun',
  'PN': 'proper noun',
  'PRON': 'pronoun',
  'DEM': 'demonstrative',
  'REL': 'relative pronoun',
  'T': 'time adverb',
  'LOC': 'location adverb',
  'NV': 'verb-like noun',
  'INL': 'disconnected letters',
};

const _nounKindArabic = <String, String>{
  'ACT_PCPL': 'اِسْم فَاعِل',
  'PASS_PCPL': 'اِسْم مَفْعُول',
  'VN': 'مَصْدَر',
  'PN': 'عَلَم',
  'PRON': 'ضَمِير',
  'DEM': 'اِسْم إِشَارَة',
  'REL': 'اِسْم مَوْصُول',
  'T': 'ظَرْف زَمَان',
  'LOC': 'ظَرْف مَكَان',
  'NV': 'اِسْم فِعْل',
};

/// What kind of word [tags] describes, in learner's terms.
///
/// For a verb "verb"; for a noun "noun", "active participle", "verbal noun",
/// …; for a particle its function ("preposition", "negative particle", …).
String kindLabel(TagSet tags) {
  switch (tags.pos) {
    case 'V':
      return 'verb';
    case 'N':
      // Two pieces that the corpus files with the nouns: the hamza in front of a
      // question, أَفَلَا, and the كُمْ of أَرَءَيْتَكُمْ. Not مَن and ما, which are nouns.
      if (tags.isPrefix && tags.has('INTG')) return _particleLabels['INTG']!;
      if (tags.isSuffix && tags.has('ADDR')) return _particleLabels['ADDR']!;
      for (final e in _nounKindLabels.entries) {
        if (tags.has(e.key)) return e.value;
      }
      return tags.has('ADJ') ? 'adjective' : 'noun';
    default:
      final (:name, :bracket) = _particleName(tags);
      return _bracketed(name, bracket);
  }
}

/// The name of the particle [tags] describes, and what stands in brackets
/// after it.
({String name, String bracket}) _particleName(TagSet tags) {
  if (tags.isSuffix && tags.has('EMPH')) return (name: _nunOfEmphasis, bracket: '');
  for (final t in tags.tags.skip(1)) {
    if (t == 'ACC') return (name: _accusativeParticle, bracket: _innaAndSisters);
    final l = _particleLabels[t];
    if (l != null) return (name: l, bracket: '');
  }
  return (name: 'particle', bracket: '');
}

/// The three-way class the user's notebook uses: "Ism", "Fi'l" or "Harf".
String wordClass(TagSet tags) =>
    switch (tags.pos) { 'V' => 'Fiʿl', 'N' => 'Ism', _ => 'Ḥarf' };

/// Arabic for [wordClass].
String wordClassArabic(TagSet tags) =>
    switch (tags.pos) { 'V' => 'فِعْل', 'N' => 'اِسْم', _ => 'حَرْف' };

/// Kind of a dictionary word, e.g. "verb", "active participle", "noun".
String lemmaKindLabel(Lemma lemma) {
  if (lemma.pos == 'V') return 'verb';
  if (lemma.pos == 'N') return _nounKindLabels[lemma.kind] ?? 'noun';
  return _particleLabels[lemma.kind] ?? 'particle';
}

/// Arabic grammar term for the kind of [lemma], or empty.
String lemmaKindArabic(Lemma lemma) {
  if (lemma.pos == 'V') return 'فِعْل';
  if (lemma.pos == 'N') return _nounKindArabic[lemma.kind] ?? 'اِسْم';
  return 'حَرْف';
}

/// What [Lemma.text] is: "Dictionary word", or for the few verbs that have no
/// certain dictionary form the name of the form shown, e.g. "Imperfect".
String lemmaTextLabel(Lemma lemma) => switch (lemma.textTags) {
      '' => 'Dictionary word',
      'IMPF' => 'Imperfect',
      'IMPF|PASS' => 'Passive imperfect',
      'PERF|PASS' => 'Passive perfect',
      'IMPV' => 'Command',
      _ => 'Form in the Quran',
    };

/// What is unusual about the entry of a word, or empty.
///
/// The corpus files a few verbs together with another of their root; then some
/// places belong to another family than [Lemma.form]: "4 places are family I".
/// Under three verbs it files a noun as well: "2 places are nouns".
/// It also files one word under two entries (أَمانَت beside أَمانَة). The build makes
/// those one (tool/twins.py), so "listed twice" and "also under family IV", for
/// two entries of a root that look the same, are said of no word of the data as
/// it is; they would be if a rebuild brought such a pair back. Where both this
/// and the above are true, the first is said.
String lemmaTwinNote(QuranRepo repo, Lemma lemma) {
  final others = lemmaOtherFamilies(lemma);
  if (others.isNotEmpty) return others;
  final root = repo.rootOf(lemma);
  if (root == null) return '';
  String looks(Lemma l) => l.text.replaceFirst(RegExp('\u0650ي\$'), 'ي');
  for (final l in repo.lemmasOfRoot(root)) {
    if (l.id == lemma.id || l.isVerb != lemma.isVerb || looks(l) != looks(lemma)) continue;
    if (!lemma.isVerb) return 'listed twice';
    final family = familyInfo(l.form);
    return l.form == lemma.form || family == null
        ? 'listed twice'
        : 'also under family ${family.roman}';
  }
  return '';
}

/// "4 places are family I": the places of [lemma] that belong to another verb
/// of its root, or "2 places are nouns"; empty for most words. See
/// [Lemma.otherForms].
String lemmaOtherFamilies(Lemma lemma) => [
      for (final MapEntry(key: form, value: places) in lemma.otherForms.entries)
        switch ((familyInfo(form), places.length)) {
          (null, 1) => '1 place is a noun',
          (null, final n) => '$n places are nouns',
          (final family?, 1) => '1 place is family ${family.roman}',
          (final family?, final n) => '$n places are family ${family.roman}',
        },
    ].join(', ');

/// What stands in place of a family for a word that has none.
const String noFamily = 'No verb family';

/// The subject endings of a verb, without vowels: also تمو, which تم becomes before
/// another pronoun (رَأَيْتُمُوهُ), تا of two women, and the ءو of تَبَوَّءُو.
const _subjectForms = {
  'ت', 'نا', 'وا', 'و', 'ون', 'ا', 'ان', 'ن', 'تم', 'تن', 'تما', 'ين', 'ي', 'ى', //
  'تمو', 'تا', 'ءو',
};

final _marks = RegExp('[\u064B-\u065F\u0670\u06D6-\u06ED\u0640\u08D3-\u08FF]');

/// [text] without vowel marks, Quranic annotation signs or tatweel.
String stripMarks(String text) => text.replaceAll(_marks, '');

/// A short label for segment [index] of [word], e.g. "conjunction",
/// "verb · imperfect", "subject pronoun · 3rd masc. pl.".
String segmentLabel(Word word, int index) => segmentLabelParts(word, index).join(' · ');

/// The parts of [segmentLabel]: what the piece is, and after it what is said
/// further, e.g. `['verb', 'imperfect']`. Never empty.
List<String> segmentLabelParts(Word word, int index) {
  final seg = word.segments[index];
  final tags = seg.tags;

  if (tags.has('PRON') && tags.isSuffix) {
    final pgn = Pgn.of(tags);
    final who = [if (pgn != null) pgn.short];
    // What it attaches to: the nearest earlier piece that is not a suffix.
    var host = index - 1;
    while (host > 0 && word.segments[host].tags.isSuffix) {
      host--;
    }
    final hostTags = host >= 0 ? word.segments[host].tags : null;
    if (hostTags == null) return ['pronoun', ...who];
    if (hostTags.pos == 'V') {
      final verbPgn = Pgn.of(hostTags);
      final firstSuffix = index == host + 1;
      final samePerson = verbPgn != null &&
          pgn != null &&
          verbPgn.person == pgn.person &&
          verbPgn.number == pgn.number &&
          (verbPgn.gender == pgn.gender || pgn.gender.isEmpty || verbPgn.gender.isEmpty);
      final thirdSingular =
          verbPgn != null && verbPgn.person == 3 && verbPgn.number == 'S';
      final isSubject = firstSuffix &&
          samePerson &&
          !thirdSingular &&
          _subjectForms.contains(stripMarks(seg.form));
      return ['${isSubject ? 'subject' : 'object'} pronoun', ...who];
    }
    if (hostTags.pos == 'N') return ['possessive pronoun', ...who];
    return ['pronoun', ...who];
  }

  if (tags.pos == 'V') {
    final tense = tags.has('PERF')
        ? 'perfect'
        : tags.has('IMPF')
            ? 'imperfect'
            : tags.has('IMPV')
                ? 'imperative'
                : '';
    return ['verb', if (tense.isNotEmpty) tense];
  }
  return [kindLabel(tags)];
}

/// The short English meaning of the particles written joined to a word, by tag
/// and letters without vowels. A pair that is not here has none: no short
/// English word is certain for it (the hamza of a question, the address suffix,
/// the lām of distance, ha of attention, preventive mā, supplemental particles,
/// the nūn of emphasis). The one ما tagged as a negative (38:70) is preventive mā.
const _particleMeanings = <String, Map<String, String>>{
  'P|P|PREF': {'ب': 'with, by, in', 'ل': 'for, to', 'ك': 'like, as', 'و': 'by', 'ت': 'by'},
  'P|P|SUFF': {'ل': 'for, to'},
  'P|CONJ|PREF': {'و': 'and', 'ف': 'and, then'},
  'P|REM|PREF': {'و': 'and', 'ف': 'then, so'},
  'P|CIRC|PREF': {'و': 'while'},
  'P|COM|PREF': {'و': 'with'},
  'P|RSLT|PREF': {'ف': 'then'},
  // Also before a past tense or a command, where "so that" would be wrong.
  'P|CAUS|PREF': {'ف': 'so'},
  'P|PRP|PREF': {'ل': 'so that, to'},
  'P|IMPV|PREF': {'ل': 'let'},
  'P|EMPH|PREF': {'ل': 'surely'},
  'P|FUT|PREF': {'س': 'will'},
  'P|EQ|PREF': {'أ': 'whether', 'ء': 'whether'},
  'P|DET|PREF': {'ٱل': 'the', 'ال': 'the', 'ل': 'the'},
  'P|VOC|PREF': {'ي': 'O'},
  'P|VOC|SUFF': {'م': 'O'},
  'P|NEG': {'لا': 'not', 'لم': 'not', 'لن': 'will not'},
  'P|PRO': {'لا': 'do not'},
  'P|COND': {'لو': 'if'},
};

/// Where the لا of أَلَّا only adds stress and "not" would turn the sense
/// round: 7:12 "what kept you from prostrating" and 20:93 "from following me",
/// as packed [WordLoc]s.
const _stressingLa = {7012004, 20093001};

/// Where بِ is the extra one (الباء الزائدة) and none of its meanings holds: before
/// what is said of the subject after مَا and لَيْسَ (2:8 وَمَا هُم بِمُؤْمِنِينَ, "they are
/// no believers"), and before the one meant after كَفَىٰ (4:6 وَكَفَىٰ بِٱللَّهِ حَسِيبًا,
/// "Allah suffices"). It only adds stress. Each place was read in its ayah, as
/// packed [WordLoc]s; a rule would also catch the بِ that has its meaning after
/// the same words (11:88 وَمَا تَوْفِيقِىٓ إِلَّا بِٱللَّهِ). Left out where readers differ
/// (2:195 بِأَيْدِيكُمْ, 22:25 بِإِلْحَادٍ, 4:123 بِأَمَانِيِّكُمْ), and where the بِ is the
/// word's main piece, which has no bracket (4:50 وَكَفَىٰ بِهِۦ, 19:38 أَسْمِعْ بِهِمْ).
const _extraBa = {
  2008011, 2074035, 2085047, 2096017, 2102045, 2140028, 2144032, 2145013,
  2145017, 2149015, 2167021, 2267020, 3099017, 3182008, 4006036, 4045005,
  4045008, 4055010, 4070006, 4079017, 4081023, 4132009, 4166012, 4171052,
  5028008, 5037008, 5043015, 5116026, 6029009, 6030010, 6053014, 6066009,
  6089017, 6104015, 6107013, 6122017, 6132007, 6134007, 7132012, 7172014,
  8051008, 10029002, 10053011, 10078016, 10108022, 11029013, 11033010, 11053008,
  11053015, 11081029, 11083008, 11086011, 11089022, 11091018, 11097010, 11123014,
  12017014, 12044008, 12103006, 13014021, 13043008, 14017012, 14020005, 14022030,
  14022033, 15020008, 15022012, 15048008, 16046007, 16071011, 17014004, 17017009,
  17065008, 17096003, 22002018, 22010008, 23037010, 23038012, 24047015, 25031009,
  26114003, 26138003, 27081003, 27093009, 29010027, 29012012, 29022003, 29052003,
  30053003, 33003005, 33013021, 33039012, 33048011, 34035008, 34037005, 35017005,
  35022013, 36081006, 37058003, 37059006, 37162004, 39036003, 39037010, 39041018,
  39051015, 40056017, 41046010, 41053014, 42006012, 42031003, 44035008, 45032022,
  46032007, 46034009, 48028013, 50029007, 50045008, 51054005, 52029006, 56060007,
  58010009, 68002005, 69041003, 69042002, 70041008, 75040003, 81022003, 81024005,
  81025003, 82016004, 86014003, 88022003, 95008003,
};

/// What is shown for it.
const _onlyStress = 'only for stress';

/// The meaning of piece [index] of [word] where it is an attached particle,
/// e.g. "with, by, in"; empty otherwise, and where the meaning is not certain.
///
/// Empty for the main piece too: its meaning is the answer the user may still
/// be guessing.
String segmentMeaning(Word word, int index) {
  if (index == word.mainSegment) return '';
  final seg = word.segments[index];
  final tags = seg.tags;
  final letters = stripMarks(seg.form);
  final meaning = _particleMeanings[tags.toString()]?[letters] ?? '';
  if (meaning.isEmpty) return '';
  if (tags.has('NEG') && _stressingLa.contains(word.loc.packed)) return '';
  if (letters == 'ب' && tags.toString() == 'P|P|PREF' && _extraBa.contains(word.loc.packed)) {
    return _onlyStress;
  }
  final next = index + 1 < word.segments.length ? word.segments[index + 1].tags : null;
  if (next != null) {
    final command = next.pos == 'V' && next.has('IMPV');
    // وَلَوْ and وَإِن are "even if", not "while if"; and a command cannot say
    // what was going on meanwhile (4:46).
    if (tags.has('CIRC') && (command || next.has('COND'))) return '';
    // "With" goes with a noun only (3:142 has a verb).
    if (tags.has('COM') && next.pos == 'V') return '';
  }
  return meaning;
}

/// Whether the word is definite, in the user's "type" terms.
GrammarFact _typeFact(Word word) {
  GrammarFact type(String main, {String bracket = '', bool article = false, String arabic = ''}) =>
      GrammarFact(GrammarKey.type, 'Type', main,
          bracket: bracket, bracketIsArticle: article, arabic: arabic);
  GrammarFact definite({String bracket = '', bool article = false}) =>
      type('Definite', bracket: bracket, article: article, arabic: 'مَعْرِفَة');

  final tags = word.tags;
  final hasArticle = word.segments.any((s) => s.tags.has('DET') && s.tags.isPrefix);
  if (hasArticle) return definite(bracket: 'ال', article: true);
  if (tags.has('PN')) return definite(bracket: 'proper noun');
  if (tags.has('PRON') || tags.has('DEM') || tags.has('REL')) return definite();
  if (tags.has('INDEF')) return type('Indefinite', arabic: 'نَكِرَة');
  final after = word.segments.skip(word.mainSegment + 1);
  if (after.any((s) => s.tags.has('PRON') && s.tags.isSuffix)) {
    return definite(bracket: 'muḍāf to a pronoun');
  }
  return type('Muḍāf or without tanwīn');
}

/// The facts the user records for a word.
///
/// For an ism: Status, Number, Gender, Type (always these four, in this
/// order). For a fi'l: Tense, Person, Voice, Mood. For a harf: Kind.
List<GrammarFact> grammarFacts(Word word) {
  final tags = word.tags;
  final pgn = Pgn.of(tags);
  switch (tags.pos) {
    case 'N':
      GrammarFact status(String main, String term, String arabic) =>
          GrammarFact(GrammarKey.status, 'Status', main, further: [term], arabic: arabic);
      GrammarFact number(String main, String arabic) =>
          GrammarFact(GrammarKey.number, 'Number', main, arabic: arabic);
      GrammarFact gender(String main, String arabic) =>
          GrammarFact(GrammarKey.gender, 'Gender', main, arabic: arabic);
      return [
        tags.has('NOM')
            ? status('Nominative', 'rafʿ', 'مَرْفُوع')
            : tags.has('ACC')
                ? status('Accusative', 'naṣb', 'مَنْصُوب')
                : tags.has('GEN')
                    ? status('Genitive', 'jarr', 'مَجْرُور')
                    : const GrammarFact.unknown(GrammarKey.status, 'Status'),
        switch (pgn?.number) {
          'S' => number('Singular', 'مُفْرَد'),
          'D' => number('Dual', 'مُثَنَّى'),
          'P' => number('Plural', 'جَمْع'),
          // The corpus leaves the number off plain singulars.
          _ => pgn != null && pgn.gender.isNotEmpty
              ? number('Singular', 'مُفْرَد')
              : const GrammarFact.unknown(GrammarKey.number, 'Number'),
        },
        switch (pgn?.gender) {
          'M' => gender('Masculine', 'مُذَكَّر'),
          'F' => gender('Feminine', 'مُؤَنَّث'),
          _ => const GrammarFact.unknown(GrammarKey.gender, 'Gender'),
        },
        _typeFact(word),
      ];
    case 'V':
      GrammarFact tense(String main, String term, String arabic) =>
          GrammarFact(GrammarKey.tense, 'Tense', main, further: [term], arabic: arabic);
      GrammarFact voice(String main, String arabic) =>
          GrammarFact(GrammarKey.voice, 'Voice', main, arabic: arabic);
      GrammarFact mood(String main, String arabic, [String? term]) => GrammarFact(
          GrammarKey.mood, 'Mood', main,
          further: [?term], arabic: arabic);
      return [
        tags.has('PERF')
            ? tense('Past', 'māḍī', 'مَاضٍ')
            : tags.has('IMPF')
                ? tense('Present-future', 'muḍāriʿ', 'مُضَارِع')
                : tags.has('IMPV')
                    ? tense('Command', 'amr', 'أَمْر')
                    : const GrammarFact.unknown(GrammarKey.tense, 'Tense'),
        pgn == null
            ? const GrammarFact.unknown(GrammarKey.person, 'Person')
            : GrammarFact(GrammarKey.person, 'Person', _capitalise(pgn.long)),
        tags.has('PASS') ? voice('Passive', 'مَجْهُول') : voice('Active', 'مَعْلُوم'),
        switch (tags.value('MOOD')) {
          'IND' => mood('Indicative', 'مَرْفُوع', 'marfūʿ'),
          'SUBJ' => mood('Subjunctive', 'مَنْصُوب', 'manṣūb'),
          'JUS' => mood('Jussive', 'مَجْزُوم', 'majzūm'),
          // The nun takes the place of the ending that shows a mood.
          'EMPH' => mood('With the $_nunOfEmphasis', 'نُون التَّوْكِيد'),
          _ => const GrammarFact.unknown(GrammarKey.mood, 'Mood'),
        },
      ];
    default:
      final (:name, :bracket) = _particleName(tags);
      return [GrammarFact(GrammarKey.kind, 'Kind', _capitalise(name), bracket: bracket)];
  }
}

String _capitalise(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// One of the ten verb families (forms), or a pattern outside them.
class FamilyInfo {
  const FamilyInfo({
    required this.form,
    required this.roman,
    required this.perfect,
    required this.imperfect,
    required this.verbalNoun,
    required this.activeParticiple,
    required this.passiveParticiple,
    required this.short,
    required this.meaning,
  });

  const FamilyInfo._outside({
    required this.form,
    required this.perfect,
    required this.imperfect,
    required this.verbalNoun,
    required this.activeParticiple,
    this.passiveParticiple = '',
    required this.short,
    required this.meaning,
  }) : roman = 'Outside the ten families';

  /// 1 to 10, or higher for a pattern that [isOutside].
  final int form;

  /// Whether this is none of the ten families, such as the pattern of the
  /// four-letter verb وَسْوَسَ. It has no numeral then.
  bool get isOutside => form > 10;

  /// "IV", or "Outside the ten families".
  final String roman;

  /// Pattern on ف ع ل, e.g. "أَفْعَلَ".
  final String perfect;
  final String imperfect;
  final String verbalNoun;
  final String activeParticiple;

  /// Empty where there is none.
  final String passiveParticiple;

  /// One short line, e.g. "to cause / to make (causative)".
  final String short;

  /// What the family usually adds to the root meaning, in full.
  final String meaning;

  /// "Family IV", or "Outside the ten families".
  String get title => isOutside ? roman : 'Family $roman';
}

const _families = <FamilyInfo>[
  FamilyInfo(
    form: 1,
    roman: 'I',
    perfect: 'فَعَلَ',
    imperfect: 'يَفْعَلُ',
    verbalNoun: 'فَعْل',
    activeParticiple: 'فَاعِل',
    passiveParticiple: 'مَفْعُول',
    short: 'the plain verb',
    meaning: 'The base meaning of the root. The middle vowel and the verbal noun '
        'vary from verb to verb and have to be learned.',
  ),
  FamilyInfo(
    form: 2,
    roman: 'II',
    perfect: 'فَعَّلَ',
    imperfect: 'يُفَعِّلُ',
    verbalNoun: 'تَفْعِيل',
    activeParticiple: 'مُفَعِّل',
    passiveParticiple: 'مُفَعَّل',
    short: 'to do it intensely, or make someone do it',
    meaning: 'Doing it intensively or repeatedly, or making someone or something do it.',
  ),
  FamilyInfo(
    form: 3,
    roman: 'III',
    perfect: 'فَاعَلَ',
    imperfect: 'يُفَاعِلُ',
    verbalNoun: 'مُفَاعَلَة / فِعَال',
    activeParticiple: 'مُفَاعِل',
    passiveParticiple: 'مُفَاعَل',
    short: 'to do it with or towards someone',
    meaning: 'Doing it to or with someone else; an action directed at another, '
        'or an attempt.',
  ),
  FamilyInfo(
    form: 4,
    roman: 'IV',
    perfect: 'أَفْعَلَ',
    imperfect: 'يُفْعِلُ',
    verbalNoun: 'إِفْعَال',
    activeParticiple: 'مُفْعِل',
    passiveParticiple: 'مُفْعَل',
    short: 'to cause / to make (causative)',
    meaning: 'Causing it: making someone or something do or become the root meaning.',
  ),
  FamilyInfo(
    form: 5,
    roman: 'V',
    perfect: 'تَفَعَّلَ',
    imperfect: 'يَتَفَعَّلُ',
    verbalNoun: 'تَفَعُّل',
    activeParticiple: 'مُتَفَعِّل',
    passiveParticiple: 'مُتَفَعَّل',
    short: 'to do it to oneself, step by step',
    meaning: 'The reflexive of family II: doing it to oneself, gradually or with effort.',
  ),
  FamilyInfo(
    form: 6,
    roman: 'VI',
    perfect: 'تَفَاعَلَ',
    imperfect: 'يَتَفَاعَلُ',
    verbalNoun: 'تَفَاعُل',
    activeParticiple: 'مُتَفَاعِل',
    passiveParticiple: 'مُتَفَاعَل',
    short: 'to do it to one another',
    meaning: 'Doing it to one another (reciprocal), or pretending to.',
  ),
  FamilyInfo(
    form: 7,
    roman: 'VII',
    perfect: 'اِنْفَعَلَ',
    imperfect: 'يَنْفَعِلُ',
    verbalNoun: 'اِنْفِعَال',
    activeParticiple: 'مُنْفَعِل',
    passiveParticiple: '',
    short: 'it happens to the subject',
    meaning: 'It happens to the subject: the passive or reflexive of family I.',
  ),
  FamilyInfo(
    form: 8,
    roman: 'VIII',
    perfect: 'اِفْتَعَلَ',
    imperfect: 'يَفْتَعِلُ',
    verbalNoun: 'اِفْتِعَال',
    activeParticiple: 'مُفْتَعِل',
    passiveParticiple: 'مُفْتَعَل',
    short: 'to do for oneself (reflexive)',
    meaning: 'Doing it for oneself or with deliberate effort; often reflexive.',
  ),
  FamilyInfo(
    form: 9,
    roman: 'IX',
    perfect: 'اِفْعَلَّ',
    imperfect: 'يَفْعَلُّ',
    verbalNoun: 'اِفْعِلَال',
    activeParticiple: 'مُفْعَلّ',
    passiveParticiple: '',
    short: 'to take on a colour or trait',
    meaning: 'Taking on a colour or a physical trait.',
  ),
  FamilyInfo(
    form: 10,
    roman: 'X',
    perfect: 'اِسْتَفْعَلَ',
    imperfect: 'يَسْتَفْعِلُ',
    verbalNoun: 'اِسْتِفْعَال',
    activeParticiple: 'مُسْتَفْعِل',
    passiveParticiple: 'مُسْتَفْعَل',
    short: 'to seek it or ask for it',
    meaning: 'Seeking it or asking for it, or considering something to have that quality.',
  ),
];

/// Patterns that are none of the ten families. They have numbers of their own
/// ([Lemma.form]), so that words of different patterns do not share a group on
/// the page of a root, or a note; but no numeral is ever shown.
const _outsideFamilies = <int, FamilyInfo>{
  11: FamilyInfo._outside(
    form: 11,
    perfect: 'اِفْعَالَّ',
    imperfect: 'يَفْعَالُّ',
    verbalNoun: 'اِفْعِيلَال',
    activeParticiple: 'مُفْعَالّ',
    short: 'a rare pattern for colours',
    meaning: 'Family IX with a long alif: a deep colour. It is too rare to be '
        'one of the ten families.',
  ),
  12: FamilyInfo._outside(
    form: 12,
    perfect: 'فَعْلَلَ',
    imperfect: 'يُفَعْلِلُ',
    verbalNoun: 'فَعْلَلَة',
    activeParticiple: 'مُفَعْلِل',
    passiveParticiple: 'مُفَعْلَل',
    short: 'a four-letter pattern',
    meaning: 'Built on four letters instead of three, so it is none of the ten '
        'families.',
  ),
  13: FamilyInfo._outside(
    form: 13,
    perfect: 'اِفْعَلَلَّ',
    imperfect: 'يَفْعَلِلُّ',
    verbalNoun: 'اِفْعِلَّال',
    activeParticiple: 'مُفْعَلِلّ',
    short: 'a four-letter pattern',
    meaning: 'Built on four letters instead of three, with the last one doubled, '
        'so it is none of the ten families.',
  ),
};

/// The ten families in order.
List<FamilyInfo> get allFamilies => _families;

/// The family for verb form [form], or null when [form] is 0. For the numbers
/// above 10 it describes a pattern outside the ten families
/// ([FamilyInfo.isOutside]).
FamilyInfo? familyInfo(int form) =>
    form >= 1 && form <= _families.length ? _families[form - 1] : _outsideFamilies[form];

/// Which form of a verb a cell of its short conjugation holds.
enum SarfForm { perfect, imperfect, verbalNoun, activeParticiple, passiveParticiple, command }

/// One cell of the short conjugation (ṣarf ṣaghīr) row.
class SarfCell {
  const SarfCell(this.kind, this.label, this.arabicLabel, this.text, [this.note = '']);

  final SarfForm kind;

  /// "Perfect", "Imperfect", "Verbal noun", …; to show, not to tell the cells
  /// apart by: that is [kind].
  final String label;

  /// "مَاضٍ", "مُضَارِع", …
  final String arabicLabel;

  /// The form as attested in the Quran, or null when it does not occur there.
  final String? text;

  /// A caveat such as "3rd fem. sing." when the attested form is not the
  /// usual citation form. Empty otherwise.
  final String note;

  bool get attested => text != null;
}

/// The short conjugation of the verb behind [lemma], using only forms that
/// actually occur in the Quran. Empty when [lemma] has no root or family.
///
/// "Perfect" is the 3rd masculine singular, present when the Quran has the
/// active perfect in some person. A verb that occurs only in other tenses
/// has none, although [Lemma.text] gives its dictionary form.
///
/// Works for a verb and for the nouns derived from it (participles, verbal
/// nouns): all of them return the same row.
List<SarfCell> sarfOf(QuranRepo repo, Lemma lemma) {
  final root = repo.rootOf(lemma);
  if (root == null || lemma.form == 0) return const [];
  final family = repo.lemmasOfRoot(root).where((l) => l.form == lemma.form).toList();
  Lemma? first(bool Function(Lemma) test) {
    for (final l in family) {
      if (test(l)) return l;
    }
    return null;
  }

  final verb = lemma.isVerb ? lemma : first((l) => l.isVerb);
  // Prefer the masculine participle: skip forms ending in tā' marbūṭa.
  bool masculine(Lemma l) => !l.text.endsWith('ة');
  final active = first((l) => l.kind == 'ACT_PCPL' && masculine(l)) ??
      first((l) => l.kind == 'ACT_PCPL');
  final passive = first((l) => l.kind == 'PASS_PCPL' && masculine(l)) ??
      first((l) => l.kind == 'PASS_PCPL');
  final verbalNoun = first((l) => l.kind == 'VN');

  var imperfectNote = '';
  if (verb != null && verb.imperfect.isNotEmpty && verb.imperfectTag != '3MS|MOOD:IND') {
    final parts = verb.imperfectTag.split('|');
    final pgn = Pgn.of(TagSet(['V', parts.first]));
    imperfectNote = [
      if (pgn != null) pgn.short,
      if (parts.length > 1 && parts[1] == 'MOOD:SUBJ') 'subjunctive',
      if (parts.length > 1 && parts[1] == 'MOOD:JUS') 'jussive',
    ].join(', ');
  }

  String? orNull(String? s) => s == null || s.isEmpty ? null : s;
  return [
    SarfCell(SarfForm.perfect, 'Perfect', 'مَاضٍ',
        verb != null && verb.isCitation && verb.hasPerfect ? verb.text : null),
    SarfCell(SarfForm.imperfect, 'Imperfect', 'مُضَارِع', orNull(verb?.imperfect), imperfectNote),
    SarfCell(SarfForm.verbalNoun, 'Verbal noun', 'مَصْدَر', orNull(verbalNoun?.text)),
    SarfCell(SarfForm.activeParticiple, 'Active participle', 'اِسْم فَاعِل', orNull(active?.text)),
    SarfCell(
        SarfForm.passiveParticiple, 'Passive participle', 'اِسْم مَفْعُول', orNull(passive?.text)),
    SarfCell(SarfForm.command, 'Command', 'أَمْر', orNull(verb?.imperative)),
  ];
}

/// Dictionary words of [root] grouped for the root page: one group per
/// family (ascending), then a final group with [form] 0 for words that
/// belong to no family. Each group is ordered most frequent first.
List<({int form, List<Lemma> lemmas})> lemmasByFamily(QuranRepo repo, RootInfo root) {
  final groups = <int, List<Lemma>>{};
  for (final l in repo.lemmasOfRoot(root)) {
    groups.putIfAbsent(l.form, () => []).add(l);
  }
  final forms = groups.keys.toList()
    ..sort((a, b) => a == 0 ? 1 : b == 0 ? -1 : a.compareTo(b));
  return [for (final f in forms) (form: f, lemmas: groups[f]!)];
}

const _latinFold = {
  'ā': 'a', 'ī': 'i', 'ū': 'u', 'ḍ': 'd', 'ḥ': 'h', 'ṣ': 's', 'ṭ': 't', 'ẓ': 'z',
  'ḏ': 'd', 'ṯ': 't', 'ġ': 'g', 'š': 's', 'ʿ': '', 'ʾ': '', "'": '', '’': '', '‘': '', '-': ' ',
};

/// Letters that are written in more than one way. ء stands for every hamza.
const _arabicFold = {
  'أ': 'ء', 'إ': 'ء', 'ؤ': 'ء', 'ئ': 'ء', '\u0654': 'ء', '\u0655': 'ء', 'آ': 'ءا',
  'ٱ': 'ا', 'ى': 'ي', 'ة': 'ه',
  // Persian and Urdu keyboards.
  'ی': 'ي', 'ک': 'ك', 'ہ': 'ه', 'ھ': 'ه', 'ۃ': 'ه',
};

final Map<int, String> _fold = {
  for (final MapEntry(:key, :value) in {..._latinFold, ..._arabicFold}.entries)
    key.codeUnitAt(0): value,
};

/// Vowel marks, Quranic annotation signs, tatweel and direction marks.
bool _isMark(int unit) =>
    unit >= 0x064B && unit <= 0x065F ||
    unit >= 0x06D6 && unit <= 0x06ED ||
    unit >= 0x08D3 && unit <= 0x08FF ||
    unit == 0x0670 ||
    unit == 0x0640 ||
    unit == 0x200E ||
    unit == 0x200F;

final _spaces = RegExp(r'\s+');
final _alifs = RegExp('[اء]+');

/// [text] reduced to the letters that tell words apart: lower case, no Latin
/// diacritics, no Arabic vowel marks, one letter for the spellings of alif, yā'
/// and hā'. Hamza in any spelling becomes ء and stays apart from alif.
String foldArabic(String text) {
  final b = StringBuffer();
  for (final unit in text.toLowerCase().codeUnits) {
    final folded = _fold[unit];
    if (folded != null) {
      b.write(folded);
    } else if (!_isMark(unit)) {
      b.writeCharCode(unit);
    }
  }
  return b.toString().replaceAll(_spaces, ' ').trim();
}

/// What [foldArabic] returned, with hamza and alif as one, because people often
/// leave the hamza out: امن for أمن.
String withoutHamza(String folded) => folded.replaceAll(_alifs, 'ا');

/// [text] reduced for search: lower case, Latin diacritics and Arabic vowel
/// marks removed, the variants of alif, hamza, yā' and hā' unified. Compare
/// two strings after passing both through this.
String foldForSearch(String text) => withoutHamza(foldArabic(text));

/// Web address of this word's page on the Quranic Arabic Corpus.
Uri corpusWordUrl(WordLoc loc) => Uri.parse(
    'https://corpus.quran.com/wordmorphology.jsp?location=(${loc.surah}:${loc.ayah}:${loc.word})');
