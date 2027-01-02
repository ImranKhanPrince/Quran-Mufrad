import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/l10n/l10n.dart';

/// The texts of lib/core/grammar.dart in Bangla: for every word of five surahs,
/// and for what no word of them has.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late QuranRepo repo;
  final words = <Word>[];
  setUpAll(() async {
    repo = await QuranRepo.load();
    for (final s in [1, 2, 12, 55, 112]) {
      for (final ayah in (await repo.surah(s)).ayahs) {
        words.addAll(ayah.words);
      }
    }
  });

  T inBangla<T>(T Function() read) {
    setAppLanguage(AppLanguage.bn);
    final result = read();
    setAppLanguage(AppLanguage.en);
    return result;
  }

  String at(Word w) => '${w.loc.surah}:${w.loc.ayah}:${w.loc.word}';

  /// Reads the texts in both languages and looks at each pair. A text that is
  /// empty in one language is empty in the other.
  void compare(List<String> Function() read, String where) {
    final english = read(), bangla = inBangla(read);
    expect(bangla, hasLength(english.length), reason: where);
    for (final (i, text) in bangla.indexed) {
      if (english[i].isEmpty) {
        expect(text, isEmpty, reason: where);
      } else {
        expect(text, isNot(english[i]), reason: where);
        expect(faults(text), isEmpty, reason: '$where: "$text" for "${english[i]}"');
      }
    }
  }

  test('the pieces, their meanings and the kind of every word', () {
    for (final w in words) {
      compare(
        () => [
          for (var i = 0; i < w.segments.length; i++) ...[
            segmentLabel(w, i),
            ...segmentLabelParts(w, i),
            segmentMeaning(w, i),
            kindLabel(w.segments[i].tags),
          ],
          wordClass(w.tags),
          if (Pgn.of(w.tags) case final who?) ...[who.long, who.compact, who.short],
        ],
        at(w),
      );
      for (var i = 0; i < w.segments.length; i++) {
        final parts = inBangla(() => segmentLabelParts(w, i));
        expect(inBangla(() => segmentLabel(w, i)), parts.join(' · '), reason: at(w));
      }
    }
  });

  test('the dictionary word, its family and its forms', () {
    final lemmas = {for (final w in words.where((w) => w.hasLemma)) repo.lemmaOf(w)!};
    expect(lemmas.length, greaterThan(1000));
    for (final lemma in lemmas) {
      final family = familyInfo(lemma.form);
      compare(
        () => [
          lemmaKindLabel(lemma),
          lemmaTextLabel(lemma),
          lemmaTwinNote(repo, lemma),
          lemmaOtherFamilies(lemma),
          if (family != null) ...[family.roman, family.title, family.short],
          for (final cell in sarfOf(repo, lemma)) ...[cell.label, cell.note],
        ],
        lemma.text,
      );
      // What the cells hold is Arabic in both languages.
      List<Object?> forms() => [
        for (final c in sarfOf(repo, lemma)) ...[c.kind, c.arabicLabel, c.text],
      ];
      expect(inBangla(forms), forms(), reason: lemma.text);
    }
  });

  test('the grammar facts, each in both languages', () {
    final seen = <String>{};
    for (final w in words) {
      final english = grammarFacts(w);
      // The label and the value are read when asked for, so in Bangla here.
      final bangla = inBangla(
        () => [for (final f in grammarFacts(w)) (fact: f, label: f.label, value: f.value)],
      );
      expect(
        [for (final (:fact, label: _, value: _) in bangla) (fact.key, fact.isKnown, fact.arabic)],
        [for (final f in english) (f.key, f.isKnown, f.arabic)],
        reason: at(w),
      );
      for (final (i, (fact: f, :label, :value)) in bangla.indexed) {
        final other = '${english[i].label}: ${english[i].value}';
        expect(faults(label), isEmpty, reason: at(w));
        if (f.isUnknown) {
          expect(value, '—', reason: at(w));
          continue;
        }
        // The Arabic term first and its remark after it; nothing in brackets.
        expect(f.remarkKind, RemarkKind.after, reason: at(w));
        if (f.key != GrammarKey.person) {
          expect(value, [f.main, if (f.remark.isNotEmpty) f.remark].join(' · '), reason: at(w));
        }
        expect(faults(value), isEmpty, reason: '${at(w)}: $value');
        if (f.key == GrammarKey.person) {
          expect(value, inBangla(() => Pgn.of(w.tags)!.long), reason: at(w));
        } else if (f.key == GrammarKey.kind) {
          expect(f.main, inBangla(() => kindLabel(w.tags)), reason: at(w));
        } else {
          expect('$label: $value', _facts[other], reason: '${at(w)}, $other');
          seen.add(other);
        }
      }
    }
    expect(seen, _facts.keys.toSet());
  });

  test('person, gender and number', () {
    final grammar = L10n.bn.grammar;
    const they = Pgn(person: 3, gender: 'M', number: 'P');
    expect(grammar.personLong(they), 'গায়েব পুংলিঙ্গ বহুবচন');
    expect(grammar.personCompact(they), 'গায়েব পুং. বহুবচন');
    expect(grammar.personShort(they), 'গায়েব পুং. বহুব.');
    // What the tag does not have is left out with its space.
    for (final person in [0, 1, 2, 3]) {
      for (final gender in ['', 'M', 'F']) {
        for (final number in ['', 'S', 'D', 'P']) {
          final who = Pgn(person: person, gender: gender, number: number);
          final count = [person > 0, gender.isNotEmpty, number.isNotEmpty].where((b) => b).length;
          for (final text in [
            grammar.personLong(who),
            grammar.personCompact(who),
            grammar.personShort(who),
          ]) {
            expect(text.split(' ').where((s) => s.isNotEmpty), hasLength(count));
            if (count > 0) expect(faults(text), isEmpty, reason: text);
          }
        }
      }
    }
  });

  test('the families', () {
    const names = [
      'মুজাররাদ', 'তাফঈল', 'মুফাআলা', 'ইফআল', 'তাফা’উল (تَفَعُّل)', 'তাফাউল (تَفَاعُل)', //
      'ইনফিআল', 'ইফতিআল', 'ইফইলাল', 'ইস্তিফআল',
    ];
    for (var form = 1; form <= 13; form++) {
      final family = familyInfo(form)!;
      compare(() => [family.roman, family.title, family.short], 'family $form');
      final meaning = inBangla(() => family.meaning);
      expect(meaning, isNot(family.meaning));
      expect(meaning, endsWith('।'));
      if (form > 10) {
        expect(inBangla(() => [family.roman, family.title]), everyElement('দশ বাবের বাইরে'));
        expect(faults(meaning), isEmpty, reason: meaning);
      } else {
        final name = names[form - 1];
        expect(meaning, startsWith('এর নাম $name। '));
        // The Arabic name of V and VI is the noun of the pattern as it is shown.
        if (name.contains('(')) expect(name, contains('(${family.verbalNoun})'));
        expect(faults(meaning.replaceFirst(name, '')), isEmpty, reason: meaning);
      }
    }
    expect(inBangla(() => familyInfo(4)!.roman), '৪');
    expect(inBangla(() => familyInfo(10)!.title), 'বাব ১০');
    expect(inBangla(() => noFamily), 'কোনো বাব নেই');
  });

  test('the notes on other families', () {
    final grammar = L10n.bn.grammar;
    expect(grammar.placesOfFamily(4, 1), '৪টি জায়গায় বাব ১');
    expect(grammar.placesOfFamily(1, 10), '১টি জায়গায় বাব ১০');
    expect(grammar.placesAreNouns(1), '১টি জায়গায় ইসম');
    expect(grammar.placesAreNouns(2), '২টি জায়গায় ইসম');
    expect(grammar.alsoUnderFamily(4), 'বাব ৪-এও আছে');
    expect(grammar.listedTwice, 'দুবার আছে');
    // No word of the data has these.
    expect(grammar.alsoUnderFamily(12), 'দশ বাবের বাইরেও আছে');
    expect(grammar.placesOfFamily(3, 12), '৩টি জায়গা দশ বাবের বাইরে');
    // رَأَى holds four places of أَرَى (أَغْنَى no longer holds those of غَنِيَ).
    final moved = repo.lemmas.firstWhere((l) => lemmaOtherFamilies(l) == '4 places are family IV');
    expect(inBangla(() => lemmaTwinNote(repo, moved)), '৪টি জায়গায় বাব ৪');
  });

  test('what these surahs do not have is there as well', () {
    List<String> of(L10n texts) => [
      for (final kind in NounKind.values) texts.grammar.nounKind(kind),
      for (final kind in ParticleKind.values) texts.grammar.particleKind(kind),
      for (final meaning in ParticleMeaning.values) texts.grammar.meaning(meaning),
      for (final form in SarfForm.values) texts.grammar.form(form),
      for (final key in GrammarKey.values) texts.grammar.factLabel(key),
      for (final value in FactValue.values) ...[
        texts.grammar.fact(value).main,
        ?switch (texts.grammar.fact(value).further) {
          '' => null,
          final further => further,
        },
      ],
      texts.grammar.nunOfEmphasis,
      texts.grammar.passiveImperfect,
      texts.grammar.passivePerfect,
      texts.grammar.formInQuran,
      texts.grammar.subjunctive,
      texts.grammar.jussive,
    ];
    for (final text in of(L10n.bn)) {
      expect(faults(text), isEmpty, reason: text);
    }
    expect(of(L10n.bn).toSet().intersection(of(L10n.en).toSet()), isEmpty);
  });

  test('the language is the one at the moment of the call', () {
    final family = familyInfo(2)!;
    const who = Pgn(person: 1, number: 'S');
    expect([family.title, who.short, noFamily], ['Family II', '1st sing.', 'No verb family']);
    setAppLanguage(AppLanguage.bn);
    expect([family.title, who.short, noFamily], ['বাব ২', 'মুতাকাল্লিম একব.', 'কোনো বাব নেই']);
    setAppLanguage(AppLanguage.en);
    expect([family.title, who.short, noFamily], ['Family II', '1st sing.', 'No verb family']);
  });
}

