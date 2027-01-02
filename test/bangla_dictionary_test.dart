import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/features/dictionary/dictionary_rows.dart';
import 'package:mufradat/features/dictionary/dictionary_screen.dart';
import 'package:mufradat/features/dictionary/list_parts.dart';
import 'package:mufradat/features/dictionary/occurrence_rows.dart';
import 'package:mufradat/features/dictionary/occurrences_page.dart';
import 'package:mufradat/features/dictionary/root_list_row.dart';
import 'package:mufradat/l10n/l10n.dart';
import 'package:mufradat/ui/shell/shell.dart';

import 'support/bangla.dart';
import 'support/shots.dart';

/// The Dictionary and the places of a word in Bangla (docs/design/l10n.md),
/// and both while the language changes under them. Look at the pictures in
/// `test/shots/out`.

/// The smallest phone at the largest text, a tablet, and a desktop, where the
/// list stands beside the pane.
const _windows = [
  (name: 'phone', size: ShotSize.phone, width: 360.0, scale: 1.3),
  (name: 'tablet', size: ShotSize.tablet, width: null, scale: 1.0),
  (name: 'desktop', size: ShotSize.desktop, width: null, scale: 1.0),
];

typedef _Window = ({String name, ShotSize size, double? width, double scale});

Future<void> _open(
  WidgetTester tester,
  ShotEnv env,
  Widget page,
  _Window window, [
  Brightness brightness = Brightness.light,
]) async {
  tester.platformDispatcher.textScaleFactorTestValue = window.scale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await pumpShot(
    tester,
    AppFrame(repo: env.repo, store: env.store, brightness: brightness, child: page),
    window.size,
  );
  if (window.width case final width?) {
    tester.view.physicalSize = Size(width, 780) * window.size.pixelRatio;
  }
  await settle(tester, frames: 30); // the search index, the ayahs
}

Finder _texts(Finder within) => find.descendant(of: within, matching: find.byType(RichText));

String _plain(Element element) => (element.widget as RichText).text.toPlainText();

/// As `expectNothingCut`, but for the words of the Quran data in a line of
/// their own, which an ellipsis may end in either language.
void _expectWhole(WidgetTester tester, Finder within, {required bool Function(Element) mayEnd}) {
  final texts = _texts(within);
  expect(texts, findsWidgets);
  for (final element in texts.evaluate()) {
    final box = element.renderObject! as RenderParagraph;
    if (mayEnd(element)) continue;
    expect(box.didExceedMaxLines, isFalse, reason: 'cut: "${_plain(element)}"');
    expect(
      box.size.width,
      greaterThanOrEqualTo(
        box.softWrap ? box.getMinIntrinsicWidth(double.infinity) - 1 : box.textSize.width - 1,
      ),
      reason: 'too wide: "${_plain(element)}"',
    );
  }
}

/// On the Dictionary only the meanings of a row may end in an ellipsis.
void _expectDictionaryWhole(WidgetTester tester) {
  final titles = {for (final row in tester.widgetList<ListRow>(find.byType(ListRow))) row.title};
  final meanings = _texts(find.byWidgetPredicate(titles.contains)).evaluate().toSet();
  _expectWhole(tester, find.byType(DictionaryScreen), mayEnd: meanings.contains);
}

/// On the places of a word only the reference with its gloss and the
/// translation may.
void _expectPlacesWhole(WidgetTester tester, QuranRepo repo) {
  final translations = {
    for (var s = 1; s <= 114; s++)
      for (final ayah in repo.surahIfLoaded(s)?.ayahs ?? const <Ayah>[]) ayah.translation,
  };
  _expectWhole(
    tester,
    find.byType(OccurrencesPage),
    mayEnd: (element) =>
        _plain(element).contains('\u2002') || translations.contains(_plain(element)),
  );
}

/// The kinds of word are the grammar's texts, and the user's own notes are as
/// they were written.
Set<String> _notOurs(WidgetTester tester, ShotEnv env) => {
  for (final row in tester.widgetList<WordListRow>(find.byType(WordListRow)))
    wordFigures(row.row.lemma),
  for (final root in env.repo.roots) env.store.rootNote(root),
};

