import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/features/word/word_forms.dart';
import 'package:mufradat/features/word/word_sections.dart';
import 'package:mufradat/ui/shell/shell.dart';
import 'package:mufradat/ui/widgets/widgets.dart';

import 'support/shots.dart';

/// The grammar texts are put together from parts, and nothing takes a shown
/// text apart or tells things apart by one, so that the texts can be in another
/// language. The functions named "old" are the code as it composed the strings
/// before there were parts, kept as the reference.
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

  String at(Word w) => '${w.loc.surah}:${w.loc.ayah}:${w.loc.word}';

  group('the parts compose to the strings as they were', () {
    test('of the pieces of a word', () {
      for (final w in words) {
        for (var i = 0; i < w.segments.length; i++) {
          final old = _oldSegmentLabel(w, i);
          expect(segmentLabelParts(w, i).join(' · '), old, reason: at(w));
          expect(segmentLabelParts(w, i), old.split(' · '), reason: at(w));
          expect(segmentLabel(w, i), old, reason: at(w));
        }
      }
    });

    test('of the grammar facts', () {
      final keys = <GrammarKey>{};
      for (final w in words) {
        final facts = grammarFacts(w);
        expect([for (final f in facts) (f.label, f.value, f.arabic)], _oldFacts(w), reason: at(w));
        for (final f in facts) {
          keys.add(f.key);
          expect(f.key.name, f.label.toLowerCase(), reason: at(w));
          expect(f.isKnown, f.value != '—', reason: at(w));
        }
      }
      expect(keys, GrammarKey.values.toSet());
    });

    test('of the facts as the panel shows them', () {
      for (final w in words) {
        expect(
          Grammar.factsOf(w),
          [
            for (final (label, value, _) in _oldFacts(w))
              if (value != '—')
                if (_oldSplit(value) case (final main, final remark))
                  (
                    label: label,
                    value: label == 'Person' ? Pgn.of(w.tags)!.compact : main,
                    remark: remark,
                  ),
          ],
          reason: at(w),
        );
      }
    });

    test('of the one particle with a remark in brackets', () {
      final inna = words.firstWhere((w) => w.tags.pos == 'P' && w.tags.has('ACC'));
      expect(kindLabel(inna.tags), 'accusative particle (inna and its sisters)');
      expect(grammarFacts(inna).single.value, 'Accusative particle (inna and its sisters)');
      expect(Grammar.factsOf(inna), [
        (label: 'Kind', value: 'Accusative particle', remark: 'inna and its sisters'),
      ]);
    });

    test('of the forms of a verb', () {
      const names = {
        SarfForm.perfect: 'Perfect',
        SarfForm.imperfect: 'Imperfect',
        SarfForm.verbalNoun: 'Verbal noun',
        SarfForm.activeParticiple: 'Active participle',
        SarfForm.passiveParticiple: 'Passive participle',
        SarfForm.command: 'Command',
      };
      final seen = <SarfForm>{};
      for (final w in words.where((w) => w.hasLemma)) {
        final lemma = repo.lemmaOf(w)!;
        final cells = sarfOf(repo, lemma);
        if (cells.isNotEmpty) {
          expect([for (final c in cells) (c.kind, c.label)], [
            for (final MapEntry(:key, :value) in names.entries) (key, value),
          ]);
        }
        for (final form in attestedForms(repo, lemma)) {
          seen.add(form.kind);
          expect(form.label, names[form.kind]!.toLowerCase(), reason: at(w));
          expect(form.text, cells.singleWhere((c) => c.kind == form.kind).text, reason: at(w));
          expect(form.tense, switch (form.kind) {
            SarfForm.perfect => 'PERF',
            SarfForm.imperfect => 'IMPF',
            SarfForm.command => 'IMPV',
            _ => null,
          }, reason: at(w));
        }
      }
      expect(seen, SarfForm.values.toSet());
    });
  });

  group('nothing is told apart by its text', () {
    /// Any other text would do; this one is easy to expect.
    String turned(String s) => String.fromCharCodes(s.runes.toList().reversed);

    GrammarFact turnedFact(GrammarFact f) => f.isUnknown
        ? GrammarFact.unknown(f.key, turned(f.label))
        : GrammarFact(
            f.key,
            turned(f.label),
            turned(f.main),
            further: [for (final part in f.further) turned(part)],
            bracket: turned(f.bracket),
            bracketIsArticle: f.bracketIsArticle,
          );

    test('facts with other texts are laid out the same', () {
      var persons = 0, articles = 0, unknown = 0;
      for (final w in words) {
        final facts = grammarFacts(w);
        final person = Pgn.of(w.tags)?.compact;
        expect(
          Grammar.layOut([for (final f in facts) turnedFact(f)], Pgn.of(w.tags)),
          [
            for (final shown in Grammar.factsOf(w))
              (
                label: turned(shown.label),
                value: shown.label == 'Person' ? person! : turned(shown.value),
                // The app's own words for the article, not a part of the fact.
                remark: shown.remark == 'with al-' ? 'with al-' : turned(shown.remark),
              ),
          ],
          reason: at(w),
        );
        persons += facts.where((f) => f.key == GrammarKey.person && f.isKnown).length;
        articles += facts.where((f) => f.bracketIsArticle).length;
        unknown += facts.where((f) => f.isUnknown).length;
      }
      expect([persons, articles, unknown], everyElement(greaterThan(0)));
    });

    test('the key, the article and the unknown are marks of their own', () {
      const pgn = Pgn(person: 3, gender: 'M', number: 'P');
      expect(
        Grammar.layOut(const [
          GrammarFact(GrammarKey.person, 'x', 'y'),
          GrammarFact(GrammarKey.voice, 'Person', 'z'),
          GrammarFact(GrammarKey.type, 'a', 'b', bracket: 'c', bracketIsArticle: true),
          GrammarFact(GrammarKey.type, 'd', 'e', bracket: 'ال'),
          GrammarFact.unknown(GrammarKey.mood, 'f'),
          GrammarFact(GrammarKey.status, 'g', '—', further: ['h · i']),
          GrammarFact(GrammarKey.kind, 'j', 'k (l) · m'),
        ], pgn),
        [
          (label: 'x', value: '3rd masc. plural', remark: ''),
          (label: 'Person', value: 'z', remark: ''),
          (label: 'a', value: 'b', remark: 'with al-'),
          (label: 'd', value: 'e', remark: 'ال'),
          (label: 'g', value: '—', remark: 'h · i'),
          (label: 'j', value: 'k (l) · m', remark: ''),
        ],
      );
    });

    testWidgets('the form marked is the one meant, whatever the labels say', (tester) async {
      final env = await ShotEnv.load(tester);
      late final List<WordForm> forms;
      await tester.runAsync(() async {
        final word = await env.repo.wordAt(const WordLoc(2, 3, 2)); // يُؤْمِنُونَ
        forms = attestedForms(env.repo, env.repo.lemmaOf(word)!);
      });
      expect(forms.length, greaterThan(2));

      WordForm renamed(WordForm f, String label) =>
          WordForm(kind: f.kind, label: label, text: f.text, lemma: f.lemma, tense: f.tense);

      /// Which cells are marked, in the order of [row].
      Future<List<int>> marked(List<WordForm> row, {WordForm? current, WordForm? opening}) async {
        await pumpShot(
          tester,
          AppFrame(
            repo: env.repo,
            store: env.store,
            child: Align(
              alignment: Alignment.topRight,
              child: SizedBox(
                width: 344,
                child: Forms(row, current: current, opening: opening, onTap: (_) {}),
              ),
            ),
          ),
          ShotSize.tablet,
        );
        final cells = tester.widgetList<Tappable>(find.byType(Tappable)).toList();
        expect(cells, hasLength(row.length));
        return [
          for (final (i, cell) in cells.indexed)
            if (cell.selected) i,
        ];
      }

      // The same label everywhere: only which form it is tells them apart.
      final same = [for (final f in forms) renamed(f, 'x')];
      for (var i = 0; i < forms.length; i++) {
        expect(await marked(same, current: same[i]), [i]);
        // Another object with another label is the same form.
        expect(await marked(same, current: renamed(forms[i], 'y')), [i]);
      }
      expect(await marked(same), isEmpty);
      final other = [for (final f in forms) renamed(f, turned(f.label))];
      expect(await marked(other, current: other[0], opening: other[2]), [2]);
    });
  });
}

