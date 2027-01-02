/// Turns corpus grammar tags into words a learner reads.
///
/// Nothing here touches Flutter widgets; it is plain data for the UI. The words
/// themselves are in `lib/l10n/grammar.dart`, in the language the app is in at
/// the moment a function or getter is called: keep none of them.
library;

import '../l10n/l10n.dart';
import 'models.dart';
import 'quran_repo.dart';

/// Which fact a [GrammarFact] is, whatever its label says.
enum GrammarKey { status, number, gender, type, tense, person, voice, mood, kind }

/// What a grammar fact can say, but for the person of a verb and the kind of a
/// particle, which are put together from the tags.
enum FactValue {
  nominative(GrammarKey.status, 'مَرْفُوع'),
  accusative(GrammarKey.status, 'مَنْصُوب'),
  genitive(GrammarKey.status, 'مَجْرُور'),
  singular(GrammarKey.number, 'مُفْرَد'),
  dual(GrammarKey.number, 'مُثَنَّى'),
  plural(GrammarKey.number, 'جَمْع'),
  masculine(GrammarKey.gender, 'مُذَكَّر'),
  feminine(GrammarKey.gender, 'مُؤَنَّث'),
  withArticle(GrammarKey.type, 'مَعْرِفَة'),
  properNoun(GrammarKey.type, 'مَعْرِفَة'),

  /// A pronoun, a demonstrative or a relative pronoun.
  definite(GrammarKey.type, 'مَعْرِفَة'),
  mudafToPronoun(GrammarKey.type, 'مَعْرِفَة'),
  indefinite(GrammarKey.type, 'نَكِرَة'),

  /// Muḍāf to a noun, or a word that takes no tanwīn: the tags do not tell.
  withoutTanwin(GrammarKey.type, ''),
  past(GrammarKey.tense, 'مَاضٍ'),
  presentFuture(GrammarKey.tense, 'مُضَارِع'),
  command(GrammarKey.tense, 'أَمْر'),
  active(GrammarKey.voice, 'مَعْلُوم'),
  passive(GrammarKey.voice, 'مَجْهُول'),
  indicative(GrammarKey.mood, 'مَرْفُوع'),
  subjunctive(GrammarKey.mood, 'مَنْصُوب'),
  jussive(GrammarKey.mood, 'مَجْزُوم'),

  /// With the nūn of emphasis, which takes the place of the ending that shows a
  /// mood.
  withNun(GrammarKey.mood, 'نُون التَّوْكِيد');

  const FactValue(this.key, this.arabic);

  final GrammarKey key;

  /// The Arabic grammar term, or empty.
  final String arabic;
}

/// How the [GrammarFact.remark] of a fact stands beside its [GrammarFact.main].
enum RemarkKind {
  /// After it: in English the Arabic term in Latin letters ("Genitive · jarr"),
  /// in Bangla what the term means. Also where there is no remark.
  after,

  /// A remark that [GrammarFact.value] writes in brackets: "Definite (proper
  /// noun)".
  inBrackets,

  /// The remark is the article itself, ال, which [GrammarFact.value] writes in
  /// brackets; [GrammarFact.shown] says in words that the word has it. Never in
  /// Bangla, whose remark is a word for it already.
  article,
}

/// One labelled fact, e.g. label "Status", main "Genitive", remark "jarr",
/// arabic "مَجْرُور".
///
/// The value is kept in its parts and put together in one place, [shown], so
/// that nothing has to take a shown text apart. Which part says what depends on
/// the language: in Bangla the Arabic term is [main], what it means is
/// [remark], and nothing stands in brackets.
class GrammarFact {
  const GrammarFact(
    this.key,
    this.main, {
    this.remark = '',
    this.remarkKind = RemarkKind.after,
    this.arabic = '',
  }) : pgn = null,
       isUnknown = false;

  /// The person of a verb, which [pgn] says.
  const GrammarFact.person(Pgn this.pgn)
    : key = GrammarKey.person,
      main = '',
      remark = '',
      remarkKind = RemarkKind.after,
      arabic = '',
      isUnknown = false;

  /// A fact the corpus says nothing about.
  const GrammarFact.unknown(this.key)
    : main = '',
      remark = '',
      remarkKind = RemarkKind.after,
      arabic = '',
      pgn = null,
      isUnknown = true;

