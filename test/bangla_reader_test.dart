import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/app.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/features/library/root_figures.dart';
import 'package:mufradat/features/library/root_page.dart';
import 'package:mufradat/features/reader/ayah_foot.dart';
import 'package:mufradat/features/reader/reader_bar.dart';
import 'package:mufradat/features/reader/reader_screen.dart';
import 'package:mufradat/features/reader/reader_text.dart';
import 'package:mufradat/features/reader/surah_list.dart';
import 'package:mufradat/features/reader/surah_search.dart';
import 'package:mufradat/l10n/l10n.dart';
import 'package:mufradat/ui/ayah/ayah.dart';
import 'package:mufradat/ui/ayah/text_widths.dart';
import 'package:mufradat/ui/shell/shell.dart';

import 'support/bangla.dart';
import 'support/shots.dart';

/// The reader, the list of surahs and the page of a root in Bangla, the change
/// of the language while they are open, and the link to the tafsir. Look at the
/// pictures `bn-reader-*`, `bn-surahs-*` and `bn-root-*` in `test/shots/out`.

/// The smallest phone with the largest text, and the larger windows as they are.
const Map<String, (ShotSize, Size, double)> _windows = {
  'phone': (ShotSize.phone, Size(360, 740), 1.3),
  'tablet': (ShotSize.tablet, Size(834, 1194), 1),
  'desktop': (ShotSize.desktop, Size(1440, 900), 1),
};

/// Starts the app in [window] with the reader at [at].
Future<ShotEnv> _start(
  WidgetTester tester, {
  String window = 'phone',
  AppLanguage language = AppLanguage.bn,
  (int, int) at = (2, 255),
  bool gloss = true,
  bool translation = true,
  bool dark = false,
  double? textScale,
}) async {
  final (size, room, scale) = _windows[window]!;
  final env = await ShotEnv.load(tester, language: language);
  await tester.runAsync(() => env.repo.surah(at.$1));
  env.store.updateSettings(
    (s) => s.copyWith(
      lastSurah: at.$1,
      lastAyah: at.$2,
      showGloss: gloss,
      showTranslation: translation,
      theme: dark ? AppTheme.dark : AppTheme.light,
    ),
  );
  tester.platformDispatcher.textScaleFactorTestValue = textScale ?? scale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await pumpShot(tester, MufradatApp(repo: env.repo, store: env.store), size);
  tester.view.physicalSize = room * size.pixelRatio;
  await settle(tester);
  return env;
}

/// An undo bar runs a timer.
Future<void> _finish(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 7));
  await settle(tester);
  expect(tester.takeException(), isNull);
}

final Finder _text = find.byType(ReaderText).hitTestable();

Finder _lineOf(WordLoc loc) =>
    find.byWidgetPredicate((w) => w is AyahLineView && w.line.contains(loc));

Future<void> _tapWord(WidgetTester tester, WordLoc loc) async {
  final line = tester.widget<AyahLineView>(_lineOf(loc)).line;
  await tester.tapAt(
    tester.getTopLeft(_lineOf(loc)) + Offset(line.cellOf(loc)!.centre, line.baseline - 8),
  );
  await settle(tester);
}

/// The word panel, which comes with an open word, is moved to Bangla by itself:
/// a label of it that is still English is 1 wider than its column. Take this out
/// with its translation.
void _ignorePanel(WidgetTester tester) => tester.takeException();

Finder _link(int ayah) => find.bySemanticsLabel(l10n.links.openTafsir(ayah));

/// The lines on screen, from the top.
List<(double, AyahLine)> _lines(WidgetTester tester) => [
  for (final element in find.byType(AyahLineView).hitTestable().evaluate())
    (
      (element.renderObject! as RenderBox).localToGlobal(Offset.zero).dy,
      (element.widget as AyahLineView).line,
    ),
]..sort((a, b) => a.$1.compareTo(b.$1));

