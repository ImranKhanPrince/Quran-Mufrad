/// Text of the kinds of words and pieces, the ten families, the facts of the
/// Grammar section (`lib/core/grammar.dart`).
///
/// How to add one: docs/design/l10n.md.
library;

import '../core/grammar.dart'
    show FactValue, GrammarKey, NounKind, ParticleKind, ParticleMeaning, Pgn, SarfForm;
import 'common.dart';

/// The value of a grammar fact: the term itself, what is said [further] after
/// it, and what stands in a [bracket].
///
/// The languages differ in the order, and in what has a remark at all: English
/// says "Nominative · rafʿ", Bangla names the Arabic term first and explains it.
final class FactText {
  const FactText(this.main, {this.further = '', this.bracket = ''});

  final String main;

  /// Or empty.
  final String further;

  /// Without the brackets; or empty.
  final String bracket;
}

abstract interface class GrammarText {
  // ------------------------------------------------- person, gender and number

  /// "3rd person masculine plural". Shown nowhere: it is the reference that
  /// tests read in `GrammarFact.value`, so it needs no care beyond being right.
  String personLong(Pgn who);

  /// "3rd masc. plural".
  String personCompact(Pgn who);

  /// "3rd masc. pl.".
  String personShort(Pgn who);

  // -------------------------------------------------- kinds of word and piece

  String get verb;
  String get noun;
  String get adjective;
  String get particle;

  String nounKind(NounKind kind);
  String particleKind(ParticleKind kind);

  /// What stands in brackets after [ParticleKind.accusative], or empty.
  String get accusativeRemark;

  /// The نّ at the end of a verb. It shares its tag with the emphatic lām,
  /// [ParticleKind.emphasis].
  String get nunOfEmphasis;

  // "Fi'l", "Ism" and "Harf", as the three classes of words.
  String get verbClass;
  String get nounClass;
  String get particleClass;

  // A pronoun joined to a word; the plain one is a [nounKind].
  String get subjectPronoun;
  String get objectPronoun;
  String get possessivePronoun;

  // The tense of a verb, after the word "verb".
  String get perfect;
  String get imperfect;
  String get imperative;

  // --------------------------------------------------- the entry of a word

  // What the form is that stands for a word; for a form of the verb see [form].
  String get dictionaryForm;
  String get passiveImperfect;
  String get passivePerfect;
  String get formInQuran;

  /// Two entries of a root look the same.
  String get listedTwice;

  /// As [listedTwice], and the other one is of family [form].
  String alsoUnderFamily(int form);

  /// [n] places of a verb are a noun.
  String placesAreNouns(int n);

  /// [n] places of a verb belong to the verb of family [form].
  String placesOfFamily(int n, int form);

  // ------------------------------------------- pieces written joined to a word

  /// A short meaning, shown in brackets, so without any of its own.
  String meaning(ParticleMeaning meaning);

  // --------------------------------------------------- the Grammar section

  String factLabel(GrammarKey key);
  FactText fact(FactValue value);

  // ------------------------------------------------------------- families

  /// What stands in place of a family for a word that has none.
  String get noFamily;

  /// Name of every pattern that is none of the ten.
  String get outsideFamilies;

  /// The number of a family alone: "IV". Of 1 to 10 only.
  String familyNumber(int form);

  /// "Family IV". Of 1 to 10 only.
  String familyTitle(int form);

  /// One short line on what family [form] does. The patterns outside the ten
  /// have one too.
  String familyShort(int form);

  /// The same in full, for the opened explanation. In Bangla it begins with the
  /// name of the family, and holds an Arabic word for V and VI.
  String familyMeaning(int form);

  // ------------------------------------------------------- forms of a verb

  String form(SarfForm form);

  // After the person of a form, where it is not the usual one.
  String get subjunctive;
  String get jussive;
}

final class GrammarEn implements GrammarText {
  const GrammarEn();