  final GrammarKey key;

  /// "Status": the name of [key], in the language that is on.
  String get label => l10n.grammar.factLabel(key);

  /// "Genitive"; empty when [isUnknown] and for the person, which [pgn] says.
  final String main;

  /// What is said beside [main], or empty; [remarkKind] says how it stands.
  final String remark;

  final RemarkKind remarkKind;

  /// The person, gender and number, for the fact of [GrammarKey.person] only.
  final Pgn? pgn;

  /// The corpus does not say.
  final bool isUnknown;

  /// The Arabic grammar term, or empty.
  final String arabic;

  bool get isKnown => !isUnknown;

  /// What the Grammar section shows: the value, and the remark after it in
  /// smaller type, or empty. The person in its compact form, "3rd masc.
  /// plural". Of a known fact only.
  ({String value, String remark}) get shown => (
    value: pgn?.compact ?? main,
    remark: remarkKind == RemarkKind.article ? l10n.word.withArticle : remark,
  );

  /// The whole value in one line: "Genitive · jarr", "Definite (ال)", "3rd
  /// person masculine plural", or "—" when the corpus does not say.
  ///
  /// A reference for tests, shown nowhere: the screen shows [shown]. Its
  /// punctuation is English and it is not to be translated.
  String get value => switch (this) {
    _ when isUnknown => '—',
    GrammarFact(pgn: final pgn?) => l10n.common.sentence(pgn.long),
    _ when remark.isEmpty => main,
    GrammarFact(remarkKind: RemarkKind.after) => '$main · $remark',
    _ => _bracketed(main, remark),
  };
}

String _bracketed(String name, String bracket) => bracket.isEmpty ? name : '$name ($bracket)';

/// Person, gender and number decoded from a tag such as `3MP`, `MS`, `F`.
class Pgn {
  const Pgn({this.person = 0, this.gender = '', this.number = ''});

  /// 1, 2, 3, or 0 when absent.
  final int person;

  /// `M`, `F` or empty.
  final String gender;

  /// `S`, `D`, `P` or empty.
  final String number;

  bool get isMasculine => gender == 'M';
  bool get isFeminine => gender == 'F';
  bool get isSingular => number == 'S';
  bool get isDual => number == 'D';
  bool get isPlural => number == 'P';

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

  /// "3rd person masculine plural": the reference of [GrammarFact.value], shown
  /// nowhere.
  String get long => l10n.grammar.personLong(this);

  /// "3rd masc. plural"
  String get compact => l10n.grammar.personCompact(this);

  /// "3rd masc. pl."
  String get short => l10n.grammar.personShort(this);
}

/// What kind of noun a word is. The first of these whose tag a word has is its
/// kind, so the order matters.
enum NounKind {
  activeParticiple('ACT_PCPL'),
  passiveParticiple('PASS_PCPL'),
  verbalNoun('VN'),
  properNoun('PN'),
  pronoun('PRON'),
  demonstrative('DEM'),
  relative('REL'),
  time('T'),
  place('LOC'),
  verbLike('NV'),
  letters('INL');

  const NounKind(this.tag);

  /// The tag of the corpus.
  final String tag;
}

/// What a particle does.
enum ParticleKind {
  preposition('P'),
  conjunction('CONJ'),
  article('DET'),
  negative('NEG'),
  emphasis('EMPH'),
  condition('COND'),
  question('INTG'),
  address('ADDR'),
  subordinating('SUB'),
  restriction('RES'),
  distance('DIST'),
  attention('ATT'),
  certainty('CERT'),
  vocative('VOC'),
  result('RSLT'),
  prohibition('PRO'),
  purpose('PRP'),
  command('IMPV'),
  circumstance('CIRC'),
  supplemental('SUP'),
  preventive('PREV'),
  future('FUT'),
  retraction('RET'),
  exception('EXP'),
  cause('CAUS'),
  explanation('EXL'),
  amendment('AMD'),
  answer('ANS'),
  inceptive('INC'),
  interpretation('INT'),
  exhortation('EXH'),
  surprise('SUR'),
  aversion('AVR'),
  letters('INL'),
  equalization('EQ'),
  company('COM'),
  resumption('REM'),
  accusative('ACC');

  const ParticleKind(this.tag);