// ------------------------------------------------------------------ reference

/// The subject endings, as grammar.dart has them.
const _subjectForms = {
  'ت', 'نا', 'وا', 'و', 'ون', 'ا', 'ان', 'ن', 'تم', 'تن', 'تما', 'ين', 'ي', 'ى', //
  'تمو', 'تا', 'ءو',
};

String _oldSegmentLabel(Word word, int index) {
  final seg = word.segments[index];
  final tags = seg.tags;

  if (tags.has('PRON') && tags.isSuffix) {
    final pgn = Pgn.of(tags);
    final who = pgn == null ? '' : ' · ${pgn.short}';
    var host = index - 1;
    while (host > 0 && word.segments[host].tags.isSuffix) {
      host--;
    }
    final hostTags = host >= 0 ? word.segments[host].tags : null;
    if (hostTags == null) return 'pronoun$who';
    if (hostTags.pos == 'V') {
      final verbPgn = Pgn.of(hostTags);
      final firstSuffix = index == host + 1;
      final samePerson = verbPgn != null &&
          pgn != null &&
          verbPgn.person == pgn.person &&
          verbPgn.number == pgn.number &&
          (verbPgn.gender == pgn.gender || pgn.gender.isEmpty || verbPgn.gender.isEmpty);
      final thirdSingular = verbPgn != null && verbPgn.person == 3 && verbPgn.number == 'S';
      final isSubject = firstSuffix &&
          samePerson &&
          !thirdSingular &&
          _subjectForms.contains(stripMarks(seg.form));
      return '${isSubject ? 'subject' : 'object'} pronoun$who';
    }
    if (hostTags.pos == 'N') return 'possessive pronoun$who';
    return 'pronoun$who';
  }

  if (tags.pos == 'V') {
    final tense = tags.has('PERF')
        ? 'perfect'
        : tags.has('IMPF')
            ? 'imperfect'
            : tags.has('IMPV')
                ? 'imperative'
                : '';
    return tense.isEmpty ? 'verb' : 'verb · $tense';
  }
  return kindLabel(tags);
}

