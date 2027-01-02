import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/features/word/word_controller.dart';
import 'package:mufradat/features/word/word_forms.dart';
import 'package:mufradat/features/word/word_panel.dart';
import 'package:mufradat/features/word/word_sections.dart';
import 'package:mufradat/features/word/word_sheet.dart';
import 'package:mufradat/ui/shell/shell.dart';
import 'package:mufradat/ui/widgets/widgets.dart';

import 'support/shots.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late QuranRepo repo;
  late Surah baqarah;
  late UserStore store;
  late WordController words;

  Word at(int ayah, int word) => baqarah.ayah(ayah).words[word - 1];
  Lemma lemmaAt(int ayah, int word) => repo.lemmaOf(at(ayah, word))!;
  Set<Flag> hidden() => {
    for (final f in Flag.values)
      if (words.isHidden(f)) f,
  };

  setUpAll(() async {
    repo = await QuranRepo.load();
    baqarah = await repo.surah(2);
  });

  Future<void> start() async {
    store = await UserStore.open(repo: repo, storage: MemoryStorage(), autosave: false);
    words = WordController(repo: repo, store: store);
  }

  group('what starts hidden', () {
    setUp(start);
    tearDown(() => words.dispose());

    test('everything that applies, for a word from the reader or a form', () {
      for (final origin in [WordOrigin.reader, WordOrigin.form]) {
        words.close();
        words.open(at(3, 2), origin: origin);
        expect(hidden(), {Flag.root, Flag.family, Flag.meaning});
      }
      store.collect(lemmaAt(3, 8));
      words.open(at(3, 8));
      expect(hidden(), {Flag.root, Flag.family, Flag.meaning}, reason: 'learning');
    });

    test('nothing, for a word from the library or the root page', () {
      for (final origin in [WordOrigin.library, WordOrigin.rootPage]) {
        words.close();
        words.open(at(3, 2), origin: origin);
        expect(hidden(), isEmpty);
        expect(words.isGuessing, isFalse);
      }
    });

    test('nothing, for a remembered word', () {
      store.setRemembered(lemmaAt(3, 2), true);
      words.open(at(3, 2));
      expect(hidden(), isEmpty);
    });

    test('nothing, with "Guess first" off; the setting works at once', () {
      store.updateSettings((s) => s.copyWith(selfTest: false));
      words.open(at(3, 2));
      expect(hidden(), isEmpty);
      expect(words.hidesTranslationOf(baqarah.ayah(3)), isFalse);
      var told = 0;
      words.addListener(() => told++);
      store.updateSettings((s) => s.copyWith(selfTest: true));
      expect(told, 1);
      expect(hidden(), hasLength(3));
      store.updateSettings((s) => s.copyWith(lastAyah: 9));
      expect(told, 1, reason: 'other settings are none of its business');
    });

    test('flags that do not apply are never hidden', () {
      words.open(at(2, 2)); // ٱلْكِتَـٰبُ has a root, no family
      expect(hidden(), {Flag.root, Flag.meaning});
      words.open(at(4, 8)); // مِن
      expect(hidden(), {Flag.meaning});
      expect(words.showsForms, isTrue);
      words.open(at(1, 1)); // الٓمٓ
      expect(hidden(), isEmpty);
      expect(words.lemma, isNull);
    });
  });

  group('revealing', () {
    setUp(start);
    tearDown(() => words.dispose());

    test('one row at a time, without touching the flags', () {
      words.open(at(3, 2));
      expect(words.showsGrammar, isFalse);
      words.reveal(Flag.root);
      expect(hidden(), {Flag.family, Flag.meaning});
      expect(words.showsForms, isFalse);
      words.reveal(Flag.family);
      expect(words.showsForms, isTrue);
      expect(words.showsGrammar, isFalse);
      words.reveal(Flag.meaning);
      expect(words.isGuessing, isFalse);
      expect(words.showsGrammar, isTrue);
      expect(store.entryOf(lemmaAt(3, 2)), isNull);
    });

    test('all at once', () {
      store.collect(lemmaAt(3, 2));
      words.open(at(3, 2));
      words.revealAll();
      expect(hidden(), isEmpty);
      final mark = store.markOf(lemmaAt(3, 2));
      expect((mark.root, mark.family, mark.meaning), (false, false, false));
    });

    test('is forgotten when another word opens, kept when the same one does', () {
      words.open(at(3, 2));
      words.revealAll();
      words.open(at(3, 2));
      expect(hidden(), isEmpty);
      words.open(at(4, 12));
      expect(hidden(), hasLength(3));
      words.open(at(3, 2));
      expect(hidden(), hasLength(3));
    });

    test('grammar opens early, for this word only', () {
      words.open(at(3, 2));
      words.showGrammar();
      expect(words.showsGrammar, isTrue);
      expect(hidden(), hasLength(3));
      words.open(at(3, 8));
      expect(words.showsGrammar, isFalse);
    });
  });

  group('veils in the reader', () {
    setUp(start);
    tearDown(() => words.dispose());

    Set<int> veiled() => {
      for (final a in baqarah.ayahs.take(20))
        if (words.hidesTranslationOf(a)) a.number,
    };

    test('every ayah with the selected dictionary word', () {
      expect(veiled(), isEmpty);
      words.open(at(3, 2));
      final id = at(3, 2).lemmaId;
      final expected = {
        for (final a in baqarah.ayahs.take(20))
          if (a.words.any((w) => w.lemmaId == id)) a.number,
      };
      expect(expected, containsAll([3, 4, 6]));
      expect(veiled(), expected);
      words.reveal(Flag.root);
      expect(veiled(), expected);
      words.reveal(Flag.meaning);
      expect(veiled(), isEmpty);
    });

    test('only its own ayah for a word without a root', () {
      words.open(at(4, 8)); // مِن, also in 2:3 and 2:5
      expect(baqarah.ayah(5).words.any((w) => w.lemmaId == at(4, 8).lemmaId), isTrue);
      expect(veiled(), {4});
    });

    test('glosses of the same dictionary word', () {
      words.open(at(3, 2));
      expect(words.hidesGlossOf(at(3, 2)), isTrue);
      expect(words.hidesGlossOf(at(4, 2)), isTrue); // the same word in 2:4
      expect(words.hidesGlossOf(at(3, 3)), isFalse);
      words.reveal(Flag.meaning);
      expect(words.hidesGlossOf(at(3, 2)), isFalse);
      words.open(at(1, 1));
      expect(words.hidesGlossOf(at(1, 1)), isFalse);
    });

    test('"Show" brings back translations only, until another word', () {
      words.open(at(3, 2));
      words.showTranslations();
      expect(veiled(), isEmpty);
      expect(words.hidesGlossOf(at(3, 2)), isTrue);
      expect(words.isHidden(Flag.meaning), isTrue);
      words.open(at(4, 12));
      expect(veiled(), {4});
      words.close();
      expect(veiled(), isEmpty);
    });
  });

  group('actions and undo', () {
    setUp(start);
    tearDown(() => words.dispose());

    test('collect', () {
      words.open(at(3, 2));
      final undo = words.collect();
      expect(store.entryOf(lemmaAt(3, 2))!.sources, [const WordLoc(2, 3, 2)]);
      expect(hidden(), hasLength(3), reason: 'collecting reveals nothing');
      undo();
      expect(store.entryOf(lemmaAt(3, 2)), isNull);
      expect(words.word, isNotNull);
    });

    test('a flag collects the word', () {
      words.open(at(3, 2));
      words.toggleFlag(Flag.root);
      final mark = store.markOf(lemmaAt(3, 2));
      expect((mark.status, mark.root, mark.meaning), (WordStatus.learning, true, false));
      expect(words.isHidden(Flag.root), isTrue);
      words.toggleFlag(Flag.root);
      expect(store.markOf(lemmaAt(3, 2)).root, isFalse);
      expect(store.markOf(lemmaAt(3, 2)).collected, isTrue);
    });

    test('remembered and removed go back to the whole earlier record', () {
      final lemma = lemmaAt(3, 2);
      store
        ..setFlag(lemma, Flag.family, true)
        ..setNote(lemma, 'to give trust');
      final before = store.entryOf(lemma);
      words.open(at(3, 2));
      for (final act in [words.markRemembered, words.remove]) {
        final undo = act();
        expect(store.entryOf(lemma), isNot(before));
        undo();
        expect(store.entryOf(lemma), same(before));
      }
      words.markRemembered();
      expect(store.markOf(lemma).allKnown, isTrue);
      words.backToLearning();
      expect(store.markOf(lemma).learning, isTrue);
    });

    test('nothing happens to the disconnected letters', () {
      words.open(at(1, 1));
      words.collect()();
      words.toggleFlag(Flag.meaning)();
      words.markRemembered()();
      expect(store.collectedCount, 0);
    });
  });

  group('forms', () {
    test('of a verb, with the one in the text', () {
      final forms = attestedForms(repo, lemmaAt(3, 2));
      expect(forms.map((f) => f.label), [
        'perfect',
        'imperfect',
        'verbal noun',
        'active participle',
        'command',
      ]);
      expect(currentForm(repo, forms, at(3, 2))!.label, 'imperfect');
      expect(
        currentForm(repo, attestedForms(repo, lemmaAt(2, 7)), at(2, 7))!.label,
        'active participle',
      );
      expect(attestedForms(repo, lemmaAt(4, 8)), isEmpty);
    });

    test('a verb without a perfect does not claim one', () {
      final forms = attestedForms(repo, lemmaAt(4, 12)); // يُوقِنُ
      expect(forms.first.label, 'imperfect');
      expect(forms.first.text, 'يُوقِنُ');
      expect(currentForm(repo, forms, at(4, 12)), forms.first);
    });

    test('open at their first occurrence in that form', () async {
      final forms = attestedForms(repo, lemmaAt(3, 2));
      final tawalla = repo // تَوَلَّى
          .lemmasOfRoot(repo.rootByLetters('ولي')!)
          .firstWhere((l) => l.isVerb && l.form == 5);
      final command = attestedForms(repo, tawalla).firstWhere((f) => f.tense == 'IMPV');
      expect((await firstWordOf(repo, command)).tags.has('IMPV'), isTrue);
      expect(repo.surahIfLoaded(7), isNull, reason: 'no surah is searched');
      final first = {for (final f in forms) f.label: await firstWordOf(repo, f)};
      expect(first['imperfect']!.loc, const WordLoc(2, 3, 2));
      expect(first['perfect']!.tags.has('PERF'), isTrue);
      expect(first['command']!.tags.has('IMPV'), isTrue);
      expect(first['active participle']!.tags.has('ACT_PCPL'), isTrue);
    });

    test('a place of another family is none of the forms of its entry', () async {
      Future<WordForm?> formAt(int surah, int ayah, int word) async {
        final place = await repo.wordAt(WordLoc(surah, ayah, word));
        return currentForm(repo, attestedForms(repo, repo.lemmaOf(place)!), place);
      }

      expect((await formAt(7, 48, 9))!.label, 'perfect'); // أَغْنَىٰ, IV
      expect(await formAt(4, 43, 33), isNull, reason: 'لَـٰمَسْتُمُ, III, in the entry of لَمَسَ');
      final araa = (await repo.surah(3)).ayah(152).words.firstWhere(
        (w) => w.lemmaId == repo.lemmaByKey('رَأَى|رأي')!.id,
      );
      expect(await formAt(3, 152, araa.loc.word), isNull, reason: 'أَرَىٰكُم, IV, is not رَأَى');
      expect(await formAt(9, 111, 25), isNull, reason: 'أَوْفَىٰ, a noun');
    });
  });

  group('content', () {
    test('grammar values are split from their remarks', () {
      expect(Grammar.factsOf(at(3, 2)), [
        (label: 'Tense', value: 'Present-future', remark: 'muḍāriʿ'),
        (label: 'Person', value: '3rd masc. plural', remark: ''),
        (label: 'Voice', value: 'Active', remark: ''),
        (label: 'Mood', value: 'Indicative', remark: 'marfūʿ'),
      ]);
      expect(Grammar.factsOf(at(2, 7)).last, (
        label: 'Type',
        value: 'Definite',
        remark: 'with al-',
      ));
    });

    test('the breakdown takes the first arrangement that fits', () {
      BreakdownLayout choose(double pieces) =>
          BreakdownLayout.choose(width: 300, label: 70, pieces: pieces);
      expect(choose(218), BreakdownLayout.beside);
      expect(choose(219), BreakdownLayout.under);
      expect(choose(301), BreakdownLayout.stacked);
    });
  });

  group('panel', () {
    /// The Arabic on show, each text with its font.
    Set<(String, String?)> arabicOf(WidgetTester tester) => {
      for (final text in tester.widgetList<Text>(
        find.descendant(of: find.byType(ArabicText), matching: find.byType(Text)),
      ))
        (text.data!, text.style!.fontFamily),
    };

    Future<({ShotEnv env, WordController words, RecordingAppNav nav})> pump(
      WidgetTester tester, {
      ShotSize size = ShotSize.tablet,
      bool empty = false,
      WordLoc? loc,
      ValueChanged<double>? onHeight,
      ArabicFont font = ArabicFont.amiri,
    }) async {
      final env = await ShotEnv.load(tester, empty: empty, font: font);
      final words = WordController(repo: env.repo, store: env.store);
      final nav = RecordingAppNav();
      await pumpShot(
        tester,
        AppFrame(
          repo: env.repo,
          store: env.store,
          nav: nav,
          child: size == ShotSize.phone
              ? WordSheet(controller: words, onHeight: onHeight)
              : Align(
                  alignment: Alignment.centerRight,
                  child: SizedBox(width: 344, child: WordPanel(controller: words)),
                ),
        ),
        size,
      );
      if (loc != null) {
        await tester.runAsync(() async => words.open(await env.repo.wordAt(loc)));
        await settle(tester);
      }
      return (env: env, words: words, nav: nav);
    }

    const amana = WordLoc(2, 3, 2);
    Future<void> tap(WidgetTester tester, FinderBase<Element> finder) async {
      await tester.tap(finder);
      await settle(tester);
    }

    Future<void> endUndo(WidgetTester tester) async {
      await tester.pump(const Duration(seconds: 7));
      await settle(tester);
    }

    testWidgets('reveals, opens the root page, expands the family', (tester) async {
      final (:words, :nav, env: _) = await pump(tester, loc: amana);
      await tap(tester, find.byType(Veil).first);
      expect(words.isHidden(Flag.root), isFalse);
      expect(find.byType(Veil), findsNWidgets(2));
      await tap(tester, find.text('879×'));
      expect(nav.calls, ['openRoot أمن from آمَنَ']);
      await tap(tester, find.text('Reveal all'));
      expect(find.byType(Veil), findsNothing);
      expect(find.text('What you know'), findsOneWidget);
      nav.calls.clear();
      await tap(tester, find.text('879×'));
      expect(nav.calls, ['openRoot أمن']);
      await tap(tester, find.text('Family IV'));
      expect(find.textContaining('Causing it'), findsOneWidget);
      expect(find.bySemanticsLabel('Add a note'), findsOneWidget);
    });

    testWidgets('the dictionary word is named for what it is', (tester) async {
      final (:words, nav: _, env: _) = await pump(tester, loc: amana);
      words.revealAll();
      await settle(tester);
      expect(find.text('Dictionary word'), findsOneWidget);
      expect(find.text('Imperfect'), findsNothing);

      // يَذَرُونَ: its perfect is not in use.
      words.open(at(234, 4), origin: WordOrigin.library);
      await settle(tester);
      expect(find.text('Dictionary word'), findsNothing);
      expect(find.text('Imperfect'), findsOneWidget);
      // The label names one form, the number counts the commands as well.
      expect(find.text('45× in all its forms'), findsOneWidget);
      expect(find.text('perfect'), findsNothing);
    });

    testWidgets('the family is that of the word at its place', (tester) async {
      final (:words, nav: _, :env) = await pump(tester, loc: amana);
      Future<void> open(WordLoc loc) async {
        await tester.runAsync(() async => words.open(await env.repo.wordAt(loc)));
        words.revealAll();
        await settle(tester);
      }

      await open(const WordLoc(6, 7, 7)); // فَلَمَسُوهُ
      expect(find.text('Family I'), findsOneWidget);
      await open(const WordLoc(4, 43, 33)); // لَـٰمَسْتُمُ, in the same entry
      expect(words.lemma!.form, 1);
      expect(find.text('Family III'), findsOneWidget);
      expect(find.text('Family I'), findsNothing);
      await open(const WordLoc(9, 111, 25)); // أَوْفَىٰ, a noun in the entry of a verb
      expect(words.lemma!.form, 4);
      expect(find.text('No verb family'), findsOneWidget);
      expect(find.textContaining('Family IV'), findsNothing);
    });

    /// The English of the Breakdown, piece by piece from the right.
    List<String> breakdownOf(WidgetTester tester) => [
      for (final text in tester.widgetList<Text>(
        find.descendant(of: find.byType(Breakdown), matching: find.byType(Text)),
      ))
        if (RegExp('^[A-Za-z0-9(]').hasMatch(text.data!)) text.data!,
    ];

    testWidgets('the breakdown says what a particle means, but not the word', (tester) async {
      final semantics = tester.ensureSemantics();
      final (:words, nav: _, :env) = await pump(tester);
      /// Whether the word's own meaning stands in the Breakdown.
      Finder ownMeaning() => find.descendant(
        of: find.byType(Breakdown),
        matching: find.textContaining(
          RegExp('\\b${RegExp.escape(words.lemma!.gloss)}\\b', caseSensitive: false),
        ),
      );

      for (final (loc, expected) in [
        (const WordLoc(1, 1, 1), ['Breakdown', 'preposition', '(with, by, in)', 'noun']), // بِسْمِ
        (
          const WordLoc(2, 4, 10), // وَبِٱلْـَٔاخِرَةِ
          [
            'Breakdown', 'resumption particle', '(and)', 'preposition', '(with, by, in)', //
            'definite article', '(the)', 'noun',
          ],
        ),
        // فِيهِ: فِي is the word itself, so it says nothing here.
        (const WordLoc(2, 2, 5), ['Breakdown', 'preposition', 'pronoun', '3rd masc. sing.']),
      ]) {
        await tester.runAsync(() async => words.open(await env.repo.wordAt(loc)));
        await settle(tester);
        expect(words.isHidden(Flag.meaning), isTrue, reason: '"Guess first" is on');
        expect(breakdownOf(tester), expected, reason: '$loc');
        expect(ownMeaning(), findsNothing, reason: '$loc');
      }
      // Heard with what the piece is.
      await tester.runAsync(
        () async => words.open(await env.repo.wordAt(const WordLoc(1, 1, 1))),
      );
      await settle(tester);
      expect(find.bySemanticsLabel('preposition\n(with, by, in)'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('the meanings fit at 360 with large text', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final (:words, nav: _, :env) = await pump(tester, size: ShotSize.phone);
      tester.view.physicalSize = const Size(360, 1500) * tester.view.devicePixelRatio;
      for (final loc in const [
        WordLoc(1, 1, 1), // بِسْمِ
        WordLoc(2, 4, 10), // وَبِٱلْـَٔاخِرَةِ
        WordLoc(30, 44, 8), // فَلِأَنفُسِهِمْ
        WordLoc(2, 44, 9), // أَفَلَا
        WordLoc(29, 10, 21), // لَيَقُولُنَّ
        WordLoc(2, 142, 1), // سَيَقُولُ
        WordLoc(14, 41, 5), // وَلِلْمُؤْمِنِينَ
        WordLoc(2, 21, 1), // يَـٰٓأَيُّهَا
        WordLoc(2, 35, 16), // فَتَكُونَا
      ]) {
        await tester.runAsync(() async => words.open(await env.repo.wordAt(loc)));
        await settle(tester);
        expect(tester.takeException(), isNull, reason: '$loc');
        final panel = tester.getRect(find.byType(Breakdown));
        for (final text in find
            .descendant(of: find.byType(Breakdown), matching: find.byType(RichText))
            .evaluate()) {
          final paragraph = text.renderObject! as RenderParagraph;
          final box = paragraph.localToGlobal(Offset.zero) & paragraph.size;
          expect(box.left, greaterThanOrEqualTo(panel.left), reason: '$loc');
          expect(box.right, lessThanOrEqualTo(panel.right), reason: '$loc');
          expect(paragraph.didExceedMaxLines, isFalse, reason: '$loc');
        }
      }
    });

    testWidgets('a long family name is shown whole at 360', (tester) async {
      final (:words, nav: _, :env) = await pump(tester, loc: amana);
      tester.view.physicalSize = const Size(360, 780) * tester.view.devicePixelRatio;
      await tester.runAsync(() async => words.open(await env.repo.wordAt(const WordLoc(39, 45, 5))));
      words.revealAll();
      await settle(tester);
      final name = tester.renderObject<RenderParagraph>(find.text('Outside the ten families'));
      final letters = name.getBoxesForSelection(
        const TextSelection(baseOffset: 0, extentOffset: 24),
      );
      for (final line in letters) {
        expect(line.right, lessThanOrEqualTo(name.size.width));
      }
      expect(tester.getRect(find.text('Outside the ten families')).right, lessThan(360 - 16));
      expect(tester.takeException(), isNull);
    });

    testWidgets('the word and all made from it follow the font, the root does not', (tester) async {
      const loc = WordLoc(2, 257, 5); // يُخْرِجُهُم
      for (final font in ArabicFont.values) {
        final (:words, nav: _, :env) = await pump(tester, loc: loc, font: font);
        final script = env.repo.scriptIfLoaded(font)!;
        words.revealAll();
        await settle(tester);
        final word = words.word!;
        final lemma = words.lemma!;
        expect(arabicOf(tester), {
          (env.repo.rootOf(lemma)!.spaced, ArabicFont.amiri.family),
          for (final text in [
            script.plainTextOf(word),
            script.spell(familyInfo(4)!.perfect),
            for (final piece in word.segments) script.spell(piece.form),
            script.spell(lemma.text),
            for (final form in attestedForms(env.repo, lemma)) script.spell(form.text),
          ])
            (text.text, font.family),
        });

        await tap(tester, find.text('Collect word'));
        final message = tester.widget<Text>(
          find.byWidgetPredicate(
            (w) => w is Text && (w.textSpan?.toPlainText().startsWith('Collected') ?? false),
          ),
        );
        final families = <String, String?>{};
        message.textSpan!.visitChildren((span) {
          if (span is TextSpan && span.text != null) families[span.text!] = span.style?.fontFamily;
          return true;
        });
        expect(families[script.plainTextOf(word).text], font.family);
        await endUndo(tester);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('the signs of the ayah stay out of the heading', (tester) async {
      const loc = WordLoc(59, 2, 12); // ٱلْحَشْرِ ۚ
      for (final font in ArabicFont.values) {
        final (:words, nav: _, :env) = await pump(tester, loc: loc, font: font);
        final script = env.repo.scriptIfLoaded(font)!;
        final (whole, plain) = (script.textOf(words.word!), script.plainTextOf(words.word!));
        expect(whole, isNot(plain));
        expect(arabicOf(tester), contains((plain.text, font.family)));
        expect(arabicOf(tester), isNot(contains((whole.text, font.family))));
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('a long word makes room for its transliteration', (tester) async {
      const loc = WordLoc(2, 137, 15); // فَسَيَكْفِيكَهُمُ
      final (:words, nav: _, :env) = await pump(tester, loc: loc, font: ArabicFont.madinah);
      final translit = find.text('fasayakfīkahumu');
      expect(tester.getSize(translit).height, 26, reason: 'one line, not broken inside the word');
      final heading = find.byType(ArabicText).first;
      expect(tester.widget<ArabicText>(heading).size, inInclusiveRange(30, 34));
      expect(
        tester.getTopLeft(heading).dx,
        greaterThanOrEqualTo(tester.getTopRight(translit).dx + 12),
      );
      await tester.runAsync(() async => words.open(await env.repo.wordAt(amana)));
      await settle(tester);
      expect(tester.widget<ArabicText>(heading).size, 44);
    });

    testWidgets('the count of a dictionary word opens all its places', (tester) async {
      final (:words, :nav, :env) = await pump(tester, loc: amana);
      words.revealAll();
      await settle(tester);
      final link = find.text('537× in the Quran');
      await tester.ensureVisible(link);
      await settle(tester);
      final box = tester.getRect(link);
      await tester.tapAt(box.topCenter - const Offset(0, 11));
      await tester.tapAt(box.bottomCenter + const Offset(0, 11));
      expect(nav.calls, ['openOccurrences آمَنَ', 'openOccurrences آمَنَ']);
      nav.calls.clear();

      // A word that occurs once has one place, which the reader shows. In the
      // reader itself there is nothing to open.
      final once = env.repo.lemmas.firstWhere((l) => l.count == 1 && l.hasRoot);
      late final Word word;
      await tester.runAsync(() async => word = await env.repo.firstWord(once));
      words.open(word, origin: WordOrigin.library);
      await settle(tester);
      final only = find.text('1× in the Quran');
      await tester.ensureVisible(only);
      await settle(tester);
      await tester.tapAt(tester.getRect(only).bottomCenter + const Offset(0, 11));
      expect(nav.calls, ['openInReader ${word.loc}']);
      nav.calls.clear();

      words.open(word);
      words.revealAll();
      await settle(tester);
      await tester.ensureVisible(only);
      await settle(tester);
      expect(find.ancestor(of: only, matching: find.byType(TextLink)), findsNothing);
      await tester.tap(only, warnIfMissed: false);
      expect(nav.calls, isEmpty);
    });

    testWidgets('the heading leads to the ayah, except in the reader', (tester) async {
      final semantics = tester.ensureSemantics();
      final (:words, :nav, :env) = await pump(tester, loc: amana);
      final link = find.bySemanticsLabel(RegExp(r'Open 2:3, word 2 in the reader$'));
      expect(link, findsNothing);
      for (final origin in [WordOrigin.library, WordOrigin.rootPage, WordOrigin.form]) {
        words.close();
        await tester.runAsync(() async => words.open(await env.repo.wordAt(amana), origin: origin));
        await settle(tester);
        nav.calls.clear();
        await tap(tester, link);
        expect(nav.calls, ['openInReader 2:3:2'], reason: '$origin');
        await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      }
      semantics.dispose();
    });

    testWidgets('all targets are at least 44', (tester) async {
      final semantics = tester.ensureSemantics();
      final (:words, nav: _, env: _) = await pump(tester, loc: amana);
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      words.revealAll();
      await settle(tester);
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      semantics.dispose();
    });

    testWidgets('a tap above the note still edits it; tapping away saves', (tester) async {
      final (:words, :env, nav: _) = await pump(tester, loc: amana);
      words.revealAll();
      await settle(tester);
      final lemma = words.lemma!;
      await tester.tapAt(tester.getBottomLeft(find.text('believe').first) + const Offset(30, -8));
      await settle(tester);
      expect(words.isEditing, isTrue);
      await tester.enterText(find.byType(TextField), 'trust ');
      await tap(tester, find.text('Grammar'));
      expect(words.isEditing, isFalse);
      expect(find.byType(TextField), findsNothing);
      expect(env.store.entryOf(lemma)!.note, 'trust');
    });

    testWidgets('another word, Esc and leaving the screen save the note', (tester) async {
      final (:words, :env, nav: _) = await pump(tester, loc: amana);
      final root = env.repo.rootOf(words.lemma)!;
      final note = find.bySemanticsLabel(RegExp('^Root note'));
      Future<void> type(String text) async {
        words.revealAll();
        await settle(tester);
        await tap(tester, note);
        await tester.enterText(find.byType(TextField), text);
      }

      await type('one');
      await tester.runAsync(() async => words.open(await env.repo.wordAt(const WordLoc(2, 4, 12))));
      expect(env.store.rootNote(root), 'one');
      await tester.runAsync(() async => words.open(await env.repo.wordAt(amana)));
      await settle(tester);

      await type('two');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);
      expect(env.store.rootNote(root), 'two');
      expect(words.word, isNotNull);

      await type('three');
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      expect(env.store.rootNote(root), 'three');
    });

    testWidgets('collects, remembers, removes and undoes', (tester) async {
      final (:words, :env, nav: _) = await pump(tester, loc: const WordLoc(2, 4, 12));
      final lemma = words.lemma!;
      expect(find.text('Already know this word?'), findsOneWidget);
      await tap(tester, find.text('Collect word'));
      expect(env.store.markOf(lemma).learning, isTrue);
      expect(find.text('Already know this word?'), findsNothing);
      expect(find.textContaining('Collected', findRichText: true), findsNWidgets(2));
      await tap(tester, find.text('Mark remembered'));
      expect(env.store.markOf(lemma).remembered, isTrue);
      expect(find.text('Back to learning'), findsOneWidget);
      await tap(tester, find.text('Undo'));
      expect(env.store.markOf(lemma).learning, isTrue);

      await tap(tester, find.text('Collected'));
      await tap(tester, find.text('Keep'));
      expect(env.store.markOf(lemma).collected, isTrue);
      await tap(tester, find.text('Collected'));
      await tap(tester, find.text('Remove'));
      expect(env.store.markOf(lemma).collected, isFalse);
      await tap(tester, find.text('Undo'));
      expect(env.store.markOf(lemma).learning, isTrue);
      await endUndo(tester);
    });

    testWidgets('a flag taken from a remembered word makes it learning again', (tester) async {
      final (:words, :env, nav: _) = await pump(tester, loc: const WordLoc(2, 6, 3));
      final lemma = words.lemma!;
      final before = env.store.entryOf(lemma)!;
      expect(before.status, WordStatus.remembered);
      expect(find.text('Remembered'), findsOneWidget);

      await tap(tester, find.bySemanticsLabel('Root known'));
      final mark = env.store.markOf(lemma);
      expect((mark.learning, mark.root, mark.family, mark.meaning), (true, false, true, true));
      expect(find.text('Remembered'), findsNothing);
      expect(find.text('Mark remembered'), findsOneWidget);
      expect(tester.widget<FlagMark>(find.byType(FlagMark).first).mark, mark);

      await tap(tester, find.text('Undo'));
      expect(env.store.entryOf(lemma), same(before));
      expect(find.text('Remembered'), findsOneWidget);
      expect(find.text('Back to learning'), findsOneWidget);
      expect(tester.widget<FlagMark>(find.byType(FlagMark).first).mark.remembered, isTrue);
      await endUndo(tester);
    });

    testWidgets('a tapped form is marked at once, and the last one tapped opens', (tester) async {
      final bundle = _HeldBundle();
      late final QuranRepo slow;
      late final UserStore store;
      late final Word word;
      await tester.runAsync(() async {
        await loadAppFonts();
        slow = await QuranRepo.load(bundle: bundle);
        word = await slow.wordAt(amana);
        store = await UserStore.open(repo: slow, storage: MemoryStorage(), autosave: false);
      });
      final words = WordController(repo: slow, store: store)
        ..open(word, origin: WordOrigin.library);
      addTearDown(words.dispose);
      await pumpShot(
        tester,
        AppFrame(
          repo: slow,
          store: store,
          nav: RecordingAppNav(),
          child: Align(
            alignment: Alignment.centerRight,
            child: SizedBox(width: 344, child: WordPanel(controller: words)),
          ),
        ),
        ShotSize.tablet,
      );
      bool marked(String label) => tester
          .widget<Tappable>(
            find.ancestor(of: find.text(label), matching: find.byType(Tappable)).first,
          )
          .selected;

      await tester.ensureVisible(find.text('command'));
      await settle(tester);
      expect(marked('imperfect'), isTrue);
      await tester.tap(find.text('command'));
      await tester.pump();
      expect((marked('command'), marked('imperfect')), (true, false));
      await tester.tap(find.text('perfect'));
      await tester.pump();
      expect((marked('perfect'), marked('command')), (true, false));
      expect(words.word!.loc, amana);

      bundle.hold.complete();
      for (var i = 0; i < 50 && words.word!.loc == amana; i++) {
        await settle(tester);
      }
      expect(words.word!.tags.has('PERF'), isTrue);
      expect(words.origin, WordOrigin.form);

      // Now that the places are there, a form opens within the tap.
      words.revealAll();
      await settle(tester);
      await tester.ensureVisible(find.text('command'));
      await settle(tester);
      await tester.tap(find.text('command'));
      expect(words.word!.tags.has('IMPV'), isTrue);
    });

    testWidgets('the form he is at stays as revealed', (tester) async {
      final (:words, :env, nav: _) = await pump(tester, loc: amana);
      await tester.runAsync(env.repo.warmUp);
      words.revealAll();
      await settle(tester);
      await tester.ensureVisible(find.text('imperfect').last);
      await settle(tester);
      await tap(tester, find.text('imperfect').last);
      expect(words.word!.loc, amana);
      expect(words.isGuessing, isFalse);
    });

    testWidgets('a form opens its first occurrence', (tester) async {
      final (:words, nav: _, env: _) = await pump(tester, loc: amana);
      words.revealAll();
      await settle(tester);
      await tester.runAsync(() async {
        await tester.tap(find.text('verbal noun'));
        await Future<void>.delayed(const Duration(milliseconds: 600));
      });
      await settle(tester);
      expect(words.origin, WordOrigin.form);
      expect(words.word!.tags.has('VN'), isTrue);
      expect(words.isGuessing, isTrue);
    });

    testWidgets('the marks are explained until five words are collected', (tester) async {
      final (:words, :env, nav: _) = await pump(tester, empty: true);
      expect(find.byType(MarksKey), findsOneWidget);
      expect(find.text('Tap a word to look at it and collect it.'), findsOneWidget);
      env.store.updateSettings((s) => s.copyWith(collectOnTap: false));
      await tester.pump();
      expect(find.text('Tap a word to look at it. Hold it to collect it.'), findsOneWidget);

      await tester.runAsync(() async => words.open(await env.repo.wordAt(amana)));
      for (final lemma in env.repo.lemmas.take(4)) {
        env.store.collect(lemma);
      }
      await settle(tester);
      expect(find.byType(MarksKey), findsOneWidget);
      env.store.collect(env.repo.lemmas[4]);
      await settle(tester);
      expect(find.byType(MarksKey), findsNothing);
    });

    testWidgets('sheet: opens at 56%, covers the bar, closes by drag and by back', (tester) async {
      final heights = <double>[];
      final (:words, :nav, :env) = await pump(
        tester,
        size: ShotSize.phone,
        loc: amana,
        onHeight: heights.add,
      );
      double top() => tester.getTopLeft(find.byType(WordPanel)).dy;
      expect(top(), closeTo(844 * 0.44, 2));
      expect(heights, [closeTo(844 * 0.56, 0.1)]);
      expect(nav.chromeHidden, isTrue);

      // From the grabber up to 92%, and no further.
      await tester.dragFrom(const Offset(195, 381), const Offset(0, -700));
      await settle(tester);
      expect(top(), closeTo(844 * 0.08, 2));

      await tester.dragFrom(Offset(195, top() + 8), const Offset(0, 500));
      await settle(tester);
      expect(words.word, isNull);
      expect(nav.chromeHidden, isFalse);
      expect(heights.last, 0);
      expect(find.byType(WordPanel), findsNothing);

      await tester.runAsync(() async => words.open(await env.repo.wordAt(amana)));
      await settle(tester);
      expect(top(), closeTo(844 * 0.44, 2));
      words.revealAll();
      await settle(tester);
      await tap(tester, find.bySemanticsLabel(RegExp('^Root note')));
      await tester.enterText(find.byType(TextField), 'safe');
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(words.isEditing, isFalse);
      expect(words.word, isNotNull, reason: 'the first back only ends editing');
      expect(env.store.rootNote(env.repo.rootOf(words.lemma)!), 'safe');
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(words.word, isNull);
    });

    testWidgets('sheet: grows over the keyboard and returns', (tester) async {
      final (:words, nav: _, env: _) = await pump(tester, size: ShotSize.phone, loc: amana);
      words.revealAll();
      await settle(tester);
      double top() => tester.getTopLeft(find.byType(WordPanel)).dy;
      final before = top();
      // The last note, so that it has to move.
      await tester.drag(find.byType(WordPanel), const Offset(0, -30));
      await settle(tester);
      final height = top();
      expect(height, lessThan(before));

      await tap(tester, find.bySemanticsLabel(RegExp('^Note on how it morphed')));
      tester.view.viewInsets = FakeViewPadding(bottom: 480 * tester.view.devicePixelRatio);
      await settle(tester);
      expect(top(), closeTo(844 * 0.08, 2));
      expect(find.text('Mark remembered'), findsNothing);
      final field = tester.getRect(
        find.ancestor(of: find.byType(TextField), matching: find.byType(Container)).first,
      );
      expect(field.bottom, lessThanOrEqualTo(844 - 480 - 16 + 1));
      expect(field.top, greaterThan(top()));

      tester.view.viewInsets = FakeViewPadding.zero; // back closed the keyboard
      await settle(tester);
      expect(words.isEditing, isFalse);
      expect(top(), closeTo(height, 2));
      expect(find.text('Mark remembered'), findsOneWidget);
    });

    testWidgets('in a low window the actions scroll with the content', (tester) async {
      final (:words, nav: _, env: _) = await pump(tester, loc: amana);
      expect(words.word, isNotNull);
      expect(find.byType(UndoBarObstacle), findsOneWidget);
      tester.view.physicalSize = const Size(834, 470) * tester.view.devicePixelRatio;
      await settle(tester);
      expect(find.byType(UndoBarObstacle), findsNothing);
      await tester.drag(find.byType(WordPanel), const Offset(0, -1500));
      await settle(tester);
      expect(find.text('Mark remembered').hitTestable(), findsOneWidget);
    });
  });
}

/// The bundled data, with the first places held back until [hold] completes.
class _HeldBundle extends CachingAssetBundle {
  final Completer<void> hold = Completer();

  @override
  Future<ByteData> load(String key) async {
    if (key.endsWith('first.json')) await hold.future;
    return rootBundle.load(key);
  }
}