  static const _common = CommonEn();

  static const _ordinals = ['', '1st', '2nd', '3rd'];
  static const _roman = ['', 'I', 'II', 'III', 'IV', 'V', 'VI', 'VII', 'VIII', 'IX', 'X'];

  @override
  String personLong(Pgn who) => [
    if (who.person > 0) '${_ordinals[who.person]} person',
    if (who.isMasculine) 'masculine' else if (who.isFeminine) 'feminine',
    if (who.isSingular) 'singular' else if (who.isDual) 'dual' else if (who.isPlural) 'plural',
  ].join(' ');
  @override
  String personCompact(Pgn who) => [
    if (who.person > 0) _ordinals[who.person],
    if (who.isMasculine) 'masc.' else if (who.isFeminine) 'fem.',
    if (who.isSingular) 'singular' else if (who.isDual) 'dual' else if (who.isPlural) 'plural',
  ].join(' ');
  @override
  String personShort(Pgn who) => [
    if (who.person > 0) _ordinals[who.person],
    if (who.isMasculine) 'masc.' else if (who.isFeminine) 'fem.',
    if (who.isSingular) 'sing.' else if (who.isDual) 'dual' else if (who.isPlural) 'pl.',
  ].join(' ');

  @override
  String get verb => 'verb';
  @override
  String get noun => 'noun';
  @override
  String get adjective => 'adjective';
  @override
  String get particle => 'particle';
  @override
  String nounKind(NounKind kind) => switch (kind) {
    NounKind.activeParticiple => 'active participle',
    NounKind.passiveParticiple => 'passive participle',
    NounKind.verbalNoun => 'verbal noun',
    NounKind.properNoun => 'proper noun',
    NounKind.pronoun => 'pronoun',
    NounKind.demonstrative => 'demonstrative',
    NounKind.relative => 'relative pronoun',
    NounKind.time => 'time adverb',
    NounKind.place => 'location adverb',
    NounKind.verbLike => 'verb-like noun',
    NounKind.letters => 'disconnected letters',
  };
  @override
  String particleKind(ParticleKind kind) => switch (kind) {
    ParticleKind.preposition => 'preposition',
    ParticleKind.conjunction => 'conjunction',
    ParticleKind.article => 'definite article',
    ParticleKind.negative => 'negative particle',
    ParticleKind.emphasis => 'emphatic lām',
    ParticleKind.condition => 'conditional particle',
    ParticleKind.question => 'question particle',
    ParticleKind.address => 'address suffix',
    ParticleKind.subordinating => 'subordinating particle',
    ParticleKind.restriction => 'restriction particle',
    ParticleKind.distance => 'distance lām',
    ParticleKind.attention => 'attention particle',
    ParticleKind.certainty => 'particle of certainty',
    ParticleKind.vocative => 'vocative particle',
    ParticleKind.result => 'result particle',
    ParticleKind.prohibition => 'prohibition particle',
    ParticleKind.purpose => 'lām of purpose',
    ParticleKind.command => 'lām of command',
    ParticleKind.circumstance => 'circumstantial wāw',
    ParticleKind.supplemental => 'supplemental particle',
    ParticleKind.preventive => 'preventive mā',
    ParticleKind.future => 'future particle',
    ParticleKind.retraction => 'retraction particle',
    ParticleKind.exception => 'exceptive particle',
    ParticleKind.cause => 'particle of cause',
    ParticleKind.explanation => 'explanation particle',
    ParticleKind.amendment => 'amendment particle',
    ParticleKind.answer => 'answer particle',
    ParticleKind.inceptive => 'inceptive particle',
    ParticleKind.interpretation => 'particle of interpretation',
    ParticleKind.exhortation => 'exhortation particle',
    ParticleKind.surprise => 'surprise particle',
    ParticleKind.aversion => 'aversion particle',
    ParticleKind.letters => 'disconnected letters',
    ParticleKind.equalization => 'equalization particle',
    ParticleKind.company => 'comitative wāw',
    ParticleKind.resumption => 'resumption particle',
    ParticleKind.accusative => 'accusative particle',
  };
  @override
  String get accusativeRemark => 'inna and its sisters';
  @override
  String get nunOfEmphasis => 'nūn of emphasis';
  @override
  String get verbClass => 'Fiʿl';
  @override
  String get nounClass => 'Ism';
  @override
  String get particleClass => 'Ḥarf';