void _expectBanglaDictionary(WidgetTester tester, ShotEnv env, {Set<String> except = const {}}) {
  expect(
    latinTexts(
      tester,
      within: find.byType(DictionaryScreen),
      except: {..._notOurs(tester, env), ...except},
    ),
    isEmpty,
  );
  _expectDictionaryWhole(tester);
}

Lemma _believe(QuranRepo repo) => repo.lemmasOfRoot(repo.rootByLetters('أمن')!).first;

ScrollPosition _position(WidgetTester tester, Type list) => tester
    .state<ScrollableState>(
      find.descendant(of: find.byType(list), matching: find.byType(Scrollable)),
    )
    .position;

/// The rows of the dictionary that are built, by root or word.
List<String> _listed(WidgetTester tester) => [
  for (final row in tester.widgetList<RootListRow>(find.byType(RootListRow))) row.row.root.letters,
  for (final row in tester.widgetList<WordListRow>(find.byType(WordListRow))) row.row.lemma.text,
];

/// What those rows say.
List<String> _said(WidgetTester tester) => [
  for (final row in tester.widgetList<ListRow>(find.byType(ListRow)))
    for (final element in _texts(find.byWidget(row.title)).evaluate()) _plain(element),
];

Future<void> _choose(WidgetTester tester, ShotEnv env, AppLanguage language) async {
  env.store.updateSettings((s) => s.copyWith(language: language));
  await dataIn(tester, env.repo, language);
  await settle(tester);
}