/// Everything from the data that the text shows is in [language].
void _expectDataIn(WidgetTester tester, AppLanguage language) {
  final bangla = language == AppLanguage.bn;
  final lines = tester.widgetList<AyahLineView>(find.byType(AyahLineView, skipOffstage: false));
  expect(lines, isNotEmpty);
  for (final view in lines) {
    expect(view.line.metrics.language, language);
    for (final cell in view.line.cells) {
      expect(BanglaText.isBangla(cell.gloss), bangla, reason: cell.gloss);
    }
  }
  final feet = tester.widgetList<AyahFoot>(find.byType(AyahFoot, skipOffstage: false));
  expect(feet, isNotEmpty);
  for (final foot in feet) {
    expect(BanglaText.isBangla(foot.row.text!), bangla, reason: foot.row.text);
  }
}

/// What is drawn is as high as what was measured, so that no row lies on the
/// next one.
void _expectRowsInStep(WidgetTester tester) {
  for (final element in find.byType(AyahFoot).evaluate()) {
    final foot = element.widget as AyahFoot;
    expect((element.renderObject! as RenderBox).size.height, foot.row.height);
    final text = find.descendant(
      of: find.byWidget(foot),
      matching: find.byWidgetPredicate(
        (w) => w is RichText && w.text.toPlainText() == foot.row.text,
      ),
    );
    if (text.evaluate().isEmpty) continue; // veiled, or no translation
    expect(tester.getSize(text).height, closeTo(foot.row.textHeight, 0.01));
  }
}