  @override
  String get subjectPronoun => 'subject pronoun';
  @override
  String get objectPronoun => 'object pronoun';
  @override
  String get possessivePronoun => 'possessive pronoun';
  @override
  String get perfect => 'perfect';
  @override
  String get imperfect => 'imperfect';
  @override
  String get imperative => 'imperative';

  @override
  String get dictionaryForm => 'Dictionary word';
  @override
  String get passiveImperfect => 'Passive imperfect';
  @override
  String get passivePerfect => 'Passive perfect';
  @override
  String get formInQuran => 'Form in the Quran';
  @override
  String get listedTwice => 'listed twice';
  @override
  String alsoUnderFamily(int form) => 'also under family ${_familyName(form)}';
  @override
  String placesAreNouns(int n) => '${_common.places(n)} ${n == 1 ? 'is a noun' : 'are nouns'}';
  @override
  String placesOfFamily(int n, int form) =>
      '${_common.places(n)} ${n == 1 ? 'is' : 'are'} family ${_familyName(form)}';

  String _familyName(int form) => form > 10 ? outsideFamilies : familyNumber(form);

  @override
  String meaning(ParticleMeaning meaning) => switch (meaning) {
    ParticleMeaning.ba => 'with, by, in',
    ParticleMeaning.li => 'for, to',
    ParticleMeaning.ka => 'like, as',
    ParticleMeaning.oath => 'by',
    ParticleMeaning.joiningWa => 'and',
    ParticleMeaning.joiningFa => 'and, then',
    ParticleMeaning.newSentenceWa => 'and',
    ParticleMeaning.newSentenceFa => 'then, so',
    ParticleMeaning.circumstance => 'while',
    ParticleMeaning.company => 'with',
    ParticleMeaning.result => 'then',
    ParticleMeaning.cause => 'so',
    ParticleMeaning.purpose => 'so that, to',
    ParticleMeaning.command => 'let',
    ParticleMeaning.emphasis => 'surely',
    ParticleMeaning.future => 'will',
    ParticleMeaning.whether => 'whether',
    ParticleMeaning.article => 'the',
    ParticleMeaning.calling => 'O',
    ParticleMeaning.la => 'not',
    ParticleMeaning.lam => 'not',
    ParticleMeaning.lan => 'will not',
    ParticleMeaning.prohibition => 'do not',
    ParticleMeaning.law => 'if',
    ParticleMeaning.onlyStress => 'only for stress',
  };