/// What is wrong with a Bangla [text]: it is empty, has other letters or digits
/// than Bangla ones, or is not NFC.
List<String> faults(String text) => [
  if (text.trim().isEmpty || text.trim() != text) 'empty, or a space too many',
  // Signs that a term may hold: · … ’ and a comma, a stop, brackets, a hyphen,
  // a colon. So no Latin letter, no ASCII digit, no straight quote.
  if (RegExp('[^\u0980-\u09FF\u0964 ·…’,.()\\-:]').firstMatch(text) case final m?)
    'the sign "${m[0]}"',
  // ড়, ঢ় and য় are two code points each in NFC; ো and ৌ are one; the nukta
  // stands right after its letter.
  if (RegExp(
    '[\u09DC\u09DD\u09DF]|\u09C7[\u09BE\u09D7]|[^\u09A1\u09A2\u09AF]\u09BC',
  ).hasMatch(text))
    'not NFC',
];

/// Every fact but the person and the kind.
const _facts = {
  'Status: Nominative · rafʿ': 'অবস্থা: মারফূ’ · কর্তার রূপ',
  'Status: Accusative · naṣb': 'অবস্থা: মানসূব · কর্মের রূপ',
  'Status: Genitive · jarr': 'অবস্থা: মাজরূর · সম্বন্ধের রূপ',
  'Number: Singular': 'বচন: একবচন · ওয়াহিদ',
  'Number: Dual': 'বচন: দ্বিবচন · তাসনিয়া',
  'Number: Plural': 'বচন: বহুবচন · জমা',
  'Gender: Masculine': 'লিঙ্গ: পুংলিঙ্গ · মুযাক্কার',
  'Gender: Feminine': 'লিঙ্গ: স্ত্রীলিঙ্গ · মুয়ান্নাস',
  'Type: Definite (ال)': 'ধরন: মা’রিফা · আলিফ-লামসহ',
  'Type: Definite (proper noun)': 'ধরন: মা’রিফা · নাম',
  'Type: Definite': 'ধরন: মা’রিফা · নির্দিষ্ট',
  'Type: Definite (muḍāf to a pronoun)': 'ধরন: মা’রিফা · যমীরের মুযাফ',
  'Type: Indefinite': 'ধরন: নাকিরা · অনির্দিষ্ট',
  'Type: Muḍāf or without tanwīn': 'ধরন: মুযাফ বা তানবীন ছাড়া',
  'Tense: Past · māḍī': 'কাল: মাযী · অতীত',
  'Tense: Present-future · muḍāriʿ': 'কাল: মুযারে · বর্তমান ও ভবিষ্যৎ',
  'Tense: Command · amr': 'কাল: আমর · আদেশ',
  'Voice: Active': 'বাচ্য: মা’রূফ · কর্তৃবাচ্য',
  'Voice: Passive': 'বাচ্য: মাজহূল · কর্মবাচ্য',
  'Mood: Indicative · marfūʿ': 'অবস্থা: মারফূ’ · স্বাভাবিক',
  'Mood: Subjunctive · manṣūb': 'অবস্থা: মানসূব · হালকা',
  'Mood: Jussive · majzūm': 'অবস্থা: মাজযূম · সবচেয়ে হালকা',
  'Mood: With the nūn of emphasis': 'অবস্থা: নূনে তা’কীদ · জোর দেওয়া',
};