  /// The tag of the corpus.
  final String tag;

  static final _byTag = {for (final kind in values) kind.tag: kind};

  /// The one with [tag], or null.
  static ParticleKind? of(String tag) => _byTag[tag];
}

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
  final text = l10n.grammar;
  switch (tags.pos) {
    case 'V':
      return text.verb;
    case 'N':
      // Two pieces that the corpus files with the nouns: the hamza in front of a
      // question, أَفَلَا, and the كُمْ of أَرَءَيْتَكُمْ. Not مَن and ما, which are nouns.
      if (tags.isPrefix && tags.has('INTG')) return text.particleKind(ParticleKind.question);
      if (tags.isSuffix && tags.has('ADDR')) return text.particleKind(ParticleKind.address);
      for (final kind in NounKind.values) {
        if (tags.has(kind.tag)) return text.nounKind(kind);
      }
      return tags.has('ADJ') ? text.adjective : text.noun;
    default:
      final (:name, :bracket) = _particleName(tags);
      return _bracketed(name, bracket);
  }
}

/// The name of the particle [tags] describes, and what stands in brackets
/// after it.
({String name, String bracket}) _particleName(TagSet tags) {
  if (tags.isSuffix && tags.has('EMPH')) return (name: l10n.grammar.nunOfEmphasis, bracket: '');
  return tags.tags.skip(1).map(_particleOf).nonNulls.firstOrNull ??
      (name: l10n.grammar.particle, bracket: '');
}

/// The same for the single [tag], or null where it names no particle.
({String name, String bracket})? _particleOf(String tag) => switch (ParticleKind.of(tag)) {
  null => null,
  final kind => (
    name: l10n.grammar.particleKind(kind),
    bracket: kind == ParticleKind.accusative ? l10n.grammar.accusativeRemark : '',
  ),
};

/// The three-way class the user's notebook uses: "Ism", "Fi'l" or "Harf".
String wordClass(TagSet tags) => switch (tags.pos) {
  'V' => l10n.grammar.verbClass,
  'N' => l10n.grammar.nounClass,
  _ => l10n.grammar.particleClass,
};

/// Arabic for [wordClass].
String wordClassArabic(TagSet tags) =>
    switch (tags.pos) { 'V' => 'فِعْل', 'N' => 'اِسْم', _ => 'حَرْف' };

/// Kind of a dictionary word, e.g. "verb", "active participle", "noun".
String lemmaKindLabel(Lemma lemma) {
  final text = l10n.grammar;
  if (lemma.pos == 'V') return text.verb;
  if (lemma.pos == 'N') {
    for (final kind in NounKind.values) {
      if (kind.tag == lemma.kind) return text.nounKind(kind);
    }
    return text.noun;
  }
  return switch (_particleOf(lemma.kind)) {
    (:final name, :final bracket) => _bracketed(name, bracket),
    null => text.particle,
  };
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
  '' => l10n.grammar.dictionaryForm,
  'IMPF' => l10n.grammar.form(SarfForm.imperfect),
  'IMPF|PASS' => l10n.grammar.passiveImperfect,
  'PERF|PASS' => l10n.grammar.passivePerfect,
  'IMPV' => l10n.grammar.form(SarfForm.command),
  _ => l10n.grammar.formInQuran,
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
    if (!lemma.isVerb) return l10n.grammar.listedTwice;
    return l.form == lemma.form || familyInfo(l.form) == null
        ? l10n.grammar.listedTwice
        : l10n.grammar.alsoUnderFamily(l.form);
  }
  return '';
}

/// "4 places are family I": the places of [lemma] that belong to another verb
/// of its root, or "2 places are nouns"; empty for most words. See
/// [Lemma.otherForms].
String lemmaOtherFamilies(Lemma lemma) => l10n.common.list([
  for (final MapEntry(key: form, value: places) in lemma.otherForms.entries)
    familyInfo(form) == null
        ? l10n.grammar.placesAreNouns(places.length)
        : l10n.grammar.placesOfFamily(places.length, form),
]);

/// What stands in place of a family for a word that has none.
String get noFamily => l10n.grammar.noFamily;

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
///
/// A reference for tests, shown nowhere: the screen shows the parts of
/// [segmentLabelParts]. Its " · " is English and it is not to be translated.
String segmentLabel(Word word, int index) => segmentLabelParts(word, index).join(' · ');