  @override
  String factLabel(GrammarKey key) => switch (key) {
    GrammarKey.status => 'Status',
    GrammarKey.number => 'Number',
    GrammarKey.gender => 'Gender',
    GrammarKey.type => 'Type',
    GrammarKey.tense => 'Tense',
    GrammarKey.person => 'Person',
    GrammarKey.voice => 'Voice',
    GrammarKey.mood => 'Mood',
    GrammarKey.kind => 'Kind',
  };
  @override
  FactText fact(FactValue value) => switch (value) {
    FactValue.nominative => const FactText('Nominative', further: 'rafʿ'),
    FactValue.accusative => const FactText('Accusative', further: 'naṣb'),
    FactValue.genitive => const FactText('Genitive', further: 'jarr'),
    FactValue.singular => const FactText('Singular'),
    FactValue.dual => const FactText('Dual'),
    FactValue.plural => const FactText('Plural'),
    FactValue.masculine => const FactText('Masculine'),
    FactValue.feminine => const FactText('Feminine'),
    FactValue.withArticle => const FactText('Definite', bracket: 'ال'),
    FactValue.properNoun => const FactText('Definite', bracket: 'proper noun'),
    FactValue.definite => const FactText('Definite'),
    FactValue.mudafToPronoun => const FactText('Definite', bracket: 'muḍāf to a pronoun'),
    FactValue.indefinite => const FactText('Indefinite'),
    FactValue.withoutTanwin => const FactText('Muḍāf or without tanwīn'),
    FactValue.past => const FactText('Past', further: 'māḍī'),
    FactValue.presentFuture => const FactText('Present-future', further: 'muḍāriʿ'),
    FactValue.command => const FactText('Command', further: 'amr'),
    FactValue.active => const FactText('Active'),
    FactValue.passive => const FactText('Passive'),
    FactValue.indicative => const FactText('Indicative', further: 'marfūʿ'),
    FactValue.subjunctive => const FactText('Subjunctive', further: 'manṣūb'),
    FactValue.jussive => const FactText('Jussive', further: 'majzūm'),
    FactValue.withNun => const FactText('With the nūn of emphasis'),
  };

  @override
  String get noFamily => 'No verb family';
  @override
  String get outsideFamilies => 'Outside the ten families';
  @override
  String familyNumber(int form) => _roman[form];
  @override
  String familyTitle(int form) => 'Family ${familyNumber(form)}';
  @override
  String familyShort(int form) => switch (form) {
    1 => 'the plain verb',
    2 => 'to do it intensely, or make someone do it',
    3 => 'to do it with or towards someone',
    4 => 'to cause / to make (causative)',
    5 => 'to do it to oneself, step by step',
    6 => 'to do it to one another',
    7 => 'it happens to the subject',
    8 => 'to do for oneself (reflexive)',
    9 => 'to take on a colour or trait',
    10 => 'to seek it or ask for it',
    11 => 'a rare pattern for colours',
    12 || 13 => 'a four-letter pattern',
    _ => throw RangeError.range(form, 1, 13),
  };
  @override
  String familyMeaning(int form) => switch (form) {
    1 =>
      'The base meaning of the root. The middle vowel and the verbal noun '
          'vary from verb to verb and have to be learned.',
    2 => 'Doing it intensively or repeatedly, or making someone or something do it.',
    3 =>
      'Doing it to or with someone else; an action directed at another, '
          'or an attempt.',
    4 => 'Causing it: making someone or something do or become the root meaning.',
    5 => 'The reflexive of family II: doing it to oneself, gradually or with effort.',
    6 => 'Doing it to one another (reciprocal), or pretending to.',
    7 => 'It happens to the subject: the passive or reflexive of family I.',
    8 => 'Doing it for oneself or with deliberate effort; often reflexive.',
    9 => 'Taking on a colour or a physical trait.',
    10 => 'Seeking it or asking for it, or considering something to have that quality.',
    11 =>
      'Family IX with a long alif: a deep colour. It is too rare to be '
          'one of the ten families.',
    12 =>
      'Built on four letters instead of three, so it is none of the ten '
          'families.',
    13 =>
      'Built on four letters instead of three, with the last one doubled, '
          'so it is none of the ten families.',
    _ => throw RangeError.range(form, 1, 13),
  };

  @override
  String form(SarfForm form) => switch (form) {
    SarfForm.perfect => 'Perfect',
    SarfForm.imperfect => 'Imperfect',
    SarfForm.verbalNoun => 'Verbal noun',
    SarfForm.activeParticiple => 'Active participle',
    SarfForm.passiveParticiple => 'Passive participle',
    SarfForm.command => 'Command',
  };
  @override
  String get subjunctive => 'subjunctive';
  @override
  String get jussive => 'jussive';
}

final class GrammarBn implements GrammarText {
  const GrammarBn();