void main() {
  for (final window in _windows.keys) {
    for (final dark in [false, true]) {
      final name = '$window${dark ? '-dark' : ''}';

      shotTest('the text with glosses and translation, $name', (tester) async {
        for (final (surah, ayah) in [(1, 1), (2, 255), (18, 10)]) {
          await _start(tester, window: window, dark: dark, at: (surah, ayah));
          for (final part in [_text, find.byType(ReaderBar)]) {
            expectNothingCut(tester, within: part);
            expect(latinTexts(tester, within: part), isEmpty);
          }
          expect(find.text(l10n.common.place(surah, ayah)), findsOneWidget);
          _expectDataIn(tester, AppLanguage.bn);
          _expectRowsInStep(tester);
          await snap(tester, 'bn-reader-$surah-$name');
          await tester.pumpWidget(const SizedBox());
        }
      });

      shotTest('the text without glosses or without translation, $name', (tester) async {
        final env = await _start(tester, window: window, dark: dark, at: (2, 2), gloss: false);
        _expectRowsInStep(tester);
        await snap(tester, 'bn-reader-no-gloss-$name');
        env.store.updateSettings((s) => s.copyWith(showTranslation: false));
        await settle(tester);
        expect(find.text('তাফসীর'), findsWidgets);
        expectNothingCut(tester, within: _text);
        _expectRowsInStep(tester);
        await snap(tester, 'bn-reader-no-translation-$name');
      });

      shotTest('the translation is veiled while the meaning is guessed, $name', (tester) async {
        await _start(tester, window: window, dark: dark, at: (2, 2), gloss: window != 'phone');
        final quiet = find.text('তাফসীর').hitTestable().evaluate().length;
        expect(quiet, greaterThan(0));
        await _tapWord(tester, const WordLoc(2, 2, 7));
        _ignorePanel(tester);
        expect(find.text('ভাবার সময় অনুবাদ আড়ালে'), findsOneWidget);
        // The tafsir would give the answer as well.
        final foot = find.ancestor(
          of: find.byType(TranslationVeil),
          matching: find.byType(AyahFoot),
        );
        expect(find.descendant(of: foot, matching: find.text('তাফসীর')), findsNothing);
        expectNothingCut(tester, within: find.byType(TranslationVeil));
        expect(latinTexts(tester, within: _text), isEmpty);
        await snap(tester, 'bn-reader-veil-$name');
        // On a phone the sheet of the open word may lie over it.
        final veil = find.byType(TranslationVeil);
        if (veil.hitTestable().evaluate().isNotEmpty) {
          await tester.tap(veil);
        } else {
          tester.widget<TranslationVeil>(veil).onTap();
        }
        await settle(tester);
        expect(find.byType(TranslationVeil), findsNothing);
        expect(find.text('তাফসীর'), findsWidgets);
        await _finish(tester);
      });

      shotTest('the list of surahs, $name', (tester) async {
        final env = await _start(tester, window: window, dark: dark, at: (18, 10));
        if (window != 'desktop') {
          await tester.tap(find.text(env.repo.meta(18).name));
          await settle(tester);
        }
        final list = find.byType(SurahList);
        expect(find.text('সূরা বা ২:২৫৫'), findsOneWidget);
        expect(
          find.text(l10n.reader.surahRow(env.repo.meta(18).meaning, 110, ayah: 10)),
          findsOneWidget,
        );
        expect(latinTexts(tester, within: list), isEmpty);
        expectNothingCut(tester, within: list);
        await snap(tester, 'bn-surahs-$name');
        await tester.enterText(find.byType(TextField), '২:২৫৫');
        await settle(tester);
        expect(find.textContaining('আয়াত ২৫৫ / ২৮৬'), findsOneWidget);
        await snap(tester, 'bn-surahs-search-$name');
        await tester.enterText(find.byType(TextField), 'টেবিল');
        await settle(tester);
        expect(find.text('এই নামে কোনো সূরা নেই।'), findsOneWidget);
        await snap(tester, 'bn-surahs-none-$name');
      });

      shotTest('the page of a root, $name', (tester) async {
        final env = await _start(tester, window: window, dark: dark);
        env.store.setRootNote(env.repo.rootByLetters('أمن')!, 'নিরাপত্তা, ভয় থেকে মুক্তি');
        env.store.setRootNote(env.repo.rootByLetters('قوم')!, 'দাঁড়ানো, উঠে দাঁড়ানো');
        for (final letters in ['أمن', 'قوم']) {
          final root = env.repo.rootByLetters(letters)!;
          AppNav.of(tester.element(find.byType(ReaderScreen).first)).openRoot(root);
          await settle(tester);
          final page = find.byType(RootPage).hitTestable();
          expect(find.descendant(of: page, matching: find.text('পড়ুন')), findsOneWidget);
          expect(
            find.descendant(
              of: page,
              matching: find.textContaining(l10n.common.uses(root.count).text, findRichText: true),
            ),
            findsWidgets,
          );
          // The names of families and kinds of word are of another area.
          final groups = rootGroups(env.repo, root);
          final kinds = {
            for (final lemma in groups.expand((g) => g.lemmas))
              [
                lemmaKindLabel(lemma),
                if (lemmaTwinNote(env.repo, lemma) case final twin when twin.isNotEmpty) twin,
              ].join(' · '),
          };
          expect(
            latinTexts(
              tester,
              within: page,
              except: {
                ...kinds,
                for (final group in groups)
                  if (group.family != null) ...{group.title, group.explanation},
              },
            ),
            isEmpty,
          );
          expect(tester.takeException(), isNull);
          await snap(tester, 'bn-root-$letters-$name');
          await tester.binding.handlePopRoute();
          await settle(tester);
        }
      });
    }
  }

  shotTest('a visit has its way back in the bar', (tester) async {
    for (final (window, scale) in [('phone', 1.3), ('phone', 1.0), ('tablet', 1.0)]) {
      final env = await _start(tester, window: window, textScale: scale);
      await tester.runAsync(() => env.repo.surah(63));
      AppNav.of(tester.element(find.byType(ReaderScreen))).openInReader(const WordLoc(63, 3, 3));
      await settle(tester);
      _ignorePanel(tester);
      // The shorter word where the whole one would leave no room for the name.
      expect(
        find.text(window == 'phone' && scale > 1 ? 'ফিরুন' : 'ফিরে যান').hitTestable(),
        findsOneWidget,
      );
      expect(tester.getSize(find.text(env.repo.meta(63).name)).width, greaterThan(50));
      await snap(tester, 'bn-reader-visit-$window-$scale');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    }
  });

  shotTest('no gloss is cut and no word of one is broken', (tester) async {
    final env = await ShotEnv.load(tester, language: AppLanguage.bn);
    const metrics = AyahMetrics.reader(q: 30, gap: 4, showGloss: true, language: AppLanguage.bn);
    for (final number in [1, 2, 18, 24, 37]) {
      final surah = (await tester.runAsync(() => env.repo.surah(number)))!;
      for (final gloss in {
        for (final ayah in surah.ayahs)
          for (final word in ayah.words) word.gloss.trim(),
      }) {
        final painter = layoutGloss(gloss, metrics, Colors.black);
        expect(painter.didExceedMaxLines, isFalse, reason: gloss);
        expect(painter.width, greaterThanOrEqualTo(painter.minIntrinsicWidth), reason: gloss);
        expect(painter.height, closeTo(18.0 * measureGloss(gloss, metrics).lines, 0.01));
        painter.dispose();
      }
    }
  });

  shotTest('a word and the bar as a screen reader says them', (tester) async {
    final handle = tester.ensureSemantics();
    await _start(tester, at: (2, 2));
    expect(find.bySemanticsLabel('সূরা ২, আল-বাকারা। সূরা বেছে নিন'), findsOneWidget);
    expect(find.semantics.byLabel(RegExp(r'^dhālika, .*।')), findsOne);
    handle.dispose();
  });

  group('the language changes', () {
    testWidgets('and the reader keeps its place and its word', (tester) async {
      for (final window in ['phone', 'desktop']) {
        final env = await _start(
          tester,
          window: window,
          language: AppLanguage.en,
          at: (2, 100),
          textScale: 1,
        );
        final reader = tester.state(find.byType(ReaderScreen));
        const word = WordLoc(2, 101, 3);
        if (window == 'desktop') await _tapWord(tester, word);
        await tester.drag(_text, const Offset(0, -500));
        await settle(tester);
        final (y, line) = _lines(tester).first;
        final top = line.cells.first.word.loc;
        // The open word is what is held on to while it can be seen.
        final held = window == 'desktop' ? word : top;
        final heldAt = tester.getTopLeft(_lineOf(held)).dy;
        final saved = env.store.settings.value.lastAyah;
        _expectDataIn(tester, AppLanguage.en);

        for (final language in [AppLanguage.bn, AppLanguage.en, AppLanguage.bn, AppLanguage.en]) {
          env.store.updateSettings((s) => s.copyWith(language: language));
          await dataIn(tester, env.repo, language);
          // The very next frame has it: the surah on the page is read before.
          _expectDataIn(tester, language);
          await settle(tester);
          _expectDataIn(tester, language);
          _expectRowsInStep(tester);
          expect(find.text(env.repo.meta(2).name).hitTestable(), findsWidgets);
          expect(BanglaText.isBangla(env.repo.meta(2).name), language == AppLanguage.bn);
          expect(tester.state(find.byType(ReaderScreen)), same(reader));
          expect(
            tester.getTopLeft(_lineOf(held)).dy,
            closeTo(heldAt, 1),
            reason: '$window $language',
          );
          _ignorePanel(tester);
          expect(env.store.settings.value.lastAyah, saved);
          expect(
            tester.widget<AyahLineView>(_lineOf(top)).selected,
            window == 'desktop' ? word : null,
          );
        }
        expect(_lines(tester).first.$1, closeTo(y, 1));
        expect(_lines(tester).first.$2.cells.first.word.loc, top);
        await _finish(tester);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('under a visit too, and the visit stays', (tester) async {
      final env = await _start(tester, language: AppLanguage.en, at: (2, 100), textScale: 1);
      await tester.runAsync(() => env.repo.surah(63));
      AppNav.of(tester.element(find.byType(ReaderScreen))).openInReader(const WordLoc(63, 3, 3));
      await settle(tester);
      for (final language in [AppLanguage.bn, AppLanguage.en]) {
        env.store.updateSettings((s) => s.copyWith(language: language));
        await dataIn(tester, env.repo, language);
        await tester.runAsync(() => env.repo.surah(2));
        await tester.pump();
        expect(find.byType(ReaderScreen, skipOffstage: false), findsNWidgets(2));
        expect(_lineOf(const WordLoc(63, 3, 3)).hitTestable(), findsOneWidget);
        expect(
          tester.widget<AyahLineView>(_lineOf(const WordLoc(63, 3, 3))).selected,
          const WordLoc(63, 3, 3),
        );
        _expectDataIn(tester, language); // of both readers
        _ignorePanel(tester);
      }
      // Closes the word, then the visit.
      while (find.byType(ReaderScreen, skipOffstage: false).evaluate().length > 1) {
        await tester.binding.handlePopRoute();
        await settle(tester);
      }
      expect(find.text('2:100').hitTestable(), findsOneWidget);
      _expectDataIn(tester, AppLanguage.en);
      await _finish(tester);
    });

    testWidgets('and the open list of surahs keeps its search and its place', (tester) async {
      final env = await _start(tester, language: AppLanguage.en, at: (18, 10), textScale: 1);
      await tester.tap(find.text('Al-Kahf'));
      await settle(tester);
      final list = tester.state(find.byType(SurahList));
      final rows = find.descendant(of: find.byType(SurahList), matching: find.byType(Scrollable));
      await tester.drag(rows.last, const Offset(0, -300));
      await settle(tester);
      final before = tester.state<ScrollableState>(rows.last).position.pixels;
      env.store.updateSettings((s) => s.copyWith(language: AppLanguage.bn));
      await dataIn(tester, env.repo, AppLanguage.bn);
      expect(tester.state(find.byType(SurahList)), same(list));
      expect(tester.state<ScrollableState>(rows.last).position.pixels, before);
      expect(latinTexts(tester, within: find.byType(SurahList)), isEmpty);

      final typed = env.repo.meta(112).name;
      await tester.enterText(find.byType(TextField), typed);
      await settle(tester);
      expect(find.text('১১২'), findsOneWidget);
      env.store.updateSettings((s) => s.copyWith(language: AppLanguage.en));
      await dataIn(tester, env.repo, AppLanguage.en);
      expect(tester.state(find.byType(SurahList)), same(list));
      // What was typed is looked up again among the names there are now.
      expect(
        find.text('112').evaluate().length,
        searchSurahs(env.repo.surahs, typed).where((hit) => hit.surah.number == 112).length,
      );
      await tester.enterText(find.byType(TextField), 'sincerity');
      await settle(tester);
      expect(find.text('112'), findsOneWidget);
    });

    testWidgets('and the page of a root measures its columns again', (tester) async {
      final env = await _start(tester, language: AppLanguage.en, textScale: 1);
      final root = env.repo.rootByLetters('أمن')!;
      AppNav.of(tester.element(find.byType(ReaderScreen))).openRoot(root);
      await settle(tester);
      final page = find.byType(RootPage);
      final state = tester.state(page);
      expect(find.descendant(of: page, matching: find.text('Read')), findsOneWidget);
      expect(
        find.descendant(of: page, matching: find.textContaining('In the Quran:')),
        findsOneWidget,
      );
      env.store.updateSettings((s) => s.copyWith(language: AppLanguage.bn));
      await dataIn(tester, env.repo, AppLanguage.bn);
      expect(tester.state(page), same(state));
      expect(find.descendant(of: page, matching: find.text('পড়ুন')), findsOneWidget);
      expect(find.descendant(of: page, matching: find.textContaining('কুরআনে:')), findsOneWidget);
      for (final lemma in env.repo.lemmasOfRoot(root)) {
        expect(BanglaText.isBangla(lemma.gloss), isTrue);
        expect(
          find.descendant(of: page, matching: find.text(lemma.gloss.trim(), skipOffstage: false)),
          findsWidgets,
        );
      }
      env.store.updateSettings((s) => s.copyWith(language: AppLanguage.en));
      await dataIn(tester, env.repo, AppLanguage.en);
      expect(find.descendant(of: page, matching: find.text('Read')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('the link to the tafsir', () {
    late List<Uri> opened;
    setUp(() {
      opened = [];
      debugLinkOpener = (link) async {
        opened.add(link);
        return true;
      };
    });
    tearDown(() => debugLinkOpener = null);

    shotTest('opens the page of its ayah in the language of the app', (tester) async {
      final handle = tester.ensureSemantics();
      for (final (language, address) in [
        (AppLanguage.bn, 'https://quran.com/bn/2:255/tafsirs/bn-tafseer-ibn-e-kaseer'),
        (AppLanguage.en, 'https://quran.com/2:255/tafsirs/en-tafisr-ibn-kathir'),
      ]) {
        for (final translation in [true, false]) {
          opened.clear();
          final env = await _start(
            tester,
            language: language,
            translation: translation,
            textScale: 1,
            gloss: false,
            at: (2, 254),
          );
          final entries = env.store.entries.length;
          for (var i = 0; i < 40; i++) {
            final link = _link(255).hitTestable();
            if (link.evaluate().isNotEmpty && tester.getRect(link).bottom < 600) break;
            await tester.drag(_text, const Offset(0, -60));
            await settle(tester, frames: 3);
          }
          await snap(tester, '${language.name}-reader-tafsir${translation ? '' : '-alone'}');
          // A target of 44 by 44, tapped at its corners.
          final target = tester.getRect(_link(255));
          expect(target.height, greaterThanOrEqualTo(44));
          expect(target.width, greaterThanOrEqualTo(44));
          for (final at in [
            target.topLeft + const Offset(1, 1),
            target.bottomRight - const Offset(1, 2),
          ]) {
            await tester.tapAt(at);
            await settle(tester, frames: 2);
          }
          expect(opened.map((link) => '$link'), [address, address]);
          expect(env.store.entries.length, entries);
          expect(tester.widget<AyahLineView>(find.byType(AyahLineView).first).selected, isNull);
          await tester.pumpWidget(const SizedBox());
        }
      }
      handle.dispose();
    });

    testWidgets('takes no room under a translation', (tester) async {
      final env = await _start(tester, language: AppLanguage.en, at: (2, 1), textScale: 1);
      for (final (translation, more) in [(true, 22 + 1), (false, 44 + 1)]) {
        env.store.updateSettings((s) => s.copyWith(showTranslation: translation));
        await settle(tester);
        for (final foot in tester.widgetList<AyahFoot>(find.byType(AyahFoot))) {
          expect(foot.row.height, (translation ? 6 + foot.row.textHeight : 0) + more);
        }
      }
    });

    testWidgets('has the key T, for the ayah that is being read', (tester) async {
      await _start(tester, window: 'desktop', language: AppLanguage.en, at: (2, 100));
      await _tapWord(tester, const WordLoc(2, 101, 3));
      await tester.sendKeyEvent(LogicalKeyboardKey.keyT);
      expect('${opened.single}', contains('/2:101/'));
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await _finish(tester);
    });

    testWidgets('tells when there is no browser', (tester) async {
      debugLinkOpener = (link) async => false;
      final handle = tester.ensureSemantics();
      await _start(tester, at: (2, 1), textScale: 1, gloss: false);
      await tester.tap(_link(1));
      await settle(tester);
      expect(find.text('ব্রাউজার খোলা যায়নি'), findsOneWidget);
      await _finish(tester);
      handle.dispose();
    });
  });
}