/// What a pronoun written joined to a word is to the piece it hangs on.
enum PronounRole {
  /// The doer of the verb it hangs on: the وا of قَالُوا.
  subject,

  /// What the verb it hangs on is done to: the هُ of رَأَيْتُمُوهُ.
  object,

  /// The owner of the noun it hangs on: the هِمْ of رَبِّهِمْ.
  possessive,

  /// Neither: it hangs on a particle, or on nothing.
  plain,
}

/// The role of piece [index] of [word] where it is a pronoun written joined to
/// the piece before it (a suffix tagged `PRON`); null for any other piece.
/// [segmentLabelParts] names a joined pronoun by it.
PronounRole? joinedPronounRole(Word word, int index) {
  final seg = word.segments[index];
  final tags = seg.tags;
  if (!tags.has('PRON') || !tags.isSuffix) return null;
  // What it attaches to: the nearest earlier piece that is not a suffix.
  var host = index - 1;
  while (host > 0 && word.segments[host].tags.isSuffix) {
    host--;
  }
  if (host < 0) return PronounRole.plain;
  final hostTags = word.segments[host].tags;
  switch (hostTags.pos) {
    case 'V':
      final pgn = Pgn.of(tags);
      final verbPgn = Pgn.of(hostTags);
      final firstSuffix = index == host + 1;
      final samePerson =
          verbPgn != null &&
          pgn != null &&
          verbPgn.person == pgn.person &&
          verbPgn.number == pgn.number &&
          (verbPgn.gender == pgn.gender || pgn.gender.isEmpty || verbPgn.gender.isEmpty);
      final thirdSingular = verbPgn != null && verbPgn.person == 3 && verbPgn.number == 'S';
      final isSubject =
          firstSuffix &&
          samePerson &&
          !thirdSingular &&
          _subjectForms.contains(stripMarks(seg.form));
      return isSubject ? PronounRole.subject : PronounRole.object;
    case 'N':
      return PronounRole.possessive;
    default:
      return PronounRole.plain;
  }
}

/// The parts of [segmentLabel]: what the piece is, and after it what is said
/// further, e.g. `['verb', 'imperfect']`. Never empty.
List<String> segmentLabelParts(Word word, int index) {
  final seg = word.segments[index];
  final tags = seg.tags;
  final text = l10n.grammar;

  if (joinedPronounRole(word, index) case final role?) {
    final pgn = Pgn.of(tags);
    return [
      switch (role) {
        PronounRole.subject => text.subjectPronoun,
        PronounRole.object => text.objectPronoun,
        PronounRole.possessive => text.possessivePronoun,
        PronounRole.plain => text.nounKind(NounKind.pronoun),
      },
      if (pgn != null) pgn.short,
    ];
  }

  if (tags.pos == 'V') {
    final tense = tags.has('PERF')
        ? text.perfect
        : tags.has('IMPF')
        ? text.imperfect
        : tags.has('IMPV')
        ? text.imperative
        : null;
    return [text.verb, ?tense];
  }
  return [kindLabel(tags)];
}

/// What is said of a piece written joined to a word. They are told apart as
/// finely as any language needs: English has "and" for two of them.
enum ParticleMeaning {
  ba,
  li,
  ka,

  /// The وَ and the تَ of an oath.
  oath,
  joiningWa,
  joiningFa,
  newSentenceWa,
  newSentenceFa,
  circumstance,
  company,

  /// The فَ of the answer to a condition.
  result,

  /// Also before a past tense or a command, where "so that" would be wrong.
  cause,
  purpose,

  /// The لْ of a command.
  command,
  emphasis,
  future,
  whether,
  article,

  /// The يَا before a name and the مَّ of ٱللَّهُمَّ.
  calling,
  la,
  lam,
  lan,
  prohibition,
  law,

  /// The extra بِ, which has no meaning of its own: see [_extraBa].
  onlyStress,
}