  static const _common = CommonBn();

  static const _persons = ['', 'মুতাকাল্লিম', 'হাযির', 'গায়েব'];

  @override
  String personLong(Pgn who) => [
    if (who.person > 0) _persons[who.person],
    if (who.isMasculine) 'পুংলিঙ্গ' else if (who.isFeminine) 'স্ত্রীলিঙ্গ',
    if (who.isSingular) 'একবচন' else if (who.isDual) 'দ্বিবচন' else if (who.isPlural) 'বহুবচন',
  ].join(' ');
  @override
  String personCompact(Pgn who) => [
    if (who.person > 0) _persons[who.person],
    if (who.isMasculine) 'পুং.' else if (who.isFeminine) 'স্ত্রী.',
    if (who.isSingular) 'একবচন' else if (who.isDual) 'দ্বিবচন' else if (who.isPlural) 'বহুবচন',
  ].join(' ');
  @override
  String personShort(Pgn who) => [
    if (who.person > 0) _persons[who.person],
    if (who.isMasculine) 'পুং.' else if (who.isFeminine) 'স্ত্রী.',
    if (who.isSingular) 'একব.' else if (who.isDual) 'দ্বিব.' else if (who.isPlural) 'বহুব.',
  ].join(' ');

  @override
  String get verb => 'ফে’ল';
  @override
  String get noun => 'ইসম';
  @override
  String get adjective => 'সিফাত';
  @override
  String get particle => 'হারফ';
  @override
  String nounKind(NounKind kind) => switch (kind) {
    NounKind.activeParticiple => 'ইসমে ফায়েল',
    NounKind.passiveParticiple => 'ইসমে মাফউল',
    NounKind.verbalNoun => 'মাসদার',
    NounKind.properNoun => 'আলম (নাম)',
    NounKind.pronoun => 'যমীর',
    NounKind.demonstrative => 'ইসমে ইশারা',
    NounKind.relative => 'ইসমে মাওসূল',
    NounKind.time => 'যরফে যামান',
    NounKind.place => 'যরফে মাকান',
    NounKind.verbLike => 'ইসমে ফে’ল',
    NounKind.letters => 'হুরূফে মুকাত্তাআত',
  };
  @override
  String particleKind(ParticleKind kind) => switch (kind) {
    ParticleKind.preposition => 'হারফে জার',
    ParticleKind.conjunction => 'হারফে আতফ',
    ParticleKind.article => 'আলিফ-লাম',
    ParticleKind.negative => 'না-বোধক হারফ',
    ParticleKind.emphasis => 'লামে তা’কীদ',
    ParticleKind.condition => 'শর্তের হারফ',
    ParticleKind.question => 'প্রশ্নের হারফ',
    ParticleKind.address => 'সম্বোধনের কাফ',
    ParticleKind.subordinating => 'মাসদারের হারফ',
    ParticleKind.restriction => 'সীমিত করার হারফ',
    ParticleKind.distance => 'দূরত্বের লাম',
    ParticleKind.attention => 'সতর্ক করার হারফ',
    ParticleKind.certainty => 'নিশ্চয়তার হারফ',
    ParticleKind.vocative => 'হারফে নিদা',
    ParticleKind.result => 'শর্তের জবাবের হারফ',
    ParticleKind.prohibition => 'নিষেধের হারফ',
    ParticleKind.purpose => 'উদ্দেশ্যের লাম',
    ParticleKind.command => 'আদেশের লাম',
    ParticleKind.circumstance => 'অবস্থার ওয়াও',
    ParticleKind.supplemental => 'অতিরিক্ত হারফ',
    ParticleKind.preventive => 'বাধাদানের মা',
    ParticleKind.future => 'ভবিষ্যতের হারফ',
    ParticleKind.retraction => 'কথা ফেরানোর হারফ',
    ParticleKind.exception => 'ব্যতিক্রমের হারফ',
    ParticleKind.cause => 'কারণের হারফ',
    ParticleKind.explanation => 'বিশদ করার হারফ',
    ParticleKind.amendment => 'সংশোধনের হারফ',
    ParticleKind.answer => 'জবাবের হারফ',
    ParticleKind.inceptive => 'সূচনার হারফ',
    ParticleKind.interpretation => 'ব্যাখ্যার হারফ',
    ParticleKind.exhortation => 'তাগিদের হারফ',
    ParticleKind.surprise => 'আকস্মিকতার হারফ',
    ParticleKind.aversion => 'ধমকের হারফ',
    ParticleKind.letters => 'হুরূফে মুকাত্তাআত',
    ParticleKind.equalization => 'সমতার হামযা',
    ParticleKind.company => 'সঙ্গের ওয়াও',
    ParticleKind.resumption => 'নতুন বাক্যের হারফ',
    ParticleKind.accusative => 'ইন্না ও তার বোনেরা',
  };