void main() {
  for (final window in _windows) {
    for (final brightness in Brightness.values) {
      final name = '${window.name}-${brightness.name}';

      shotTest('bn dictionary $name', (tester) async {
        final env = await ShotEnv.load(tester, language: AppLanguage.bn);
        await _open(tester, env, const DictionaryScreen(), window, brightness);
        expect(find.text('অভিধান'), findsOneWidget);
        expect(find.text('আরবি, অর্থ বা মূল'), findsOneWidget);
        expect(find.bySemanticsLabel('অক্ষর أ'), findsWidgets);
        expect(find.textContaining('টি মূল'), findsWidgets);
        _expectBanglaDictionary(tester, env);
        await snap(tester, 'bn-dictionary-$name');

        await tester.tap(find.text('বেশি ব্যবহৃত'));
        await settle(tester);
        _expectBanglaDictionary(tester, env);
        await snap(tester, 'bn-dictionary-most-used-$name');
      });

      shotTest('bn search $name', (tester) async {
        final env = await ShotEnv.load(tester, language: AppLanguage.bn);
        await _open(tester, env, const DictionaryScreen(), window, brightness);
        for (final (file, query, root) in [
          ('bangla', 'বিশ্বাস', 'أمن'),
          ('bangla-word', 'জাহান্নাম', null),
          ('english', 'spend', 'نفق'),
          ('english-name', 'moses', null),
          ('arabic', 'يؤمنون', 'أمن'),
          ('particle', 'من', null),
        ]) {
          await tester.enterText(find.byType(TextField), query);
          await settle(tester);
          expect(find.byType(ListRow), findsWidgets, reason: query);
          if (root != null) expect(_listed(tester), contains(root), reason: query);
          // The meanings are Bangla, also where English was typed.
          final english = _said(tester).where((t) => t.contains('“')).toSet();
          _expectBanglaDictionary(tester, env, except: english);
          expect(_said(tester).join(), matches(RegExp('[\u0980-\u09FF]')), reason: query);
          await snap(tester, 'bn-dictionary-search-$file-$name');
        }
        await tester.enterText(find.byType(TextField), 'xyz');
        await settle(tester);
        expect(find.text('কোনো মূল নেই'), findsOneWidget); // the count line
        expect(find.text('কোনো মূল বা শব্দ মেলেনি।'), findsOneWidget);
        expect(find.text('লেখা মুছুন'), findsOneWidget);
        _expectBanglaDictionary(tester, env);
        await snap(tester, 'bn-dictionary-search-none-$name');
      });

      shotTest('bn places $name', (tester) async {
        final env = await ShotEnv.load(tester, language: AppLanguage.bn);
        final lemma = _believe(env.repo);
        await _open(tester, env, OccurrencesPage(lemma: lemma), window, brightness);
        expect(find.text('কুরআনে ৫৩৭টি জায়গায় আছে'), findsOneWidget);
        expect(find.text('ফিরে যান'), findsOneWidget);
        expect(find.textContaining('২:৩\u2002', findRichText: true), findsOneWidget);
        void check() {
          expect(
            latinTexts(
              tester,
              within: find.byType(OccurrencesPage),
              // The kind of word and its family are the grammar's texts.
              except: {lemmaFacts(lemma)},
            ),
            isEmpty,
          );
          _expectPlacesWhole(tester, env.repo);
        }

        check();
        await snap(tester, 'bn-places-$name');
        _position(tester, CustomScrollView).jumpTo(2400);
        await settle(tester, frames: 30);
        check();
        await snap(tester, 'bn-places-scrolled-$name');
      });
    }
  }

  shotTest('what a screen reader says of a row is Bangla', (tester) async {
    final env = await ShotEnv.load(tester, language: AppLanguage.bn);
    // A note would stand in place of the meanings.
    env.store.setRootNote(env.repo.rootByLetters('أمن')!, '');
    await _open(tester, env, const DictionaryScreen(), _windows[1]);
    await tester.enterText(find.byType(TextField), 'أمن');
    await settle(tester);
    final label = tester.widget<ListRow>(find.byType(ListRow).first).semanticLabel!;
    expect(label, startsWith('أ م ن। '));
    expect(label, contains('৮৭৯ বার, ১৪টি শব্দ, '));
    expect(label, endsWith('মূল জানা।'));
    expect(label, isNot(matches(RegExp('[A-Za-z0-9×·]|।।|\\.'))));
  });

  group('the language changes under an open screen', () {
    for (final (typed, query) in [('English', 'believ'), ('a letter', 'ق')]) {
      shotTest('a search for $typed stays where it is', (tester) async {
        final env = await ShotEnv.load(tester);
        await _open(tester, env, const DictionaryScreen(), _windows[1]);
        // Low enough that a few results already scroll.
        tester.view.physicalSize = const Size(390, 400) * tester.view.devicePixelRatio;
        await tester.enterText(find.byType(TextField), query);
        await settle(tester);
        await tester.drag(find.byType(ListView), const Offset(0, -60));
        await settle(tester);
        final state = tester.state(find.byType(DictionaryScreen));
        final offset = _position(tester, ListView).pixels;
        expect(offset, greaterThan(0));
        final listed = _listed(tester);
        final said = _said(tester);

        await _choose(tester, env, AppLanguage.bn);
        expect(tester.state(find.byType(DictionaryScreen)), same(state));
        expect(_position(tester, ListView).pixels, offset);
        expect(_listed(tester), listed);
        expect(_said(tester), isNot(said));
        _expectBanglaDictionary(
          tester,
          env,
          except: _said(tester).where((t) => t.contains('“')).toSet(),
        );

        await _choose(tester, env, AppLanguage.en);
        expect(_position(tester, ListView).pixels, offset);
        expect(_listed(tester), listed);
        expect(_said(tester), said);
      });
    }

    shotTest('what a Bangla word found stays listed in English', (tester) async {
      final env = await ShotEnv.load(tester, language: AppLanguage.bn);
      await _open(tester, env, const DictionaryScreen(), _windows[1]);
      tester.view.physicalSize = const Size(390, 400) * tester.view.devicePixelRatio;
      await tester.enterText(find.byType(TextField), 'বিশ্বাস');
      await settle(tester);
      await tester.drag(find.byType(ListView), const Offset(0, -60));
      await settle(tester);
      final offset = _position(tester, ListView).pixels;
      expect(offset, greaterThan(0));
      final listed = _listed(tester);
      final said = _said(tester);

      await _choose(tester, env, AppLanguage.en);
      expect(_position(tester, ListView).pixels, offset);
      expect(_listed(tester), listed);
      expect(_said(tester), isNot(said));
      expect(find.textContaining(RegExp(r'^\d+ roots')), findsOneWidget);
      // Also when a word is collected meanwhile.
      env.store.collect(_believe(env.repo));
      await settle(tester);
      expect(_listed(tester), listed);

      await _choose(tester, env, AppLanguage.bn);
      expect(_position(tester, ListView).pixels, offset);
      expect(_listed(tester), listed);
      expect(_said(tester), said);
    });

    shotTest('the places of a word are read again, at the same scroll position', (tester) async {
      final env = await ShotEnv.load(tester);
      final lemma = _believe(env.repo);
      await _open(tester, env, OccurrencesPage(lemma: lemma), _windows[1]);
      // Down to where the places of the first surah end, so that rows of two
      // surahs are on screen.
      final all = (await tester.runAsync(() => env.repo.occurrences(lemma)))!;
      final inFirst = all.where((loc) => loc.surah == all.first.surah).length;
      _position(tester, CustomScrollView).jumpTo(inFirst * placeRowHeight - 200);
      await settle(tester, frames: 40);
      final state = tester.state(find.byType(OccurrencesPage));

      // The places on screen, by their reference lines: "2:3 ..." in English.
      List<(int, int)> places() => [
        for (final element in _texts(find.byType(ListRowFrame)).evaluate())
          if (_plain(element).split('\u2002') case [final at, _, ...])
            if (at.split(':') case [final surah, final ayah])
              (int.parse(_ascii(surah)), int.parse(_ascii(ayah))),
      ];
      Future<void> read(Iterable<(int, int)> at) async {
        for (final surah in {for (final (s, _) in at) s}) {
          await tester.runAsync(() => env.repo.surah(surah));
        }
        await settle(tester);
      }

      // Each row says the gloss and the translation in [language].
      void expectIn(List<(int, int)> at, AppLanguage language) {
        final shown = [
          for (final element in _texts(find.byType(ListRowFrame)).evaluate()) _plain(element),
        ];
        final bangla = RegExp('[\u0980-\u09FF]');
        final words = L10n.of(language).common;
        for (final (s, a) in at) {
          final ayah = env.repo.surahIfLoaded(s)!.ayah(a);
          expect(bangla.hasMatch(ayah.translation), language == AppLanguage.bn);
          expect(shown, contains(ayah.translation));
          final glosses = [
            for (final word in ayah.words)
              if (word.lemmaId == lemma.id) '${words.place(s, a)}\u2002${word.gloss.trim()}',
          ];
          expect(shown.where(glosses.contains), isNotEmpty, reason: '$s:$a');
        }
      }

      final offset = _position(tester, CustomScrollView).pixels;
      final before = places();
      expect(before.length, greaterThan(5));
      expect({for (final (s, _) in before) s}.length, greaterThan(1));
      await read(before);
      expectIn(before, AppLanguage.en);
      expect(find.text('537 places in the Quran', skipOffstage: false), findsWidgets);

      for (final language in [AppLanguage.bn, AppLanguage.en]) {
        await _choose(tester, env, language);
        await read(before);
        expect(tester.state(find.byType(OccurrencesPage)), same(state));
        expect(_position(tester, CustomScrollView).pixels, offset);
        expect(places(), before);
        expectIn(before, language);
        // The surah headings, with the number of places in each.
        final headings = [
          for (final element in _texts(find.byType(ListHeading)).evaluate())
            if (_plain(element).contains(' · ')) _plain(element),
        ];
        expect(headings, isNotEmpty);
        for (final heading in headings) {
          final latin = RegExp('[A-Za-z0-9]').hasMatch(heading);
          expect(latin, language == AppLanguage.en, reason: heading);
        }
      }
    });

    shotTest('the header of the places follows as well', (tester) async {
      final env = await ShotEnv.load(tester);
      final lemma = _believe(env.repo);
      await _open(tester, env, OccurrencesPage(lemma: lemma), _windows[1]);
      expect(find.text('537 places in the Quran'), findsOneWidget);
      expect(find.text(lemma.glossEn.trim()), findsOneWidget);
      await _choose(tester, env, AppLanguage.bn);
      expect(find.text('কুরআনে ৫৩৭টি জায়গায় আছে'), findsOneWidget);
      expect(find.text(lemma.gloss.trim()), findsOneWidget);
      expect(lemma.gloss, isNot(lemma.glossEn));
      await _choose(tester, env, AppLanguage.en);
      expect(find.text('537 places in the Quran'), findsOneWidget);
      expect(find.text(lemma.glossEn.trim()), findsOneWidget);
    });
  });
}

/// [text] with its Bangla digits as ASCII ones.
String _ascii(String text) =>
    text.replaceAllMapped(RegExp('[০-৯]'), (m) => '${m[0]!.codeUnitAt(0) - 0x09E6}');