/// The meaning of the particles written joined to a word, by tag and letters
/// without vowels. A pair that is not here has none: no short word is certain
/// for it (the hamza of a question, the address suffix, the lām of distance, ha
/// of attention, preventive mā, supplemental particles, the nūn of emphasis).
/// The one ما tagged as a negative (38:70) is preventive mā.
const _particleMeanings = <String, Map<String, ParticleMeaning>>{
  'P|P|PREF': {
    'ب': ParticleMeaning.ba,
    'ل': ParticleMeaning.li,
    'ك': ParticleMeaning.ka,
    'و': ParticleMeaning.oath,
    'ت': ParticleMeaning.oath,
  },
  'P|P|SUFF': {'ل': ParticleMeaning.li},
  'P|CONJ|PREF': {'و': ParticleMeaning.joiningWa, 'ف': ParticleMeaning.joiningFa},
  'P|REM|PREF': {'و': ParticleMeaning.newSentenceWa, 'ف': ParticleMeaning.newSentenceFa},
  'P|CIRC|PREF': {'و': ParticleMeaning.circumstance},
  'P|COM|PREF': {'و': ParticleMeaning.company},
  'P|RSLT|PREF': {'ف': ParticleMeaning.result},
  'P|CAUS|PREF': {'ف': ParticleMeaning.cause},
  'P|PRP|PREF': {'ل': ParticleMeaning.purpose},
  'P|IMPV|PREF': {'ل': ParticleMeaning.command},
  'P|EMPH|PREF': {'ل': ParticleMeaning.emphasis},
  'P|FUT|PREF': {'س': ParticleMeaning.future},
  'P|EQ|PREF': {'أ': ParticleMeaning.whether, 'ء': ParticleMeaning.whether},
  'P|DET|PREF': {
    'ٱل': ParticleMeaning.article,
    'ال': ParticleMeaning.article,
    'ل': ParticleMeaning.article,
  },
  'P|VOC|PREF': {'ي': ParticleMeaning.calling},
  'P|VOC|SUFF': {'م': ParticleMeaning.calling},
  'P|NEG': {'لا': ParticleMeaning.la, 'لم': ParticleMeaning.lam, 'لن': ParticleMeaning.lan},
  'P|PRO': {'لا': ParticleMeaning.prohibition},
  'P|COND': {'لو': ParticleMeaning.law},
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
  final meaning = _particleMeanings[tags.toString()]?[letters];
  if (meaning == null) return '';
  if (tags.has('NEG') && _stressingLa.contains(word.loc.packed)) return '';
  if (letters == 'ب' && tags.toString() == 'P|P|PREF' && _extraBa.contains(word.loc.packed)) {
    return l10n.grammar.meaning(ParticleMeaning.onlyStress);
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
  return l10n.grammar.meaning(meaning);
}

/// The fact that says [value].
GrammarFact _fact(FactValue value) {
  final text = l10n.grammar.fact(value);
  final (further, bracket) = (text.further, text.bracket);
  return GrammarFact(
    value.key,
    text.main,
    remark: further.isNotEmpty ? further : bracket,
    remarkKind: further.isNotEmpty || bracket.isEmpty
        ? RemarkKind.after
        : value == FactValue.withArticle
        ? RemarkKind.article
        : RemarkKind.inBrackets,
    arabic: value.arabic,
  );
}

/// The fact [key] with [value], or as unknown where that is null.
GrammarFact _factOr(GrammarKey key, FactValue? value) =>
    value == null ? GrammarFact.unknown(key) : _fact(value);

/// Whether the word is definite, in the user's "type" terms.
FactValue _typeOf(Word word) {
  final tags = word.tags;
  if (word.segments.any((s) => s.tags.has('DET') && s.tags.isPrefix)) return FactValue.withArticle;
  if (tags.has('PN')) return FactValue.properNoun;
  if (tags.has('PRON') || tags.has('DEM') || tags.has('REL')) return FactValue.definite;
  if (tags.has('INDEF')) return FactValue.indefinite;
  final after = word.segments.skip(word.mainSegment + 1);
  if (after.any((s) => s.tags.has('PRON') && s.tags.isSuffix)) return FactValue.mudafToPronoun;
  return FactValue.withoutTanwin;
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
      return [
        _factOr(
          GrammarKey.status,
          tags.has('NOM')
              ? FactValue.nominative
              : tags.has('ACC')
              ? FactValue.accusative
              : tags.has('GEN')
              ? FactValue.genitive
              : null,
        ),
        _factOr(GrammarKey.number, switch (pgn?.number) {
          'S' => FactValue.singular,
          'D' => FactValue.dual,
          'P' => FactValue.plural,
          // The corpus leaves the number off plain singulars.
          _ => pgn != null && pgn.gender.isNotEmpty ? FactValue.singular : null,
        }),
        _factOr(GrammarKey.gender, switch (pgn?.gender) {
          'M' => FactValue.masculine,
          'F' => FactValue.feminine,
          _ => null,
        }),
        _fact(_typeOf(word)),
      ];
    case 'V':
      return [
        _factOr(
          GrammarKey.tense,
          tags.has('PERF')
              ? FactValue.past
              : tags.has('IMPF')
              ? FactValue.presentFuture
              : tags.has('IMPV')
              ? FactValue.command
              : null,
        ),
        pgn == null ? const GrammarFact.unknown(GrammarKey.person) : GrammarFact.person(pgn),
        _fact(tags.has('PASS') ? FactValue.passive : FactValue.active),
        _factOr(GrammarKey.mood, switch (tags.value('MOOD')) {
          'IND' => FactValue.indicative,
          'SUBJ' => FactValue.subjunctive,
          'JUS' => FactValue.jussive,
          'EMPH' => FactValue.withNun,
          _ => null,
        }),
      ];
    default:
      final (:name, :bracket) = _particleName(tags);
      return [
        GrammarFact(
          GrammarKey.kind,
          l10n.common.sentence(name),
          remark: bracket,
          remarkKind: bracket.isEmpty ? RemarkKind.after : RemarkKind.inBrackets,
        ),
      ];
  }
}