  /// The name says it already.
  @override
  String get accusativeRemark => '';
  @override
  String get nunOfEmphasis => 'নূনে তা’কীদ';
  @override
  String get verbClass => 'ফে’ল';
  @override
  String get nounClass => 'ইসম';
  @override
  String get particleClass => 'হারফ';

  @override
  String get subjectPronoun => 'কর্তা-যমীর';
  @override
  String get objectPronoun => 'কর্ম-যমীর';
  @override
  String get possessivePronoun => 'মালিকানার যমীর';
  @override
  String get perfect => 'মাযী';
  @override
  String get imperfect => 'মুযারে';
  @override
  String get imperative => 'আমর';

  @override
  String get dictionaryForm => 'অভিধানের রূপ';
  @override
  String get passiveImperfect => 'মাজহূল মুযারে';
  @override
  String get passivePerfect => 'মাজহূল মাযী';
  @override
  String get formInQuran => 'কুরআনের রূপ';
  @override
  String get listedTwice => 'দুবার আছে';
  @override
  String alsoUnderFamily(int form) =>
      form > 10 ? 'দশ বাবের বাইরেও আছে' : 'বাব ${familyNumber(form)}-এও আছে';
  @override
  String placesAreNouns(int n) => '${_common.number(n)}টি জায়গায় ইসম';
  @override
  String placesOfFamily(int n, int form) => form > 10
      ? '${_common.number(n)}টি জায়গা দশ বাবের বাইরে'
      : '${_common.number(n)}টি জায়গায় বাব ${familyNumber(form)}';

  // Where a verb stands between the two halves of a meaning, … marks its place.
  @override
  String meaning(ParticleMeaning meaning) => switch (meaning) {
    ParticleMeaning.ba => 'সাথে, দ্বারা, -এ',
    ParticleMeaning.li => 'জন্য, -কে',
    ParticleMeaning.ka => 'মতো, যেমন',
    ParticleMeaning.oath => 'কসম, শপথ',
    ParticleMeaning.joiningWa => 'এবং, আর',
    ParticleMeaning.joiningFa => 'তারপর, এবং',
    ParticleMeaning.newSentenceWa => 'আর, এবং',
    ParticleMeaning.newSentenceFa => 'তারপর, সুতরাং',
    ParticleMeaning.circumstance => 'এমন অবস্থায় যে, যখন',
    ParticleMeaning.company => 'সাথে, সহ',
    ParticleMeaning.result => 'তাহলে, তবে',
    ParticleMeaning.cause => 'তাই, ফলে',
    ParticleMeaning.purpose => 'যাতে, যেন',
    ParticleMeaning.command => 'যেন',
    ParticleMeaning.emphasis => 'অবশ্যই',
    ParticleMeaning.future => 'শিগগিরই',
    ParticleMeaning.whether => 'চাই … বা',
    ParticleMeaning.article => 'নির্দিষ্ট',
    ParticleMeaning.calling => 'হে',
    ParticleMeaning.la => 'না, নেই',
    ParticleMeaning.lam => '…নি, না',
    ParticleMeaning.lan => 'কিছুতেই … না',
    ParticleMeaning.prohibition => 'যেন … না',
    ParticleMeaning.law => 'যদি',
    ParticleMeaning.onlyStress => 'শুধু জোর দিতে',
  };

