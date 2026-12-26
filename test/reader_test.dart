import 'dart:math' as math;

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/app.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/features/reader/ayah_foot.dart';
import 'package:mufradat/features/reader/reader_metrics.dart';
import 'package:mufradat/features/reader/reader_rows.dart';
import 'package:mufradat/features/reader/reader_screen.dart';
import 'package:mufradat/features/reader/reader_text.dart';
import 'package:mufradat/features/reader/surah_list.dart';
import 'package:mufradat/features/reader/surah_search.dart';
import 'package:mufradat/features/word/word_panel.dart';
import 'package:mufradat/ui/ayah/ayah.dart';
import 'package:mufradat/ui/shell/shell.dart';
import 'package:mufradat/ui/theme/theme.dart';

import 'support/shots.dart';

ReaderMetrics _metrics({bool hangs = false, bool translation = true, double q = 30}) =>
    ReaderMetrics(
      ayah: AyahMetrics.reader(q: q, gap: 4),
      gutter: 20,
      top: 16,
      bottom: 22,
      leadTop: hangs ? 6 : 0,
      numberHeight: hangs ? 0 : 16,
      numberColumn: hangs ? 48 : 0,
      translation: AppType.translation,
      translationMaxWidth: double.infinity,
      textScaler: TextScaler.noScaling,
      showTranslation: translation,
    );

