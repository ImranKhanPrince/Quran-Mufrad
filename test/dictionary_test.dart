import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/app.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/features/dictionary/dictionary_rows.dart';
import 'package:mufradat/features/dictionary/dictionary_screen.dart';
import 'package:mufradat/features/dictionary/letters.dart';
import 'package:mufradat/features/dictionary/list_parts.dart';
import 'package:mufradat/features/dictionary/occurrence_rows.dart';
import 'package:mufradat/features/dictionary/occurrences_page.dart';
import 'package:mufradat/features/dictionary/root_list_row.dart';
import 'package:mufradat/ui/shell/shell.dart';
import 'package:mufradat/ui/theme/theme.dart';
import 'package:mufradat/ui/widgets/widgets.dart';

import 'support/drawn_arabic.dart';
import 'support/shots.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late QuranRepo repo;
  late RootDictionary dictionary;
  setUpAll(() async {
    repo = await QuranRepo.load();
    dictionary = RootDictionary.of(repo);
  });

  RootInfo root(String letters) => repo.rootByLetters(letters)!;
  Future<UserStore> emptyStore() =>
      UserStore.open(repo: repo, storage: MemoryStorage(), autosave: false);

  group('rows', () {
    late DictionaryRows rows;
    setUp(() => rows = DictionaryRows.alphabetical(dictionary, rowHeight: 68, letterHeight: 52));

    test('every root under its letter, with offsets', () {
      expect(rows.table.length, 1651 + 28);
      expect(rows.letters, arabicAlphabet);
      expect(rows.table.extent, 1651 * 68 + 28 * 52);
      expect(rows.table.offsetOf(1), 52);
      expect(rows.table.offsetOf(2), 52 + 68);
      for (final (i, row) in rows.letterRows.indexed) {
        final heading = rows.table.rows[row] as LetterRow;
        expect(heading.letter, rows.letters[i]);
        expect(heading.count, dictionary.sections[i].roots.length);
        expect(rows.table.extentAt(row), 52);
      }
    });

    test('row at an offset', () {
      expect(rows.table.indexAt(-20), 0);
      expect(rows.table.indexAt(51.9), 0);
      expect(rows.table.indexAt(52), 1);
      expect(rows.table.indexAt(1e9), rows.table.length - 1);
    });

    test('letter at an offset, and offset of a letter', () {
      expect(rows.letterAt(-20), 0);
      for (var i = 0; i < 28; i++) {
        final offset = rows.offsetOfLetter(i);
        expect(rows.letterAt(offset), i);
        if (i > 0) expect(rows.letterAt(offset - 1), i - 1);
      }
      expect(rows.letterAt(rows.table.extent), 27);
    });

    test('the arrow keys pass over headings', () {
      expect(rows.nextRow(null, down: true), 1);
      expect(rows.nextRow(1, down: true), 2);
      expect(rows.nextRow(1, down: false), isNull);
      final ba = rows.letterRows[1];
      expect(rows.nextRow(ba - 1, down: true), ba + 1);
      expect(rows.nextRow(ba + 1, down: false), ba - 1);
      expect(rows.nextRow(rows.table.length - 1, down: true), isNull);
      // Starts at the first row that is not cut off at the top.
      expect(rows.nextRow(null, down: true, offset: 60), 2);
    });

    test('most used', () {
      final rows = DictionaryRows.mostUsed(dictionary, rowHeight: 68);
      expect(rows.table.length, 1651);
      expect(rows.letters, isEmpty);
      expect((rows.table.rows.first as RootRow).root.letters, 'أله');
    });

    test('no results', () {
      final rows = DictionaryRows.results(const [], query: 'xyz', rowHeight: 68);
      expect(rows.table.extent, 0);
      expect(rows.table.indexAt(0), -1);
      expect(rows.nextRow(null, down: true), isNull);
    });
  });

  test('root state: untouched, collected, known', () async {
    final store = await emptyStore();
    final amn = root('أمن');
    final believed = repo.lemmasOfRoot(amn).first;
    WordMark mark() => rootMarkOf(rootStatusOf(store, amn));

    expect(mark(), WordMark.empty);
    store.collect(believed);
    expect(mark().applicable(Flag.root), isTrue);
    expect(mark().knows(Flag.root), isFalse);
    store.setFlag(believed, Flag.root, true);
    expect(mark().knows(Flag.root), isTrue);
    store.setRootNote(amn, 'safety');
    expect(rootStatusOf(store, amn), (note: 'safety', collected: 1, known: true));
  });

  test('figures', () {
    expect(rootFigures(root('أمن'), 0), '879× · 14 words');
    expect(rootFigures(root('أمن'), 4), '879× · 14 words · 4 collected');
    expect(rootFigures(root('أبب'), 0), '1× · 1 word');
    expect(rootCount(1651), '1,651 roots');
    expect(rootCount(1), '1 root');
    expect(grouped(1234567), '1,234,567');
  });

  group('what a result says about its match', () {
    RootMatch matchOf(String query, String root) =>
        dictionary.search(query).firstWhere((m) => m.root?.letters == root);
    setUpAll(() => dictionary.loadSearch());

    test('the gloss of the word', () {
      final match = matchOf('certainly', 'يقن');
      expect(match.kind, RootMatchKind.meaning);
      expect(matchedMeaning(match, 'certainly').gloss, match.via!.gloss.trim());
      final word = matchOf('يؤمنون', 'أمن');
      expect(word.via!.text, 'آمَنَ');
      expect(matchedMeaning(word, 'يؤمنون'), (gloss: 'believed', also: ''));
      expect(matchedMeaning(matchOf('أمن', 'أمن'), 'أمن'), (gloss: '', also: ''));
    });

    test('the English word that was found, if the gloss lacks it', () {
      final match = matchOf('spend', 'نفق');
      expect(match.via!.gloss.trim(), 'he spent');
      expect(matchedMeaning(match, 'spend'), (gloss: 'he spent', also: 'spend'));
      expect(matchedMeaning(matchOf('spent', 'نفق'), 'spent').also, isEmpty);
      // Nothing is listed without a reason to see.
      for (final query in ['believ', 'said', 'book', 'mercy', 'to go']) {
        for (final m in dictionary.search(query)) {
          final (:gloss, :also) = matchedMeaning(m, query);
          expect('$gloss $also', contains(m.english.substring(0, 2)));
        }
      }
    });

    test('the word he typed, if the glosses put it in another', () {
      expect(matchedMeaning(matchOf('village', 'قري'), 'village'), (gloss: 'a town', also: 'village'));
      expect(matchedMeaning(matchOf('taqwa', 'وقي'), 'taqwa').also, 'taqwa');
      // "Favor" is no other word.
      expect(matchedMeaning(matchOf('favour', 'نعم'), 'favour').also, isEmpty);
    });

    test('a name, in either language', () {
      final moses = dictionary.search('moses').single;
      expect(matchedMeaning(moses, 'moses'), (gloss: 'Musa', also: 'Moses'));
      expect(matchedMeaning(dictionary.search('musa').first, 'musa').also, isEmpty);
    });

    test('the other glosses of the root, never twice', () {
      final amn = root('أمن');
      for (final lemma in repo.lemmasOfRoot(amn)) {
        final others = otherGlosses(dictionary, amn, lemma).split(', ');
        expect(others.length, 2);
        expect({...others, lemma.gloss.trim()}.length, 3);
      }
    });

    test('words without a root have rows of their own', () {
      final matches = dictionary.search('جهنم');
      final rows = DictionaryRows.results(matches, query: 'جهنم', rowHeight: 68).table.rows;
      final row = rows.first as WordRow;
      expect(foldArabic(row.lemma.text), 'جهنم');
      expect(wordFigures(row.lemma), '77× · proper noun');
      expect(rows.length, matches.length);
      expect(resultCount(matches.take(1).toList()), '1 word');
      expect(resultCount([RootMatch(root('أمن'), RootMatchKind.root), ...matches.take(1)]),
          '1 root · 1 word');
      expect(resultCount(const []), '0 roots');
    });
  });

  group('the words around a place', () {
    ({int from, int to}) around(int at, int length, {double max = 1000, double width = 10}) =>
        wordsAround(at, length, widthOf: (_) => width, maxWidth: max);

    test('two before and two after; at an end the other side gets more', () {
      expect(around(5, 20), (from: 3, to: 7));
      expect(around(0, 20), (from: 0, to: 4));
      expect(around(1, 20), (from: 0, to: 4));
      expect(around(19, 20), (from: 15, to: 19));
      expect(around(1, 3), (from: 0, to: 2));
      expect(around(0, 1), (from: 0, to: 0));
    });

    test('never wider than there is room, but always the word itself', () {
      expect(around(5, 20, max: 35), (from: 4, to: 6));
      expect(around(5, 20, max: 5), (from: 5, to: 5));
      // A long word before it does not stop the words after it.
      final (:from, :to) = wordsAround(
        5,
        20,
        widthOf: (i) => i == 4 ? 90 : 10,
        maxWidth: 60,
      );
      expect((from, to), (5, 9));
    });

    test('only signs around a word are left out', () async {
      String plain(Word word) => repo.uthmani.plainTextOf(word).text;
      Future<void> check(int s, int a, int w, String sign) async {
        final word = await repo.wordAt(WordLoc(s, a, w));
        expect(word.text, contains(sign));
        expect(plain(word), word.text.replaceAll(sign, '').trim());
      }

      await check(2, 26, 1, '۞');
      await check(75, 27, 2, '\u06DC'); // a pause sign after a space
      final yabsut = await repo.wordAt(const WordLoc(2, 245, 14));
      expect(yabsut.text, contains('\u06DC')); // this seen belongs to the word
      expect(plain(yabsut), yabsut.text);
      for (final surah in [2, 7, 18]) {
        for (final ayah in (await repo.surah(surah)).ayahs) {
          for (final word in ayah.words) {
            final text = plain(word);
            expect(stripMarks(text), stripMarks(word.text).replaceAll('۞', '').trim());
          }
        }
      }
    });
  });

  test('places of a word by surah', () async {
    final believed = repo.lemmasOfRoot(root('أمن')).first;
    final table = occurrenceTable(
      await repo.occurrences(believed),
      surahHeight: 44,
      placeHeight: 88,
    );
    final surahs = table.rows.whereType<SurahRow>().toList();
    final places = table.rows.whereType<PlaceRow>().toList();
    expect(places.length, 537);
    expect(surahs.fold(0, (sum, s) => sum + s.count), 537);
    expect(surahs.map((s) => s.surah).toSet().length, surahs.length);
    expect(table.extent, 537 * 88 + surahs.length * 44);
    expect((table.rows.first as SurahRow).surah, 2);
    expect((table.rows[1] as PlaceRow).loc, const WordLoc(2, 3, 2));
    var surah = 0;
    for (final row in table.rows) {
      switch (row) {
        case SurahRow():
          surah = row.surah;
        case PlaceRow(:final loc):
          expect(loc.surah, surah);
      }
    }
    expect(lemmaFacts(believed), 'Verb · Family IV');
    expect(otherFamilyAt(believed, const WordLoc(2, 3, 2)), isEmpty);
    final whispered = repo.lemmasOfRoot(root('وسوس')).first;
    expect(lemmaFacts(whispered), 'Verb · Outside the ten families');
  });

  group('screen', () {
    Finder letter(String l) =>
        find.descendant(of: find.byType(LetterStrip), matching: find.text(l));
    double offset(WidgetTester tester) => tester
        .state<ScrollableState>(
          find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)),
        )
        .position
        .pixels;

    testWidgets('a letter jumps, also the last one; only visible rows exist', (tester) async {
      final env = await ShotEnv.load(tester);
      final rows = DictionaryRows.alphabetical(
        RootDictionary.of(env.repo),
        rowHeight: 68,
        letterHeight: 52,
      );
      await pumpShot(
        tester,
        AppFrame(repo: env.repo, store: env.store, child: const DictionaryScreen()),
        ShotSize.phone,
      );
      for (final l in ['ك', 'ي', 'ب']) {
        await tester.ensureVisible(letter(l));
        await tester.pump();
        await tester.tap(letter(l));
        await settle(tester);
        final strip = tester.widget<LetterStrip>(find.byType(LetterStrip));
        expect(strip.letters[strip.current.value], l);
        expect(find.byType(RootListRow).evaluate().length, lessThan(25));
        if (l != 'ي') expect(offset(tester), rows.offsetOfLetter(strip.current.value));
      }
    });

    testWidgets('a row follows the store', (tester) async {
      final env = await ShotEnv.load(tester, empty: true);
      await pumpShot(
        tester,
        AppFrame(repo: env.repo, store: env.store, child: const DictionaryScreen()),
        ShotSize.phone,
      );
      expect(find.text('1× · 1 word'), findsWidgets);
      expect(find.textContaining('collected'), findsNothing);
      final r = RootDictionary.of(env.repo).alphabetical.first;
      env.store.collect(env.repo.lemmasOfRoot(r).first);
      await tester.pump();
      expect(find.text('1× · 1 word · 1 collected'), findsOneWidget);
    });

    testWidgets('keyboard: slash, arrows, Enter, Esc', (tester) async {
      final env = await ShotEnv.load(tester);
      final nav = RecordingAppNav();
      await pumpShot(
        tester,
        AppFrame(repo: env.repo, store: env.store, nav: nav, child: const DictionaryScreen()),
        ShotSize.desktop,
      );
      final field = tester.widget<TextField>(find.byType(TextField));
      await tester.sendKeyEvent(LogicalKeyboardKey.slash, character: '/');
      await tester.pump();
      expect(field.focusNode!.hasFocus, isTrue);
      await settle(tester, frames: 30); // the search index
      await tester.enterText(find.byType(TextField), 'believ');
      await tester.pump();
      expect(find.text('5 roots'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(nav.calls, ['openRoot أمن']);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(field.controller!.text, isEmpty);
      expect(find.text('1,651 roots'), findsOneWidget);
      // Far enough to scroll.
      for (var i = 0; i < 20; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      }
      await tester.pump();
      expect(offset(tester), greaterThan(0));
    });

    testWidgets('clearing by the cross and by the link', (tester) async {
      final env = await ShotEnv.load(tester);
      await pumpShot(
        tester,
        AppFrame(repo: env.repo, store: env.store, child: const DictionaryScreen()),
        ShotSize.phone,
      );
      await tester.enterText(find.byType(TextField), 'أمن');
      await tester.pump();
      expect(find.byType(LetterStrip), findsNothing);
      await tester.tap(find.bySemanticsLabel('Clear search'));
      await tester.pump();
      expect(find.byType(LetterStrip), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'xyz');
      await tester.pump();
      expect(find.text('No root or word matches.'), findsOneWidget);
      await tester.tap(find.text('Clear search'));
      await tester.pump();
      expect(find.byType(LetterStrip), findsOneWidget);
    });

    testWidgets('coming back from a root and from a search restores the place', (tester) async {
      final env = await ShotEnv.load(tester);
      await pumpShot(tester, MufradatApp(repo: env.repo, store: env.store), ShotSize.phone);
      await tester.tap(find.text('Dictionary'));
      await settle(tester);
      await tester.drag(find.byType(ListView), const Offset(0, -900));
      await settle(tester);
      final before = offset(tester);
      expect(before, greaterThan(500));
      await tester.tap(find.byType(RootListRow).at(4));
      await settle(tester);
      expect(find.byType(DictionaryScreen), findsNothing);
      tester.state<NavigatorState>(find.byType(Navigator).last).pop();
      await settle(tester);
      expect(offset(tester), before);

      await tester.enterText(find.byType(TextField), 'believ');
      await settle(tester);
      await tester.tap(find.byType(RootListRow).first);
      await settle(tester);
      tester.state<NavigatorState>(find.byType(Navigator).last).pop();
      await settle(tester);
      expect(find.text('5 roots'), findsOneWidget);
      expect(tester.testTextInput.isVisible, isFalse);
      await tester.tap(find.bySemanticsLabel('Clear search'));
      await settle(tester);
      expect(offset(tester), before);
      await tester.tap(find.text('Most used'));
      await settle(tester);
      expect(offset(tester), 0);
      await tester.tap(find.text('A to Z'));
      await settle(tester);
      expect(offset(tester), before);
    });

    testWidgets('a place shows its reference first and opens in the reader', (tester) async {
      final env = await ShotEnv.load(tester);
      final nav = RecordingAppNav();
      final lemma = env.repo.lemmasOfRoot(env.repo.rootByLetters('أمن')!).first;
      await pumpShot(
        tester,
        AppFrame(
          repo: env.repo,
          store: env.store,
          nav: nav,
          child: OccurrencesPage(lemma: lemma),
        ),
        ShotSize.phone,
      );
      await settle(tester, frames: 40);
      expect(find.text('537 places in the Quran'), findsOneWidget);
      await tester.tap(find.text('2:3\u2002believe'));
      await tester.tap(find.bySemanticsLabel('Open root page, أ م ن'));
      expect(nav.calls, ['openInReader 2:3:2', 'openRoot أمن']);

      // Far down: not loaded in the first frame, same positions afterwards.
      tester
          .state<ScrollableState>(
            find.descendant(of: find.byType(CustomScrollView), matching: find.byType(Scrollable)),
          )
          .position
          .jumpTo(20000);
      await tester.pump();
      final reference = find.textContaining(RegExp(r'^\d+:\d+$')).at(2);
      final label = (tester.widget<Text>(reference).textSpan! as TextSpan).text!;
      final top = tester.getTopLeft(reference);
      await settle(tester, frames: 40);
      expect(find.textContaining(RegExp(r'^\d+:\d+$')), findsNothing);
      expect(tester.getTopLeft(find.textContaining('$label\u2002').first), top);
    });

    testWidgets('a place shows the ayah around the word, the word in full ink', (tester) async {
      final env = await ShotEnv.load(tester);
      final lemma = env.repo.lemmasOfRoot(env.repo.rootByLetters('أمن')!).first;
      final words = env.repo.surahIfLoaded(2)!.ayah(3).words;
      final phrase = words.take(3).map((word) => word.text).join(' ');
      for (final size in [ShotSize.phone, ShotSize.tablet]) {
        await pumpShot(
          tester,
          AppFrame(
            repo: env.repo,
            store: env.store,
            child: OccurrencesPage(lemma: lemma),
          ),
          size,
        );
        await settle(tester, frames: 40);
        final line = find.textContaining(phrase, findRichText: true);
        expect(line, findsOneWidget);
        final spans = (tester.widget<RichText>(line).text as TextSpan).children!.single as TextSpan;
        final ink = {
          for (final span in spans.children!.cast<TextSpan>())
            if (span.text != ' ') span.text: span.style!.color,
        };
        expect(ink.length, 5);
        final color = AppColors.of(tester.element(line));
        expect(ink.remove(words[1].text), color.t1);
        expect(ink.values.toSet(), {color.t3});
        expect(
          find.textContaining('Who believe in the unseen'),
          size == ShotSize.phone ? findsNothing : findsOneWidget,
        );
      }
    });

    group('in Madinah', () {
      Future<void> pump(WidgetTester tester, ShotEnv env, Widget page, ShotSize size) async {
        await pumpShot(
          tester,
          AppFrame(key: UniqueKey(), repo: env.repo, store: env.store, child: page),
          size,
        );
        await settle(tester, frames: 40);
      }

      testWidgets('dictionary words change their font, roots and letters do not', (tester) async {
        final env = await ShotEnv.load(tester, font: ArabicFont.madinah);
        final script = env.repo.scriptIfLoaded(ArabicFont.madinah)!;
        await pump(tester, env, const DictionaryScreen(), ShotSize.phone);
        expectDrawnIn(script, tester, []);
        expect(drawnArabic(tester)[ArabicFont.amiri.family], contains('أ ب ب'));
        final hell = env.repo.lemmas.firstWhere((l) => foldArabic(l.text) == foldArabic('جهنم'));
        final believed = env.repo.lemmasOfRoot(env.repo.rootByLetters('أمن')!).first;
        for (final (query, lemma) in [('يؤمنون', believed), ('جهنم', hell)]) {
          await tester.enterText(find.byType(TextField), query);
          await tester.pump();
          expectDrawnIn(script, tester, [script.spell(lemma.text)]);
        }
      });

      testWidgets('the words around a place have the text of their font', (tester) async {
        final env = await ShotEnv.load(tester, font: ArabicFont.madinah);
        final script = env.repo.scriptIfLoaded(ArabicFont.madinah)!;
        // Under a sukun, which the two fonts write with different code points.
        final lemma = env.repo.lemmaByKey('أَنفَقَ|نفق')!;
        for (final size in [ShotSize.phone, ShotSize.tablet]) {
          await pump(tester, env, OccurrencesPage(lemma: lemma), size);
          final words = env.repo.surahIfLoaded(2)!.ayah(3).words;
          expect(words.last.lemmaId, lemma.id);
          final line = find.textContaining(
            words.skip(3).map((word) => word.text).join(' '),
            findRichText: true,
          );
          final color = AppColors.of(tester.element(line));
          final spans = (tester.widget<RichText>(line).text as TextSpan).children!.single;
          expect(
            [
              for (final span in (spans as TextSpan).children!.cast<TextSpan>())
                if (span.text != ' ') (span.text, span.style!.color),
            ],
            [
              for (final word in words.skip(3))
                (script.plainTextOf(word).text, word == words.last ? color.t1 : color.t3),
            ],
          );
          // Nothing on the page has the text of one font in the other.
          final all = {
            script.spell(lemma.text).text,
            for (var s = 1; s <= 114; s++)
              for (final ayah in env.repo.surahIfLoaded(s)?.ayahs ?? const <Ayah>[])
                for (final word in ayah.words) script.plainTextOf(word).text,
          };
          final drawn = drawnArabic(tester);
          expect(all, containsAll(drawn.remove(script.font.family)!));
          expect(drawn.values.single.where((text) => stripMarks(text) != text), isEmpty);
        }
      });

      testWidgets('rows are as high as in Amiri, and the words stand where they stood', (
        tester,
      ) async {
        /// Rows and words by their place, each word by its box, its baseline and
        /// its right edge.
        Future<List<Object>> places(ArabicFont font, Widget Function(QuranRepo) page, String query,
            ShotSize size) async {
          final env = await ShotEnv.load(tester, font: font);
          await pump(tester, env, page(env.repo), size);
          if (query.isNotEmpty) {
            await tester.enterText(find.byType(TextField), query);
            await tester.pump();
          }
          final rows = find.byType(ListRowFrame);
          expect(rows, findsWidgets);
          return [
            for (var i = 0; i < rows.evaluate().length; i++) tester.getRect(rows.at(i)),
            for (final element in find.byType(RichText).evaluate())
              if (hasArabic((element.widget as RichText).text.toPlainText()))
                () {
                  final box = element.renderObject! as RenderParagraph;
                  final rect = box.localToGlobal(Offset.zero) & box.size;
                  final baseline = box.computeDryBaseline(
                    const BoxConstraints(),
                    TextBaseline.alphabetic,
                  );
                  return (
                    rect.top.toStringAsFixed(1),
                    rect.bottom.toStringAsFixed(1),
                    rect.right.toStringAsFixed(1),
                    baseline.toStringAsFixed(1),
                  );
                }(),
          ];
        }

        for (final size in [ShotSize.phone, ShotSize.tablet]) {
          for (final (page, query) in <(Widget Function(QuranRepo), String)>[
            ((_) => const DictionaryScreen(), 'امن'),
            ((_) => const DictionaryScreen(), 'جهنم'),
            ((repo) => OccurrencesPage(lemma: repo.lemmaByKey('أَنفَقَ|نفق')!), ''),
          ]) {
            expect(
              await places(ArabicFont.madinah, page, query, size),
              await places(ArabicFont.amiri, page, query, size),
              reason: '$query $size',
            );
          }
        }
      });
    });

    testWidgets('a place of another family says so, and so does the header', (tester) async {
      final env = await ShotEnv.load(tester);
      final lemma = env.repo.lemmaByKey('تَمارَ|مري')!;
      for (final size in [ShotSize.phone, ShotSize.tablet]) {
        await pumpShot(
          tester,
          AppFrame(
            repo: env.repo,
            store: env.store,
            child: OccurrencesPage(lemma: lemma),
          ),
          size,
        );
        await settle(tester, frames: 40);
        expect(find.text('Verb · Family VI'), findsOneWidget);
        expect(find.text('2 places are family III'), findsOneWidget);
        // 42:18 and 53:12, but not 53:55 and 54:36.
        final marked = find.textContaining('Family III', findRichText: true);
        expect(marked, findsNWidgets(2));
        expect(find.textContaining('42:18', findRichText: true).evaluate().single.widget,
            marked.evaluate().first.widget);
      }
    });

    testWidgets('the word of the header ends where the list ends', (tester) async {
      final env = await ShotEnv.load(tester);
      final lemma = env.repo.lemmasOfRoot(env.repo.rootByLetters('أمن')!).first;
      for (final (size, mark) in [(ShotSize.phone, MarkSize.sm), (ShotSize.tablet, MarkSize.lg)]) {
        await pumpShot(
          tester,
          AppFrame(
            repo: env.repo,
            store: env.store,
            child: OccurrencesPage(lemma: lemma),
          ),
          size,
        );
        final line = tester.getTopRight(find.byType(Hairline).first).dx;
        expect(tester.getTopRight(find.text(lemma.text)).dx, line);
        expect(tester.getTopRight(find.byType(LemmaMark)).dx, line);
        expect(tester.widget<LemmaMark>(find.byType(LemmaMark)).size, mark);
      }
    });

    testWidgets('a fling reads no surah until it slows down', (tester) async {
      await ShotEnv.load(tester);
      final repo = (await tester.runAsync(QuranRepo.load))!;
      final store = (await tester.runAsync(
        () => UserStore.open(repo: repo, storage: MemoryStorage(), autosave: false),
      ))!;
            final allah = repo.lemmasOfRoot(repo.rootByLetters('أله')!).first;
      await pumpShot(
        tester,
        AppFrame(repo: repo, store: store, child: OccurrencesPage(lemma: allah)),
        ShotSize.phone,
      );
      await settle(tester, frames: 40);
      int loaded() => [
        for (var n = 1; n <= 114; n++)
          if (repo.surahIfLoaded(n) != null) n,
      ].length;
      final position = tester
          .state<ScrollableState>(
            find.descendant(of: find.byType(CustomScrollView), matching: find.byType(Scrollable)),
          )
          .position;
      // Where the surahs are short.
      position.jumpTo(position.maxScrollExtent - 12000);
      await settle(tester, frames: 40);
      final before = loaded();
      final start = position.pixels;
      await tester.fling(find.byType(CustomScrollView), const Offset(0, -600), 20000);
      for (var i = 0; i < 8; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 30));
      }
      expect(position.pixels, greaterThan(start + 1000));
      expect(loaded(), before);
      // At rest every row on screen has its words.
      await settle(tester, frames: 120);
      expect(position.isScrollingNotifier.value, isFalse);
      await settle(tester, frames: 20);
      expect(loaded(), greaterThan(before));
      expect(find.textContaining(RegExp(r'^\d+:\d+$')), findsNothing);
    });

    testWidgets('a result shows the word it was found through', (tester) async {
      final env = await ShotEnv.load(tester);
      final nav = RecordingAppNav();
      await pumpShot(
        tester,
        AppFrame(repo: env.repo, store: env.store, nav: nav, child: const DictionaryScreen()),
        ShotSize.phone,
      );
      await settle(tester, frames: 30); // the search index
      await tester.enterText(find.byType(TextField), 'يؤمنون');
      await tester.pump();
      expect(find.text('1 root'), findsOneWidget);
      expect(find.text('آمَنَ'), findsOneWidget);
      expect(find.textContaining('believed'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'جهنم');
      await tester.pump();
      expect(find.text('77× · proper noun'), findsOneWidget);
      await tester.tap(find.byType(WordListRow));
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(nav.calls.map(foldArabic).toSet(), {foldArabic('openOccurrences جهنم')});
      expect(nav.calls.length, 2);
    });

    testWidgets('a long gloss does not hide the English word that was found', (tester) async {
      final env = await ShotEnv.load(tester);
      for (final (width, scale) in [(390.0, 1.0), (320.0, 1.3)]) {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 1600);
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          AppFrame(
            key: UniqueKey(),
            repo: env.repo,
            store: env.store,
            child: const DictionaryScreen(),
          ),
        );
        await settle(tester, frames: 30);
        await tester.enterText(find.byType(TextField), 'believ');
        await tester.pump();
        expect(tester.takeException(), isNull);
        final also = find.text(', also “believe”');
        expect(also, findsWidgets);
        if (scale > 1) continue;
        for (final element in also.evaluate()) {
          final text = find.descendant(
            of: find.byWidget(element.widget),
            matching: find.byType(RichText),
          );
          expect(tester.renderObject<RenderParagraph>(text).didExceedMaxLines, isFalse);
        }
      }
    });

    testWidgets('what was typed before the index was there is searched again', (tester) async {
      await ShotEnv.load(tester);
      final repo = (await tester.runAsync(QuranRepo.load))!;
      final store = (await tester.runAsync(
        () => UserStore.open(repo: repo, storage: MemoryStorage(), autosave: false),
      ))!;
      await tester.pumpWidget(
        AppFrame(repo: repo, store: store, child: const DictionaryScreen()),
      );
      expect(RootDictionary.of(repo).searchReady.value, isFalse);
      await tester.enterText(find.byType(TextField), 'سنستدرجهم');
      await tester.pump();
      // Not "nothing": it does not know yet.
      expect(find.byType(RootListRow), findsNothing);
      expect(find.byType(EmptyState), findsNothing);
      await settle(tester, frames: 40);
      expect(find.byType(RootListRow), findsOneWidget);
    });

    testWidgets('a hidden dictionary does not follow the store until it is back', (tester) async {
      final env = await ShotEnv.load(tester, empty: true);
      final root = env.repo.rootByLetters('أبب')!;
      Widget app({required bool shown}) => AppFrame(
        repo: env.repo,
        store: env.store,
        child: TickerMode(enabled: shown, child: const DictionaryScreen()),
      );
      await tester.pumpWidget(app(shown: true));
      await settle(tester, frames: 30); // the search index
      await tester.enterText(find.byType(TextField), 'zebra');
      await tester.pump();
      expect(find.byType(EmptyState), findsOneWidget);
      await tester.pumpWidget(app(shown: false));
      env.store.setRootNote(root, 'zebra grass');
      await tester.pump();
      expect(find.byType(RootListRow), findsNothing);
      await tester.pumpWidget(app(shown: true));
      expect(find.text('zebra grass'), findsOneWidget);
    });

    testWidgets('all letters are within reach of a mouse', (tester) async {
      final env = await ShotEnv.load(tester);
      Future<void> pump(Size size) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          AppFrame(
            key: UniqueKey(),
            repo: env.repo,
            store: env.store,
            child: const DictionaryScreen(),
          ),
        );
        await settle(tester);
      }

      // Two rows, nothing hidden.
      for (final width in [640.0, 834.0, 1194.0]) {
        await pump(Size(width, 800));
        for (final l in arabicAlphabet) {
          final box = tester.getRect(letter(l));
          expect(box.left, greaterThan(0), reason: '$l at $width');
          expect(box.right, lessThan(width), reason: '$l at $width');
        }
        await tester.tap(letter('ي'));
        await tester.pump();
        expect(tester.widget<LetterStrip>(find.byType(LetterStrip)).current.value, 27);
      }

      // One row: by wheel and by dragging. Also in a low window.
      for (final size in [const Size(400, 800), const Size(844, 390)]) {
        await pump(size);
        expect(tester.getSize(find.byType(LetterStrip)).height, 44);
        final at = tester.getCenter(find.byType(LetterStrip));
        expect(tester.getRect(letter('ي')).left, lessThan(0));
        final mouse = TestPointer(1, PointerDeviceKind.mouse)..hover(at);
        await tester.sendEventToBinding(mouse.scroll(const Offset(0, 2000)));
        await tester.pump();
        expect(tester.getRect(letter('ي')).left, greaterThan(0));
        await tester.sendEventToBinding(mouse.scroll(const Offset(0, -2000)));
        await tester.pump();
        expect(tester.getRect(letter('أ')).right, lessThan(size.width));
        await tester.dragFrom(at, const Offset(900, 0), kind: PointerDeviceKind.mouse);
        await settle(tester);
        expect(tester.getRect(letter('ي')).left, greaterThan(0));
      }
    });

    testWidgets('with large text the Arabic stays in the middle of its row', (tester) async {
      final env = await ShotEnv.load(tester);
      Future<double> gap(double scale) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await pumpShot(
          tester,
          AppFrame(
            key: UniqueKey(),
            repo: env.repo,
            store: env.store,
            child: const DictionaryScreen(),
          ),
          ShotSize.phone,
        );
        final row = find.byType(RootListRow).first;
        final arabic = find.descendant(of: row, matching: find.byType(ArabicText));
        return tester.getCenter(arabic).dy - tester.getCenter(row).dy;
      }

      expect(await gap(1.3), closeTo(await gap(1), 0.01));
    });

    testWidgets('no overflow in narrow windows with large text', (tester) async {
      final env = await ShotEnv.load(tester);
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 1;
      final long = env.repo.lemmas.reduce((a, b) => a.text.length >= b.text.length ? a : b);
      for (final width in [320.0, 600.0, 760.0, 1280.0]) {
        tester.view.physicalSize = Size(width, 700);
        for (final page in <Widget>[const DictionaryScreen(), OccurrencesPage(lemma: long)]) {
          await tester.pumpWidget(
            AppFrame(key: UniqueKey(), repo: env.repo, store: env.store, child: page),
          );
          await settle(tester);
          expect(tester.takeException(), isNull);
        }
      }
    });
  });
}