  // Status and mood have one name, as in Arabic. No word has both.
  @override
  String factLabel(GrammarKey key) => switch (key) {
    GrammarKey.status || GrammarKey.mood => 'অবস্থা',
    GrammarKey.number => 'বচন',
    GrammarKey.gender => 'লিঙ্গ',
    GrammarKey.type || GrammarKey.kind => 'ধরন',
    GrammarKey.tense => 'কাল',
    GrammarKey.person => 'পুরুষ',
    GrammarKey.voice => 'বাচ্য',
  };
  @override
  FactText fact(FactValue value) => switch (value) {
    FactValue.nominative => const FactText('মারফূ’', further: 'কর্তার রূপ'),
    FactValue.accusative => const FactText('মানসূব', further: 'কর্মের রূপ'),
    FactValue.genitive => const FactText('মাজরূর', further: 'সম্বন্ধের রূপ'),
    FactValue.singular => const FactText('একবচন', further: 'ওয়াহিদ'),
    FactValue.dual => const FactText('দ্বিবচন', further: 'তাসনিয়া'),
    FactValue.plural => const FactText('বহুবচন', further: 'জমা'),
    FactValue.masculine => const FactText('পুংলিঙ্গ', further: 'মুযাক্কার'),
    FactValue.feminine => const FactText('স্ত্রীলিঙ্গ', further: 'মুয়ান্নাস'),
    FactValue.withArticle => const FactText('মা’রিফা', further: 'আলিফ-লামসহ'),
    FactValue.properNoun => const FactText('মা’রিফা', further: 'নাম'),
    FactValue.definite => const FactText('মা’রিফা', further: 'নির্দিষ্ট'),
    FactValue.mudafToPronoun => const FactText('মা’রিফা', further: 'যমীরের মুযাফ'),
    FactValue.indefinite => const FactText('নাকিরা', further: 'অনির্দিষ্ট'),
    FactValue.withoutTanwin => const FactText('মুযাফ বা তানবীন ছাড়া'),
    FactValue.past => const FactText('মাযী', further: 'অতীত'),
    FactValue.presentFuture => const FactText('মুযারে', further: 'বর্তমান ও ভবিষ্যৎ'),
    FactValue.command => const FactText('আমর', further: 'আদেশ'),
    FactValue.active => const FactText('মা’রূফ', further: 'কর্তৃবাচ্য'),
    FactValue.passive => const FactText('মাজহূল', further: 'কর্মবাচ্য'),
    FactValue.indicative => const FactText('মারফূ’', further: 'স্বাভাবিক'),
    FactValue.subjunctive => const FactText('মানসূব', further: 'হালকা'),
    FactValue.jussive => const FactText('মাজযূম', further: 'সবচেয়ে হালকা'),
    FactValue.withNun => const FactText('নূনে তা’কীদ', further: 'জোর দেওয়া'),
  };