(String, String, String) _oldType(Word word) {
  final tags = word.tags;
  if (word.segments.any((s) => s.tags.has('DET') && s.tags.isPrefix)) {
    return ('Type', 'Definite (ال)', 'مَعْرِفَة');
  }
  if (tags.has('PN')) return ('Type', 'Definite (proper noun)', 'مَعْرِفَة');
  if (tags.has('PRON') || tags.has('DEM') || tags.has('REL')) {
    return ('Type', 'Definite', 'مَعْرِفَة');
  }
  if (tags.has('INDEF')) return ('Type', 'Indefinite', 'نَكِرَة');
  final after = word.segments.skip(word.mainSegment + 1);
  if (after.any((s) => s.tags.has('PRON') && s.tags.isSuffix)) {
    return ('Type', 'Definite (muḍāf to a pronoun)', 'مَعْرِفَة');
  }
  return ('Type', 'Muḍāf or without tanwīn', '');
}

/// Label, value and Arabic term of each fact.
List<(String, String, String)> _oldFacts(Word word) {
  final tags = word.tags;
  final pgn = Pgn.of(tags);
  String capitalise(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
  switch (tags.pos) {
    case 'N':
      final status = tags.has('NOM')
          ? ('Status', 'Nominative · rafʿ', 'مَرْفُوع')
          : tags.has('ACC')
              ? ('Status', 'Accusative · naṣb', 'مَنْصُوب')
              : tags.has('GEN')
                  ? ('Status', 'Genitive · jarr', 'مَجْرُور')
                  : ('Status', '—', '');
      final number = switch (pgn?.number) {
        'S' => ('Number', 'Singular', 'مُفْرَد'),
        'D' => ('Number', 'Dual', 'مُثَنَّى'),
        'P' => ('Number', 'Plural', 'جَمْع'),
        _ => pgn != null && pgn.gender.isNotEmpty
            ? ('Number', 'Singular', 'مُفْرَد')
            : ('Number', '—', ''),
      };
      final gender = switch (pgn?.gender) {
        'M' => ('Gender', 'Masculine', 'مُذَكَّر'),
        'F' => ('Gender', 'Feminine', 'مُؤَنَّث'),
        _ => ('Gender', '—', ''),
      };
      return [status, number, gender, _oldType(word)];
    case 'V':
      final tense = tags.has('PERF')
          ? ('Tense', 'Past · māḍī', 'مَاضٍ')
          : tags.has('IMPF')
              ? ('Tense', 'Present-future · muḍāriʿ', 'مُضَارِع')
              : tags.has('IMPV')
                  ? ('Tense', 'Command · amr', 'أَمْر')
                  : ('Tense', '—', '');
      final person = ('Person', pgn == null ? '—' : capitalise(pgn.long), '');
      final voice =
          tags.has('PASS') ? ('Voice', 'Passive', 'مَجْهُول') : ('Voice', 'Active', 'مَعْلُوم');
      final mood = switch (tags.value('MOOD')) {
        'IND' => ('Mood', 'Indicative · marfūʿ', 'مَرْفُوع'),
        'SUBJ' => ('Mood', 'Subjunctive · manṣūb', 'مَنْصُوب'),
        'JUS' => ('Mood', 'Jussive · majzūm', 'مَجْزُوم'),
        'EMPH' => ('Mood', 'With the nūn of emphasis', 'نُون التَّوْكِيد'),
        _ => ('Mood', '—', ''),
      };
      return [tense, person, voice, mood];
    default:
      return [('Kind', capitalise(kindLabel(tags)), '')];
  }
}

/// How the panel cut a value into the value and its remark.
(String, String) _oldSplit(String value) {
  final dot = value.indexOf(' · ');
  if (dot >= 0) return (value.substring(0, dot), value.substring(dot + 3));
  final bracket = value.indexOf(' (');
  if (bracket < 0) return (value, '');
  final inside = value.substring(bracket + 2, value.length - 1);
  return (value.substring(0, bracket), inside == 'ال' ? 'with al-' : inside);
}