/// One of the ten verb families (forms), or a pattern outside them.
class FamilyInfo {
  const FamilyInfo({
    required this.form,
    required this.perfect,
    required this.imperfect,
    required this.verbalNoun,
    required this.activeParticiple,
    this.passiveParticiple = '',
  });

  /// 1 to 10, or higher for a pattern that [isOutside].
  final int form;

  /// Whether this is none of the ten families, such as the pattern of the
  /// four-letter verb وَسْوَسَ. It has no numeral then.
  bool get isOutside => form > 10;

  /// "IV", or "Outside the ten families".
  String get roman => isOutside ? l10n.grammar.outsideFamilies : l10n.grammar.familyNumber(form);

  /// Pattern on ف ع ل, e.g. "أَفْعَلَ".
  final String perfect;
  final String imperfect;
  final String verbalNoun;
  final String activeParticiple;

  /// Empty where there is none.
  final String passiveParticiple;

  /// One short line, e.g. "to cause / to make (causative)".
  String get short => l10n.grammar.familyShort(form);

  /// What the family usually adds to the root meaning, in full.
  String get meaning => l10n.grammar.familyMeaning(form);

  /// "Family IV", or "Outside the ten families".
  String get title => isOutside ? l10n.grammar.outsideFamilies : l10n.grammar.familyTitle(form);
}