  @override
  String get noFamily => 'কোনো বাব নেই';
  @override
  String get outsideFamilies => 'দশ বাবের বাইরে';
  @override
  String familyNumber(int form) => _common.number(form);
  @override
  String familyTitle(int form) => 'বাব ${familyNumber(form)}';
  @override
  String familyShort(int form) => switch (form) {
    1 => 'সাদামাটা ক্রিয়া',
    2 => 'জোর দিয়ে বা বারবার করা, কিংবা করানো',
    3 => 'কারও সঙ্গে বা কারও প্রতি করা',
    4 => 'করানো, ঘটানো',
    5 => 'নিজের ওপর, ধাপে ধাপে করা',
    6 => 'পরস্পর করা',
    7 => 'নিজে থেকে হয়ে যাওয়া',
    8 => 'নিজের জন্য করা',
    9 => 'কোনো রং বা গুণ ধারণ করা',
    10 => 'চাওয়া, খোঁজা',
    11 => 'রঙের একটি বিরল ওজন',
    12 || 13 => 'চার অক্ষরের ওজন',
    _ => throw RangeError.range(form, 1, 13),
  };
  @override
  String familyMeaning(int form) => switch (form) {
    1 =>
      'এর নাম মুজাররাদ। এতে মূলের আসল অর্থটিই থাকে। মাঝের অক্ষরের হরকত ও মাসদার '
          'একেক ফে’লে একেক রকম, তাই শিখে নিতে হয়।',
    2 => 'এর নাম তাফঈল। কাজটি জোর দিয়ে বা বারবার করা, কিংবা কাউকে বা কিছুকে দিয়ে করানো।',
    3 => 'এর নাম মুফাআলা। অন্য কারও সঙ্গে বা অন্য কারও প্রতি কাজটি করা, কিংবা কাজটির চেষ্টা করা।',
    4 =>
      'এর নাম ইফআল। কাজটি ঘটানো: কাউকে বা কিছুকে দিয়ে মূলের কাজটি করানো, '
          'কিংবা তাকে মূলের অর্থের মতো করে তোলা।',
    5 => 'এর নাম তাফা’উল (تَفَعُّل)। বাব ২-এর কাজটি নিজের ওপর করা, ধীরে ধীরে বা চেষ্টা করে।',
    6 => 'এর নাম তাফাউল (تَفَاعُل)। পরস্পর কাজটি করা, কিংবা কাজটি করার ভান করা।',
    7 =>
      'এর নাম ইনফিআল। কাজটি কর্তার ওপরই ঘটে: বাব ১-এর কর্মবাচ্যের মতো, '
          'কিংবা নিজে থেকে হয়ে যাওয়া।',
    8 =>
      'এর নাম ইফতিআল। কাজটি নিজের জন্য করা, কিংবা ইচ্ছা করে, চেষ্টার সঙ্গে করা। '
          'প্রায়ই নিজের ওপর করা বোঝায়।',
    9 => 'এর নাম ইফইলাল। কোনো রং বা শরীরের কোনো বৈশিষ্ট্য ধারণ করা।',
    10 =>
      'এর নাম ইস্তিফআল। মূলের জিনিসটি চাওয়া বা খোঁজা, কিংবা কিছুর মধ্যে '
          'সেই গুণ আছে বলে মনে করা।',
    11 =>
      'বাব ৯, সঙ্গে একটি লম্বা আলিফ: গাঢ় রং বোঝায়। এটি এত বিরল যে '
          'দশ বাবের মধ্যে ধরা হয় না।',
    12 => 'তিনটির বদলে চারটি অক্ষরে তৈরি, তাই এটি দশ বাবের কোনোটি নয়।',
    13 =>
      'তিনটির বদলে চারটি অক্ষরে তৈরি, শেষ অক্ষরটি দুবার আসে, '
          'তাই এটি দশ বাবের কোনোটি নয়।',
    _ => throw RangeError.range(form, 1, 13),
  };

  @override
  String form(SarfForm form) => switch (form) {
    SarfForm.perfect => 'মাযী',
    SarfForm.imperfect => 'মুযারে',
    SarfForm.verbalNoun => 'মাসদার',
    SarfForm.activeParticiple => 'ইসমে ফায়েল',
    SarfForm.passiveParticiple => 'ইসমে মাফউল',
    SarfForm.command => 'আমর',
  };
  @override
  String get subjunctive => 'মানসূব';
  @override
  String get jussive => 'মাজযূম';
}