void main() {
  group('rows', () {
    late QuranRepo repo;

    ReaderBlocks blocksOf(int surah, ReaderMetrics metrics) => ReaderBlocks(
      surah: repo.surahIfLoaded(surah)!,
      metrics: metrics,
      width: 390,
      script: repo.uthmani,
    );

    Future<void> load(WidgetTester tester) async {
      repo = (await ShotEnv.load(tester)).repo;
      await tester.runAsync(() => repo.surah(114));
    }

    testWidgets('an ayah is its number, its lines and its foot', (tester) async {
      await load(tester);
      final blocks = blocksOf(2, _metrics());
      final rows = blocks.of(3);
      final lines = blocks.layoutOf(3).lines;
      expect(rows.first, isA<NumberRow>().having((r) => r.height, 'height', 16 + 16 + 2));
      expect(rows.whereType<LineRow>().map((r) => r.line), lines);
      expect(rows.whereType<LineRow>().map((r) => r.height), lines.map((l) => l.height));
      final foot = rows.last as FootRow;
      expect(foot.text, repo.surahIfLoaded(2)!.ayah(3).translation);
      expect(foot.textHeight % 25, 0);
      expect(foot.height, 6 + foot.textHeight + 22 + 1);
      expect(rows, hasLength(lines.length + 2));
      expect((blocks.of(286).last as FootRow).hasDivider, isFalse);
    });

    testWidgets('the number hangs beside the first line; no translation, no gap', (tester) async {
      await load(tester);
      final rows = blocksOf(2, _metrics(hangs: true, translation: false)).of(3);
      final first = rows.first as LineRow;
      expect(first.hangsNumber, isTrue);
      expect(first.height, 16 + 2 + first.line.height);
      expect(rows.whereType<LineRow>().skip(1).any((r) => r.hangsNumber || r.inset > 0), isFalse);
      expect(rows.last.height, 22 + 1);
    });

    testWidgets('the basmala stands above surahs that have it', (tester) async {
      await load(tester);
      expect(blocksOf(2, _metrics()).of(0).single, isA<LeadRow>());
      expect(blocksOf(1, _metrics()).of(0), isEmpty);
      final wide = blocksOf(1, _metrics(hangs: true)).of(0).single as LeadRow;
      expect((wide.hasBasmala, wide.height), (false, 6));
    });

    testWidgets('distances agree from every anchor, up and down', (tester) async {
      await load(tester);
      final blocks = blocksOf(2, _metrics());
      final whole = ReaderRows(blocks, anchor: 1);
      final middle = ReaderRows(blocks, anchor: 40);
      expect(middle.topOfAyah(40), 0);
      final shift = whole.topOfAyah(40);
      for (final ayah in [1, 2, 7, 39, 41, 60]) {
        expect(middle.topOfAyah(ayah) + shift, closeTo(whole.topOfAyah(ayah), 0.01));
      }
      for (var y = -900.0; y < 900; y += 37) {
        final (row, top) = middle.rowAt(y);
        final (same, sameTop) = whole.rowAt(y + shift);
        expect(row, same);
        expect(top + shift, closeTo(sameTop, 0.01));
        expect(y, inInclusiveRange(top, top + row.height));
      }
      const loc = WordLoc(2, 30, 4);
      expect(middle.rangeOf(loc).top + shift, closeTo(whole.rangeOf(loc).top, 0.01));
    });

    testWidgets('only what is looked at is laid out', (tester) async {
      await load(tester);
      final rows = ReaderRows.around(blocksOf(2, _metrics()), 150, height: 700);
      rows.below.reach(700);
      rows.above.reach(300);
      expect(rows.below.isComplete, isFalse);
      expect(rows.above.isComplete, isFalse);
      final guess = rows.below.estimatedLength + rows.above.estimatedLength;
      rows.below.reach(double.infinity);
      rows.above.reach(double.infinity);
      final length = rows.below.length + rows.above.length;
      expect(rows.below.estimatedLength, rows.below.length);
      expect(guess, closeTo(length, length * 0.25));
    });

    testWidgets('the end of a surah fills the window', (tester) async {
      await load(tester);
      final blocks = blocksOf(114, _metrics());
      final rows = ReaderRows.around(blocks, 6, height: 700);
      final offset = rows.clamp(rows.topOfAyah(6), height: 700, bottomSpace: 40);
      final end = rows.topOfAyah(6) + blocks.of(6).fold(0.0, (sum, r) => sum + r.height);
      expect(offset, closeTo(math.max(end + 40 - 700, rows.topOfAyah(1)), 0.01));
      expect(offset, lessThan(rows.topOfAyah(6)));
    });

    testWidgets('a word stays in its place in a new layout', (tester) async {
      await load(tester);
      final old = ReaderRows(blocksOf(2, _metrics()), anchor: 20);
      const selected = WordLoc(2, 20, 5);
      final spot = old.spotAt(10, height: 600, selected: selected);
      expect((spot.ayah, spot.word), (20, 5));
      final next = ReaderRows(blocksOf(2, _metrics(q: 48)), anchor: spot.ayah);
      expect(
        next.lineOf(20, 5).$2 - next.offsetOfSpot(spot),
        closeTo(old.lineOf(20, 5).$2 - 10, 0.01),
      );
      // Not on screen: the first line counts.
      final top = old.spotAt(50, height: 600, selected: const WordLoc(2, 200, 1));
      expect((top.ayah, top.word), (20, 1));
    });

    testWidgets('showing a word: its ayah at the top, or clear of the sheet', (tester) async {
      await load(tester);
      final rows = ReaderRows(blocksOf(2, _metrics()), anchor: 282);
      expect(rows.offsetToShow(282, word: 1, visibleHeight: 280), 0);
      final offset = rows.offsetToShow(282, word: 60, visibleHeight: 280);
      expect(rows.rangeOf(const WordLoc(2, 282, 60)).bottom - offset, closeTo(276, 0.01));
    });

    testWidgets('on a large screen an ayah opens a little under the bar', (tester) async {
      await load(tester);
      final rows = ReaderRows(blocksOf(2, _metrics(hangs: true)), anchor: 20);
      final start = rows.offsetToShow(20, visibleHeight: 700);
      expect(start, rows.topOfAyah(20) - 6);
      expect((rows.topAyah(start), rows.cutsText(start)), (20, false));
      // The line under ayah 19 would be there, just below the bar's own.
      expect(rows.undividedAt(start), 19);
      expect(rows.undividedAt(start + 5), 19);
      expect(rows.undividedAt(start - 1), 0);
      expect(rows.undividedAt(start + 30), 0);
      // The first ayah has its room in the row above it.
      expect(rows.offsetToShow(1, visibleHeight: 700), rows.topOfAyah(1));

      final phone = ReaderRows(blocksOf(2, _metrics()), anchor: 20);
      expect(phone.offsetToShow(20, visibleHeight: 700), phone.topOfAyah(20));
      expect(phone.undividedAt(phone.topOfAyah(20)), 0);
    });

    testWidgets('the top ayah and cut text', (tester) async {
      await load(tester);
      final rows = ReaderRows(blocksOf(2, _metrics()), anchor: 3);
      expect(rows.topAyah(0), 3);
      expect(rows.topAyah(-10), 3, reason: 'only the space after 2:2 is left');
      expect(rows.topAyah(-60), 2);
      expect(rows.cutsText(0), isFalse);
      expect(rows.cutsText(10), isFalse);
      expect(rows.cutsText(60), isTrue);
      expect(rows.cutsText(-10), isFalse);
      expect(rows.cutsText(-60), isTrue);
    });
  });

  group('surah search', () {
    late List<SurahMeta> surahs;
    String find(String query) => searchSurahs(surahs, query).join(' ');

    setUpAll(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      surahs = (await QuranRepo.load()).surahs;
    });

    test('by name, without minding marks and hyphens', () {
      expect(find('baqara'), '2');
      expect(find('AL BAQARAH'), '2');
      expect(find('ali imran'), '3');
      expect(find("ali 'imran"), '3');
      expect(find('anam'), '6');
      expect(find('al-anʿām'), '6');
      expect(find('the cow'), '2');
      expect(find('البقرة'), '2');
      expect(find('ٱلْبَقَرَة'), '2');
      expect(searchSurahs(surahs, ' '), hasLength(114));
    });

    test('by number and place', () {
      expect(find('114'), '114');
      expect(find('11'), '11 110 111 112 113 114');
      expect(find('2:255'), '2:255');
      expect(find(' 2 : 255 '), '2:255');
      expect(find('2 255'), '2:255');
      expect(find('٢:٢٥٥'), '2:255');
      expect(find('2:'), '2');
    });

    test('nothing for what does not exist', () {
      for (final query in ['zebra', '2:287', '2:0', '115:1', '0:1', '115', '-']) {
        expect(find(query), '', reason: query);
      }
    });
  });

  group('the screen', () {
    late ShotEnv env;
    late RecordingAppNav nav;

    Future<void> open(
      WidgetTester tester, {
      ShotSize size = ShotSize.phone,
      (int, int) at = (2, 2),
      WordLoc? target,
      bool collectOnTap = true,
      ArabicFont font = ArabicFont.amiri,
    }) async {
      env = await ShotEnv.load(tester, font: font);
      env.store.updateSettings(
        (s) => s.copyWith(lastSurah: at.$1, lastAyah: at.$2, collectOnTap: collectOnTap),
      );
      nav = RecordingAppNav()..readerTarget.value = target;
      await pumpShot(
        tester,
        AppFrame(repo: env.repo, store: env.store, nav: nav, child: const ReaderScreen()),
        size,
      );
    }

    /// An undo bar runs a timer.
    Future<void> finish(WidgetTester tester) async {
      await tester.pump(const Duration(seconds: 7));
      await settle(tester);
    }

    Finder lineOf(WordLoc loc) =>
        find.byWidgetPredicate((w) => w is AyahLineView && w.line.contains(loc));
    Offset centreOf(WidgetTester tester, WordLoc loc) {
      final line = tester.widget<AyahLineView>(lineOf(loc)).line;
      return tester.getTopLeft(lineOf(loc)) + Offset(line.cellOf(loc)!.centre, line.baseline - 8);
    }

    Future<void> tap(WidgetTester tester, WordLoc loc) async {
      await tester.tapAt(centreOf(tester, loc));
      await settle(tester);
    }

    WordLoc? selected(WidgetTester tester) =>
        tester.widget<AyahLineView>(find.byType(AyahLineView).first).selected;
    Lemma lemmaAt(WordLoc loc) =>
        env.repo.lemmaOf(env.repo.surahIfLoaded(loc.surah)!.ayah(loc.ayah).words[loc.word - 1])!;
    double topOf(WidgetTester tester, String number) => tester.getTopLeft(find.text(number)).dy;
    (int, int) saved() => (env.store.settings.value.lastSurah, env.store.settings.value.lastAyah);

    const amana = WordLoc(2, 3, 2);
    const yuqin = WordLoc(2, 4, 12);

    testWidgets('opens where it was left and saves where scrolling stops', (tester) async {
      await open(tester, at: (2, 100));
      expect(topOf(tester, '2:100'), 52 + 16);
      expect(saved(), (2, 100));
      await tester.drag(find.byType(CustomScrollView), const Offset(0, 900));
      await settle(tester);
      expect(saved().$2, lessThan(100));
      final first = saved().$2;
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -3000));
      await settle(tester);
      expect(saved().$2, greaterThan(first));
      // The saved ayah is the one that the top edge of the text cuts through.
      final edge = tester.getRect(find.byType(CustomScrollView)).top;
      final atEdge = find.byType(AyahLineView).evaluate().where((e) {
        final rect = tester.getRect(find.byWidget(e.widget));
        return rect.top <= edge && rect.bottom > edge;
      });
      expect((atEdge.single.widget as AyahLineView).line.ayah, saved().$2);
    });

    testWidgets('scrolls to the very beginning and the very end', (tester) async {
      await open(tester, at: (2, 3));
      await tester.fling(find.byType(CustomScrollView), const Offset(0, 600), 4000);
      await settle(tester, frames: 40);
      expect(saved(), (2, 1));
      expect(find.text(env.repo.uthmani.basmala.text), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await open(tester, at: (2, 286));
      await tester.fling(find.byType(CustomScrollView), const Offset(0, -3000), 9000);
      await settle(tester, frames: 40);
      final words = env.repo.surahIfLoaded(2)!.ayahs.last.words;
      expect(lineOf(words.last.loc), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a target jumps, selects and opens, then is cleared', (tester) async {
      await open(tester, size: ShotSize.tablet);
      nav.readerTarget.value = const WordLoc(2, 255, 3);
      await settle(tester);
      expect(nav.readerTarget.value, isNull);
      expect(topOf(tester, '2:255'), 56 + 4 + 18);
      expect(selected(tester), const WordLoc(2, 255, 3));
      expect(find.text('Guess, then reveal'), findsOneWidget);
      expect(saved(), (2, 255));

      // Another surah, not loaded yet; and a word far down in its ayah.
      nav.readerTarget.value = const WordLoc(3, 7, 40);
      await settle(tester);
      expect(selected(tester), const WordLoc(3, 7, 40));
      expect(lineOf(const WordLoc(3, 7, 40)), findsOneWidget);
      expect(find.text("Ali 'Imran"), findsOneWidget);
    });

    testWidgets('a target set before the reader exists', (tester) async {
      await open(tester, target: const WordLoc(2, 30, 2));
      expect(nav.readerTarget.value, isNull);
      expect(selected(tester), const WordLoc(2, 30, 2));
      expect(topOf(tester, '2:30'), 52 + 16);
      expect(env.store.markOf(lemmaAt(const WordLoc(2, 30, 2))).collected, isFalse);
      expect(find.byType(WordPanel), findsOneWidget);
    });

    testWidgets('a tap opens and collects; undo leaves the panel open', (tester) async {
      await open(tester);
      final lemma = lemmaAt(yuqin);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -200));
      await settle(tester);
      await tap(tester, yuqin);
      expect(selected(tester), yuqin);
      expect(env.store.markOf(lemma).learning, isTrue);
      expect(env.store.entryOf(lemma)!.sources, [yuqin]);
      expect(find.textContaining('Collected ', findRichText: true), findsOneWidget);
      await tester.tap(find.text('Undo'));
      await settle(tester);
      expect(env.store.entryOf(lemma), isNull);
      expect(selected(tester), yuqin);
      expect(find.text('Collect word'), findsOneWidget);
      await tap(tester, yuqin);
      expect(selected(tester), isNull);
      expect(env.store.entryOf(lemma), isNull);
      await finish(tester);
    });

    testWidgets('the undo bar has the word in the font of the reader', (tester) async {
      for (final font in ArabicFont.values) {
        await open(tester, font: font);
        // 2:2 has a pause sign after this word, which is not part of it.
        const rayb = WordLoc(2, 2, 4);
        env.store.remove(lemmaAt(rayb));
        await tester.pump();
        await tap(tester, rayb);
        final word = env.repo.surahIfLoaded(2)!.ayah(2).words[3];
        final expected = env.repo.scriptIfLoaded(font)!.plainTextOf(word);
        final spans = <TextSpan>[];
        for (final rich in tester.widgetList<RichText>(
          find.descendant(of: find.byType(UndoBarHost), matching: find.byType(RichText)),
        )) {
          rich.text.visitChildren((span) {
            if (span is TextSpan && span.text == expected.text) spans.add(span);
            return true;
          });
        }
        // The reader's own words are painted, not widgets; the panel's heading
        // is no part of a line that says "Collected".
        expect(spans.where((s) => s.style!.fontSize! < 25).map((s) => s.style!.fontFamily), [
          font.family,
        ], reason: font.name);
        expect(expected.text, isNot(contains('\u06DB')));
        await finish(tester);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('a tap on a collected word leaves its record alone', (tester) async {
      await open(tester);
      final before = env.store.entryOf(lemmaAt(amana));
      await tap(tester, amana);
      expect(env.store.entryOf(lemmaAt(amana)), same(before));
      expect(find.text('Undo'), findsNothing);
    });

    testWidgets('with "Collect on tap" off a tap only opens', (tester) async {
      await open(tester, size: ShotSize.tablet, collectOnTap: false);
      await tap(tester, yuqin);
      expect(selected(tester), yuqin);
      expect(env.store.entryOf(lemmaAt(yuqin)), isNull);
    });

    testWidgets('a long press collects without opening, or opens', (tester) async {
      await open(tester, size: ShotSize.tablet, collectOnTap: false);
      await tester.longPressAt(centreOf(tester, yuqin));
      await settle(tester);
      expect(env.store.markOf(lemmaAt(yuqin)).learning, isTrue);
      expect(selected(tester), isNull);
      await tester.tap(find.text('Undo'));
      await settle(tester);
      expect(env.store.entryOf(lemmaAt(yuqin)), isNull);
      await tester.longPressAt(centreOf(tester, amana));
      await settle(tester);
      expect(selected(tester), amana);
      await finish(tester);
    });

    testWidgets('the sheet: the ayah moves to the top, the word stays clear', (tester) async {
      await open(tester);
      await tap(tester, amana);
      expect(topOf(tester, '2:3'), 52 + 16);
      final sheet = tester.getTopLeft(find.byType(WordPanel)).dy;
      expect(sheet, closeTo(844 * 0.44, 2));

      // A word in view above the sheet: the text stays put.
      await tap(tester, const WordLoc(2, 3, 5));
      expect(topOf(tester, '2:3'), 52 + 16);
      expect(selected(tester), const WordLoc(2, 3, 5));

      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(selected(tester), isNull);
      expect(topOf(tester, '2:3'), 52 + 16, reason: 'no scrolling back');
    });

    testWidgets('a word low in a long ayah ends 4 above the sheet', (tester) async {
      await open(tester, at: (2, 282));
      const low = WordLoc(2, 282, 24);
      await tap(tester, low);
      final line = tester.widget<AyahLineView>(lineOf(low)).line;
      final bottom = tester.getTopLeft(lineOf(low)).dy + line.highlightOf(line.cellOf(low)!).bottom;
      expect(bottom, closeTo(844 - 844 * 0.56 - 4, 1.5));
      await finish(tester);
    });

    testWidgets('veils follow the panel', (tester) async {
      await open(tester, size: ShotSize.tablet);
      expect(find.byType(TranslationVeil), findsNothing);
      await tap(tester, amana); // also in 2:4
      expect(find.byType(TranslationVeil), findsNWidgets(2));
      expect(find.textContaining('Who believe in the unseen'), findsNothing);
      expect(find.textContaining('This is the Book'), findsOneWidget);
      final height = topOf(tester, '2:4');
      await tester.tap(find.byType(TranslationVeil).first);
      await settle(tester);
      expect(find.byType(TranslationVeil), findsNothing);
      expect(topOf(tester, '2:4'), height);
      expect(find.text('Guess, then reveal'), findsOneWidget);

      await tap(tester, const WordLoc(2, 3, 8));
      expect(find.byType(TranslationVeil), findsOneWidget);
      await tester.tap(find.text('Reveal all'));
      await settle(tester);
      expect(find.byType(TranslationVeil), findsNothing);
    });

    testWidgets('toggles and resizing keep the place and the selection', (tester) async {
      await open(tester, size: ShotSize.tablet, at: (2, 100));
      const word = WordLoc(2, 101, 3);
      await tap(tester, word);
      final top = tester.getTopLeft(lineOf(word)).dy;
      await tester.tap(find.text('Gloss'));
      await settle(tester);
      expect(env.store.settings.value.showGloss, isTrue);
      expect(tester.getTopLeft(lineOf(word)).dy, closeTo(top, 1));
      env.store.updateSettings((s) => s.copyWith(arabicScale: 1.6));
      await settle(tester);
      expect(tester.getTopLeft(lineOf(word)).dy, closeTo(top, 1));
      await tester.tap(find.text('Translation'));
      await settle(tester);
      expect(tester.getTopLeft(lineOf(word)).dy, closeTo(top, 1));

      await tester.tap(find.text('Tap to reveal').first);
      await settle(tester);
      for (final size in const [
        Size(700, 1000),
        Size(390, 844),
        Size(1194, 834),
        Size(1440, 900),
      ]) {
        tester.view.physicalSize = size * tester.view.devicePixelRatio;
        await settle(tester);
        expect(tester.takeException(), isNull);
        expect(selected(tester), word);
        expect(lineOf(word), findsOneWidget, reason: '$size');
        expect(find.byType(WordPanel), findsOneWidget);
        expect(find.text('Tap to reveal'), findsAtLeast(1));
      }
      await finish(tester);
    });

    /// Not the word panel, which scrolls as well.
    final text = find.descendant(
      of: find.byType(ReaderText),
      matching: find.byType(CustomScrollView),
    );

    /// Bottom edge of the highlight of [loc] in the window.
    double bottomOf(WidgetTester tester, WordLoc loc) {
      final line = tester.widget<AyahLineView>(lineOf(loc)).line;
      return tester.getTopLeft(lineOf(loc)).dy + line.highlightOf(line.cellOf(loc)!).bottom;
    }

    Future<void> resize(WidgetTester tester, Size size) async {
      tester.view.physicalSize = size * tester.view.devicePixelRatio;
      await tester.pump();
      await tester.pump();
    }

    testWidgets('a word is not behind the sheet when the pane goes away', (tester) async {
      await open(tester, size: ShotSize.tablet, at: (2, 282));
      // The last word on the screen, far below where a sheet starts.
      final low = tester
          .widgetList<AyahLineView>(find.byType(AyahLineView))
          .where((w) => tester.getBottomLeft(find.byWidget(w)).dy < 1150)
          .last
          .line
          .cells
          .first
          .word
          .loc;
      await tap(tester, low);
      expect(tester.getTopLeft(lineOf(low)).dy, greaterThan(900));
      await resize(tester, const Size(700, 1194));
      final sheet = tester.getTopLeft(find.byType(WordPanel)).dy;
      expect(sheet, greaterThan(300));
      expect(bottomOf(tester, low), lessThanOrEqualTo(sheet - 3));
      expect(selected(tester), low);

      // Smaller still, as when another app takes half of the screen.
      await resize(tester, const Size(390, 700));
      expect(
        bottomOf(tester, low),
        lessThanOrEqualTo(tester.getTopLeft(find.byType(WordPanel)).dy - 3),
      );
      await finish(tester);
    });

    testWidgets('a word that was scrolled away stays away', (tester) async {
      await open(tester, size: ShotSize.tablet, at: (2, 100));
      const word = WordLoc(2, 100, 2);
      await tap(tester, word);
      await tester.drag(text, const Offset(0, -2500));
      await settle(tester);
      expect(lineOf(word), findsNothing);
      final before = saved();
      await resize(tester, const Size(700, 1194));
      expect(find.byType(WordPanel), findsOneWidget);
      expect(lineOf(word), findsNothing);
      expect((saved().$2 - before.$2).abs(), lessThanOrEqualTo(1));
      await finish(tester);
    });

    /// The first line that is wholly in the window: its first word, and how far
    /// below the bar it stands.
    (WordLoc, double) firstLine(WidgetTester tester) {
      final edge = tester.getTopLeft(text.hitTestable()).dy;
      final lines = [
        for (final e in find.byType(AyahLineView).evaluate())
          (
            (e.widget as AyahLineView).line.cells.first.word.loc,
            tester.getTopLeft(find.byWidget(e.widget)).dy - edge,
          ),
      ]..sort((a, b) => a.$2.compareTo(b.$2));
      return lines.firstWhere((line) => line.$2 >= -1);
    }

    testWidgets('a window that is made narrow and wide again keeps the line', (tester) async {
      for (final font in ArabicFont.values) {
        await open(tester, size: ShotSize.desktop, at: (2, 282), font: font);
        await tester.drag(text, const Offset(0, -500));
        await settle(tester);
        final (word, y) = firstLine(tester);
        expect(word.ayah, 282);
        expect(word.word, greaterThan(20));

        Future<void> narrowAndWiden() async {
          for (final width in [
            for (var w = 1430.0; w >= 1140; w -= 10) w,
            for (var w = 1150.0; w <= 1440; w += 10) w,
          ]) {
            await resize(tester, Size(width, 900));
          }
        }

        await narrowAndWiden();
        expect(firstLine(tester).$1, word, reason: font.name);
        expect(firstLine(tester).$2, closeTo(y, 1), reason: font.name);

        // A scroll is a new place to hold on to.
        await tester.drag(text, const Offset(0, -400));
        await settle(tester);
        final next = firstLine(tester).$1;
        expect(next.word, greaterThan(word.word));
        await narrowAndWiden();
        expect(firstLine(tester).$1, next, reason: font.name);

        // And so is a jump, in the middle of it all.
        await resize(tester, const Size(1200, 900));
        nav.readerTarget.value = const WordLoc(2, 100, 1);
        await settle(tester);
        await resize(tester, const Size(1440, 900));
        expect(firstLine(tester).$1, const WordLoc(2, 100, 1));
        await finish(tester);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('a word opened between two sizes of the window is the one to hold', (tester) async {
      await open(tester, size: ShotSize.desktop, at: (2, 282));
      await tester.drag(text, const Offset(0, -300));
      await settle(tester);
      await resize(tester, const Size(1300, 900));
      // The first word of the lowest whole line.
      final low = tester
          .widgetList<AyahLineView>(find.byType(AyahLineView))
          .where((w) => tester.getBottomLeft(find.byWidget(w)).dy < 890)
          .last
          .line
          .cells
          .first
          .word
          .loc;
      final y = tester.getTopLeft(lineOf(low)).dy;
      await tap(tester, low);
      expect(tester.getTopLeft(lineOf(low)).dy, y);
      await resize(tester, const Size(1000, 900));
      expect(tester.getTopLeft(lineOf(low)).dy, closeTo(y, 1));
      await finish(tester);
    });

    testWidgets('switching the font again and again keeps the line', (tester) async {
      for (final size in [ShotSize.phone, ShotSize.desktop]) {
        env = await ShotEnv.load(tester, font: ArabicFont.madinah);
        env.store.updateSettings((s) => s.copyWith(lastSurah: 2, lastAyah: 282));
        await pumpShot(
          tester,
          MufradatApp(key: UniqueKey(), repo: env.repo, store: env.store),
          size,
        );
        await tester.drag(text, Offset(0, size == ShotSize.phone ? -1500 : -500));
        await settle(tester);
        final before = firstLine(tester);
        for (var i = 0; i < 6; i++) {
          await tester.tap(find.text('Settings').hitTestable().last);
          await settle(tester);
          await tester.tap(find.text(i.isEven ? 'Amiri' : 'Madinah'));
          await settle(tester);
          await tester.tap(find.text('Read').hitTestable().last);
          await settle(tester);
        }
        expect(firstLine(tester).$1, before.$1, reason: size.name);
        expect(firstLine(tester).$2, closeTo(before.$2, 1), reason: size.name);
        expect(saved(), (2, 282));
      }
    });

    testWidgets('Escape closes the open word after a visit to another tab', (tester) async {
      for (final size in [ShotSize.tablet, ShotSize.tabletLandscape, ShotSize.desktop]) {
        env = await ShotEnv.load(tester);
        env.store.updateSettings((s) => s.copyWith(lastSurah: 2, lastAyah: 100));
        await pumpShot(
          tester,
          MufradatApp(key: UniqueKey(), repo: env.repo, store: env.store),
          size,
        );
        Future<void> tab(String name) async {
          await tester.tap(find.text(name).hitTestable().last, kind: PointerDeviceKind.mouse);
          await settle(tester);
        }

        AyahLineView line() => tester.widget(find.byType(AyahLineView).hitTestable().first);
        const word = WordLoc(2, 100, 2);
        await tester.tapAt(centreOf(tester, word), kind: PointerDeviceKind.mouse);
        await settle(tester);
        // Out of sight, so that a focus that scrolls to its word would show.
        await tester.drag(text, const Offset(0, -900));
        await settle(tester);
        final before = firstLine(tester);
        await tab('Dictionary');
        await tab('Read');
        expect(line().selected, word, reason: size.name);
        expect(line().focused, isNull, reason: size.name);
        expect(firstLine(tester), before, reason: size.name);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle(tester);
        expect(line().selected, isNull, reason: size.name);
        expect(firstLine(tester), before, reason: size.name);
        await finish(tester);
      }
    });

    testWidgets('a tap builds the word panel, not the text again', (tester) async {
      await open(tester);
      Widget list() => tester.widget(text);
      final before = list();
      await tap(tester, amana);
      expect(find.byType(WordPanel), findsOneWidget);
      await resize(tester, const Size(390, 900)); // the bottom bar makes room
      expect(identical(list(), before), isTrue);
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(identical(list(), before), isTrue);
      // What changes the text still does.
      env.store.updateSettings((s) => s.copyWith(showGloss: true));
      await settle(tester);
      expect(identical(list(), before), isFalse);
      await finish(tester);
    });

    testWidgets('the list of surahs on a phone: page, search, back', (tester) async {
      await open(tester);
      await tester.tap(find.text('Al-Baqarah'));
      await settle(tester);
      expect(find.text('Surahs'), findsOneWidget);
      expect(find.text('The Cow · ayah 2 of 286'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(find.byType(SurahList), findsNothing);

      await tester.tap(find.text('Al-Baqarah'));
      await settle(tester);
      await tester.enterText(find.byType(TextField), 'zebra');
      await settle(tester);
      expect(find.text('No surah with that name.'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '2:255');
      await settle(tester);
      expect(find.text('The Cow · ayah 255 of 286'), findsOneWidget);
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await settle(tester);
      expect(find.byType(SurahList), findsNothing);
      expect(topOf(tester, '2:255'), 52 + 16);

      await tester.tap(find.text('Al-Baqarah'));
      await settle(tester);
      await tester.enterText(find.byType(TextField), 'nas');
      await settle(tester);
      await tester.tap(find.text('An-Nas'));
      await settle(tester);
      expect(saved(), (114, 1));
      expect(find.text(env.repo.uthmani.basmala.text), findsOneWidget);
    });

    testWidgets('on a tablet it slides over the word pane; a word closes it', (tester) async {
      await open(tester, size: ShotSize.tablet);
      await tester.tap(find.text('Al-Baqarah'));
      await settle(tester);
      expect(tester.getRect(find.byType(SurahList)), const Rect.fromLTRB(491, 0, 834, 1194));
      await tap(tester, amana);
      expect(find.byType(SurahList), findsNothing);
      expect(selected(tester), amana);
    });

    testWidgets('the layout at every width of a desktop', (tester) async {
      env = await ShotEnv.load(tester);
      env.store.updateSettings((s) => s.copyWith(lastSurah: 2, lastAyah: 2));
      await pumpShot(tester, MufradatApp(repo: env.repo, store: env.store), ShotSize.desktop);
      for (final (width, hasList, gutter) in const [
        (1279.0, false, 36.0),
        (1280.0, false, 40.0),
        (1347.0, false, 56.0),
        (1348.0, true, 40.0),
        (1440.0, true, 40.0),
        (1920.0, true, 206.0),
      ]) {
        tester.view.physicalSize = Size(width, 900) * tester.view.devicePixelRatio;
        await settle(tester);
        expect(tester.takeException(), isNull, reason: '$width');
        expect(find.byType(SurahList), hasList ? findsOneWidget : findsNothing, reason: '$width');
        final page = tester.getRect(find.byType(ReaderText));
        expect(page.width, greaterThanOrEqualTo(600), reason: '$width');
        // The number column, the Arabic and the bar are all in one block.
        expect(tester.getTopLeft(find.text('2:3')).dx, page.left + gutter, reason: '$width');
        final right = tester.getTopRight(lineOf(amana)).dx;
        expect(right, page.right - gutter, reason: '$width');
        expect(right - page.left - gutter, lessThanOrEqualTo(760), reason: '$width');
        expect(tester.getTopRight(find.text('Translation')).dx, lessThanOrEqualTo(right));

        UndoBar.show(tester.element(find.byType(ReaderText)), 'Collected', onUndo: () {});
        await settle(tester);
        final bar = tester.getRect(
          find.ancestor(of: find.text('Undo'), matching: find.byType(Container)).first,
        );
        expect(bar.left, page.left + gutter, reason: '$width');
        await finish(tester);
      }
    });

    testWidgets('on a desktop it is always open', (tester) async {
      await open(tester, size: ShotSize.desktop);
      expect(tester.getRect(find.byType(SurahList)), const Rect.fromLTRB(0, 0, 271, 900));
      await tester.enterText(find.byType(TextField), '36:12');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await settle(tester);
      expect(saved(), (36, 12));
      expect(find.text('Heart of the Quran'), findsNothing);
      expect(find.textContaining('ayah 12 of 83'), findsOneWidget);
    });

    testWidgets('the keyboard', (tester) async {
      await open(tester, size: ShotSize.tablet, collectOnTap: false);
      WordLoc? focused() => tester.widget<AyahLineView>(find.byType(AyahLineView).first).focused;
      Future<void> press(LogicalKeyboardKey key) async {
        await tester.sendKeyEvent(key);
        await settle(tester, frames: 3);
      }

      for (var i = 0; i < 6 && focused() == null; i++) {
        await press(LogicalKeyboardKey.tab);
      }
      expect(focused(), const WordLoc(2, 2, 1));
      await press(LogicalKeyboardKey.arrowLeft);
      expect(focused(), const WordLoc(2, 2, 2));
      await press(LogicalKeyboardKey.arrowRight);
      await press(LogicalKeyboardKey.arrowRight);
      expect(focused(), WordLoc(2, 1, env.repo.surahIfLoaded(2)!.ayah(1).words.length));
      await press(LogicalKeyboardKey.arrowDown);
      expect(focused(), const WordLoc(2, 2, 1));
      await press(LogicalKeyboardKey.arrowDown);
      expect(focused()!.word, greaterThan(4));
      expect(focused()!.ayah, 2);
      await press(LogicalKeyboardKey.arrowDown);
      expect(focused()!.ayah, 3);
      expect(selected(tester), isNull);

      final at = focused()!;
      await press(LogicalKeyboardKey.enter);
      expect(selected(tester), at);
      expect(focused(), at);
      expect(env.store.entryOf(lemmaAt(at)), isNull);
      await press(LogicalKeyboardKey.keyC);
      expect(env.store.markOf(lemmaAt(at)).learning, isTrue);
      await press(LogicalKeyboardKey.escape);
      expect(selected(tester), isNull);

      for (var i = 0; i < 25; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pump();
      }
      final view = tester.getRect(lineOf(focused()!));
      expect(view.top, greaterThan(56));
      expect(view.bottom, lessThan(1194));
      await finish(tester);
    });

    testWidgets('no empty strip and no overflow at any size of text', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await open(tester);
      for (final size in const [Size(320, 640), Size(610, 800), Size(1000, 700), Size(1280, 800)]) {
        tester.view.physicalSize = size * tester.view.devicePixelRatio;
        for (final scale in [0.8, 1.6]) {
          env.store.updateSettings((s) => s.copyWith(arabicScale: scale, showGloss: scale > 1));
          await settle(tester);
          expect(tester.takeException(), isNull, reason: '$size $scale');
        }
      }
    });
  });
}