const _families = <FamilyInfo>[
  FamilyInfo(
    form: 1,
    perfect: 'فَعَلَ',
    imperfect: 'يَفْعَلُ',
    verbalNoun: 'فَعْل',
    activeParticiple: 'فَاعِل',
    passiveParticiple: 'مَفْعُول',
  ),
  FamilyInfo(
    form: 2,
    perfect: 'فَعَّلَ',
    imperfect: 'يُفَعِّلُ',
    verbalNoun: 'تَفْعِيل',
    activeParticiple: 'مُفَعِّل',
    passiveParticiple: 'مُفَعَّل',
  ),
  FamilyInfo(
    form: 3,
    perfect: 'فَاعَلَ',
    imperfect: 'يُفَاعِلُ',
    verbalNoun: 'مُفَاعَلَة / فِعَال',
    activeParticiple: 'مُفَاعِل',
    passiveParticiple: 'مُفَاعَل',
  ),
  FamilyInfo(
    form: 4,
    perfect: 'أَفْعَلَ',
    imperfect: 'يُفْعِلُ',
    verbalNoun: 'إِفْعَال',
    activeParticiple: 'مُفْعِل',
    passiveParticiple: 'مُفْعَل',
  ),
  FamilyInfo(
    form: 5,
    perfect: 'تَفَعَّلَ',
    imperfect: 'يَتَفَعَّلُ',
    verbalNoun: 'تَفَعُّل',
    activeParticiple: 'مُتَفَعِّل',
    passiveParticiple: 'مُتَفَعَّل',
  ),
  FamilyInfo(
    form: 6,
    perfect: 'تَفَاعَلَ',
    imperfect: 'يَتَفَاعَلُ',
    verbalNoun: 'تَفَاعُل',
    activeParticiple: 'مُتَفَاعِل',
    passiveParticiple: 'مُتَفَاعَل',
  ),
  FamilyInfo(
    form: 7,
    perfect: 'اِنْفَعَلَ',
    imperfect: 'يَنْفَعِلُ',
    verbalNoun: 'اِنْفِعَال',
    activeParticiple: 'مُنْفَعِل',
  ),
  FamilyInfo(
    form: 8,
    perfect: 'اِفْتَعَلَ',
    imperfect: 'يَفْتَعِلُ',
    verbalNoun: 'اِفْتِعَال',
    activeParticiple: 'مُفْتَعِل',
    passiveParticiple: 'مُفْتَعَل',
  ),
  FamilyInfo(
    form: 9,
    perfect: 'اِفْعَلَّ',
    imperfect: 'يَفْعَلُّ',
    verbalNoun: 'اِفْعِلَال',
    activeParticiple: 'مُفْعَلّ',
  ),
  FamilyInfo(
    form: 10,
    perfect: 'اِسْتَفْعَلَ',
    imperfect: 'يَسْتَفْعِلُ',
    verbalNoun: 'اِسْتِفْعَال',
    activeParticiple: 'مُسْتَفْعِل',
    passiveParticiple: 'مُسْتَفْعَل',
  ),
];

/// Patterns that are none of the ten families. They have numbers of their own
/// ([Lemma.form]), so that words of different patterns do not share a group on
/// the page of a root, or a note; but no numeral is ever shown.
const _outsideFamilies = <int, FamilyInfo>{
  11: FamilyInfo(
    form: 11,
    perfect: 'اِفْعَالَّ',
    imperfect: 'يَفْعَالُّ',
    verbalNoun: 'اِفْعِيلَال',
    activeParticiple: 'مُفْعَالّ',
  ),
  12: FamilyInfo(
    form: 12,
    perfect: 'فَعْلَلَ',
    imperfect: 'يُفَعْلِلُ',
    verbalNoun: 'فَعْلَلَة',
    activeParticiple: 'مُفَعْلِل',
    passiveParticiple: 'مُفَعْلَل',
  ),
  13: FamilyInfo(
    form: 13,
    perfect: 'اِفْعَلَلَّ',
    imperfect: 'يَفْعَلِلُّ',
    verbalNoun: 'اِفْعِلَّال',
    activeParticiple: 'مُفْعَلِلّ',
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

  /// "Perfect", "Imperfect", "Verbal noun", …; not to tell the cells apart by:
  /// that is [kind]. Shown nowhere at the moment: the panel names a form by
  /// `l10n.word.form`.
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
    imperfectNote = l10n.common.list([
      if (pgn != null) pgn.short,
      if (parts.length > 1 && parts[1] == 'MOOD:SUBJ') l10n.grammar.subjunctive,
      if (parts.length > 1 && parts[1] == 'MOOD:JUS') l10n.grammar.jussive,
    ]);
  }

  String? orNull(String? s) => s == null || s.isEmpty ? null : s;
  SarfCell cell(SarfForm form, String arabicLabel, String? text, [String note = '']) =>
      SarfCell(form, l10n.grammar.form(form), arabicLabel, text, note);
  return [
    cell(
      SarfForm.perfect,
      'مَاضٍ',
      verb != null && verb.isCitation && verb.hasPerfect ? verb.text : null,
    ),
    cell(SarfForm.imperfect, 'مُضَارِع', orNull(verb?.imperfect), imperfectNote),
    cell(SarfForm.verbalNoun, 'مَصْدَر', orNull(verbalNoun?.text)),
    cell(SarfForm.activeParticiple, 'اِسْم فَاعِل', orNull(active?.text)),
    cell(SarfForm.passiveParticiple, 'اِسْم مَفْعُول', orNull(passive?.text)),
    cell(SarfForm.command, 'أَمْر', orNull(verb?.imperative)),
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
