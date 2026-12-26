import 'dart:typed_data';
import 'dart:ui' as ui;
import 'dart:ui' show Tristate;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/ui/ayah/ayah.dart';
import 'package:mufradat/ui/ayah/text_widths.dart';
import 'package:mufradat/ui/shell/shell.dart';
import 'package:mufradat/ui/theme/theme.dart';

import 'support/shots.dart';

const phone = AyahMetrics.reader(q: 30, gap: 4);
const phoneGloss = AyahMetrics.reader(q: 30, gap: 4, showGloss: true);

/// The text column of a 390 wide phone.
const double column = 350;

void main() {
  late ShotEnv env;

  void envTest(String name, Future<void> Function(WidgetTester tester) body) =>
      testWidgets(name, (tester) async {
        env = await ShotEnv.load(tester);
        await body(tester);
      });

  Ayah ayah(int number) => env.repo.surahIfLoaded(2)!.ayah(number);
  AyahLayout layout(int number, {AyahMetrics metrics = phone, double width = column}) =>
      AyahLayout(ayah(number), width: width, metrics: metrics, script: env.repo.uthmani);
  Lemma lemma(int number, int word) => env.repo.lemmaOf(ayah(number).words[word - 1])!;

  group('breakIntoLines', () {
    List<int> starts(List<double> widths) => breakIntoLines(widths, available: 100, gap: 0);

    test('fills lines as far as the width allows', () {
      expect(starts([100]), [0]);
      expect(starts([50, 50]), [0]);
      expect(starts([50, 51, 49]), [0, 1]);
      expect(breakIntoLines([48, 48, 48], available: 100, gap: 5), [0, 1, 2]);
      expect(breakIntoLines([48, 48, 48], available: 100, gap: 4), [0, 2]);
    });

    test('a word wider than the line gets a line of its own', () {
      expect(starts([40, 130, 90]), [0, 1, 2]);
    });

    test('a short last line takes words from the line before it', () {
      // 25+25+25+25 | 10: one word brings it to 35, still under 40, so another.
      expect(starts([25, 25, 25, 25, 10]), [0, 2]);
      // 30+30+30 | 15: 45 is enough.
      expect(starts([30, 30, 30, 15]), [0, 2]);
    });

    test('a last line of 40% or more stays', () {
      expect(starts([30, 30, 30, 41]), [0, 3]);
    });

    test('a line keeps at least two words', () {
      expect(starts([50, 50, 10]), [0, 2]);
      expect(starts([60, 20, 20, 1]), [0, 2]);
    });

    test('the last line stays shorter than the line before it was', () {
      // Moving 80 down would give 10 + 80, not less than the 90 it leaves.
      expect(starts([5, 5, 80, 10.6]), [0, 3]);
    });

    test('only the last two lines change', () {
      expect(starts([30, 30, 30, 30, 30, 30, 11]), [0, 3, 5]);
    });
  });

  group('layoutAyah', () {
    envTest('cells are max(word, 42) + 8 wide and filled from the right', (tester) async {
      for (final number in [2, 3, 61, 282]) {
        for (final line in layout(number).lines) {
          expect(line.cells.first.right, column + 4);
          for (final (i, cell) in line.cells.indexed) {
            final word = measureWord(cell.text, phone);
            expect(cell.width, closeTo((word < 42 ? 42 : word) + 8, 0.001));
            if (i > 0) expect(line.cells[i - 1].left - cell.right, closeTo(4, 0.001));
          }
          expect(line.cells.last.left, greaterThanOrEqualTo(-4.6));
        }
      }
      // لَا is narrower than its mark.
      expect(layout(2).lines.first.cells[2].width, 50);
    });

    envTest('a gloss widens its cell, up to 92, and the gaps', (tester) async {
      final line = layout(2, metrics: phoneGloss).lines.last;
      final (guidance, godConscious) = (line.cells[0], line.cells[1]);
      expect(guidance.width, closeTo(measureGloss('a Guidance', phoneGloss).width + 8, 0.001));
      expect(godConscious.width, 100);
      expect(godConscious.glossLines, 2);
      expect(guidance.left - godConscious.right, closeTo(8, 0.001));
    });

    envTest('lines break as in the mockups', (tester) async {
      List<int> words(int number, AyahMetrics metrics, double width) => [
        for (final line in layout(number, metrics: metrics, width: width).lines) line.cells.length,
      ];
      // reader-phone, -dense, -dark, -smallest, -largest, -2-7
      expect(words(2, phone, 350), [5, 2]);
      expect(words(3, phone, 350), [4, 4]);
      expect(words(7, phone, 350), [5, 4, 3]);
      expect(words(3, phoneGloss, 350), [4, 2, 2]);
      expect(words(3, const AyahMetrics.reader(q: 24, gap: 4), 350), [5, 3]);
      expect(words(2, const AyahMetrics.reader(q: 48, gap: 4, showGloss: true), 350), [3, 3, 1]);
      // reader-tablet, -tablet-landscape, -desktop
      const medium = AyahMetrics.reader(q: 32, gap: 5);
      expect(words(4, medium, 370), [6, 4, 2]);
      expect(words(3, medium, 618), [5, 3]);
      expect(words(4, medium, 618), [9, 3]);
      const expanded = AyahMetrics.reader(q: 34, gap: 6);
      expect(words(3, expanded, 564), [6, 2]);
      expect(words(4, expanded, 564), [8, 4]);
      // revise-front-phone, -tablet
      expect(words(3, const AyahMetrics.flashcard(q: 28, gap: 3), 350), [5, 3]);
      expect(words(3, const AyahMetrics.flashcard(q: 36, gap: 6, centred: true), 666), [5, 3]);
    });

    envTest('the ayah mark is only on the last line, beside the last word', (tester) async {
      for (final width in [280.0, 350.0, 618.0]) {
        for (final metrics in [phone, phoneGloss, const AyahMetrics.reader(q: 48, gap: 4)]) {
          for (final a in env.repo.surahIfLoaded(2)!.ayahs) {
            final lines = AyahLayout(
              a,
              width: width,
              metrics: metrics,
              script: env.repo.uthmani,
            ).lines;
            for (final line in lines) {
              expect(line.cells, isNotEmpty);
              expect(line.ayahMark != null, line == lines.last);
            }
            final mark = lines.last.ayahMark!;
            expect(
              lines.last.cells.last.left - (mark.left + mark.width),
              closeTo(metrics.gap, 0.001),
            );
            expect(mark.left, greaterThanOrEqualTo(-4.6));
          }
        }
      }
      expect(env.repo.uthmani.ayahMark(282).text, '\u06DD\u0662\u0668\u0662');
    });

    envTest('a flashcard on a larger screen centres its lines', (tester) async {
      const metrics = AyahMetrics.flashcard(q: 36, gap: 6, centred: true);
      final lines = layout(3, metrics: metrics, width: 700).lines;
      expect(lines.first.cells.first.right + lines.first.cells.last.left, closeTo(700, 0.001));
      expect(lines.last.cells.first.right + lines.last.ayahMark!.left, closeTo(700, 0.001));
    });
  });

  group('line heights (spec 4.3)', () {
    test('a plain line is 2.67q + 4', () {
      for (final (q, height) in [(30.0, 84), (32.0, 89), (34.0, 95)]) {
        final m = AyahMetrics.reader(q: q, gap: 4);
        expect(m.lineHeight(pause: false, deep: false), height);
        expect(m.lineHeight(pause: false, deep: false), closeTo(2.67 * q + 4, 0.5));
        expect(m.lineHeight(pause: false, deep: true), closeTo(2.99 * q + 4, 0.5));
        expect(m.lineHeight(pause: true, deep: false), closeTo(2.92 * q + 4, 0.5));
        expect(m.lineHeight(pause: true, deep: true), closeTo(3.24 * q + 4, 0.5));
      }
    });

    test('with glosses it is 2.35q + 15 + 16 a gloss line', () {
      for (final lines in [1, 2]) {
        final base = 2.35 * 30 + 15 + 16 * lines;
        double height(bool pause, bool deep) =>
            phoneGloss.lineHeight(pause: pause, deep: deep, glossLines: lines);
        expect(height(false, false), closeTo(base, 0.5));
        expect(height(false, true), closeTo(base + 0.32 * 30, 0.5));
        expect(height(true, false), closeTo(base + 0.25 * 30, 0.5));
      }
    });

    test('a flashcard line ends 0.91q below the baseline, 1.15q with a deep word', () {
      const m = AyahMetrics.flashcard(q: 28, gap: 3);
      expect(m.lineHeight(pause: false, deep: false), closeTo(2.46 * 28, 0.5));
      expect(m.lineHeight(pause: false, deep: true), closeTo(2.70 * 28, 0.5));
      expect(m.lineHeight(pause: true, deep: false), closeTo(2.71 * 28, 0.5));
    });

    envTest('lines know their pause signs and deep words', (tester) async {
      final plain = phone.lineHeight(pause: false, deep: false);
      final pause = phone.lineHeight(pause: true, deep: false);
      final deep = phone.lineHeight(pause: false, deep: true);
      expect([for (final l in layout(2).lines) l.height], [pause, plain]);
      // The open tanween of عَظِيمٌۭ is drawn without a low meem, so 2:7 has no deep word.
      expect([for (final l in layout(7).lines) l.height], [plain, pause, plain]);
      expect(layout(7).lines[1].baseline, closeTo(1.8 * 30, 0.001));
      expect(layout(7).height, plain + pause + plain);
      final last = layout(142).lines.last; // مُّسْتَقِيمٍۢ
      expect(last.height, deep);
      expect(last.cells.last.deep, isTrue);
      final gloss = layout(2, metrics: phoneGloss).lines;
      expect(gloss.first.height, phoneGloss.lineHeight(pause: true, deep: false));
      expect(gloss.last.height, phoneGloss.lineHeight(pause: false, deep: false, glossLines: 2));
    });
  });

  group('Madinah (spec 4.3 and 7.1)', () {
    late QuranScript madinah;
    void madinahTest(String name, Future<void> Function(WidgetTester tester) body) =>
        testWidgets(name, (tester) async {
          env = await ShotEnv.load(tester, font: ArabicFont.madinah);
          madinah = env.repo.scriptIfLoaded(ArabicFont.madinah)!;
          await body(tester);
        });
    AyahLayout layoutIn(QuranScript script, int number, {AyahMetrics metrics = phone}) =>
        AyahLayout(ayah(number), width: column, metrics: metrics, script: script);

    test('is set 1.12 times as large as Amiri', () {
      expect(phone.arabicStyle(ArabicFont.amiri).fontSize, 30);
      expect(phone.arabicStyle(ArabicFont.amiri).fontFamily, 'Amiri Quran');
      expect(phone.arabicStyle(ArabicFont.madinah).fontSize, closeTo(30 * 1.12, 0.001));
      expect(phone.arabicStyle(ArabicFont.madinah).fontFamily, 'KFGQPC Hafs');
    });

    madinahTest('its lines are plain: no additions for pauses and deep words', (tester) async {
      final plain = phone.lineHeight(pause: false, deep: false);
      for (final number in [2, 7, 61]) {
        final lines = layoutIn(madinah, number).lines;
        expect(lines.map((l) => l.height).toSet(), {plain});
        expect(lines.map((l) => l.baseline).toSet(), {1.55 * 30});
        // Amiri has at least one taller line in each of them.
        expect(layout(number).lines.map((l) => l.height).toSet(), isNot({plain}));
      }
    });

    madinahTest('the two fonts share no widths', (tester) async {
      // Both fonts write مِن with the same code points.
      final (inAmiri, inMadinah) = (env.repo.uthmani.spell('مِن'), madinah.spell('مِن'));
      expect(inAmiri.text, inMadinah.text);
      final width = measureWord(inAmiri, phone);
      expect(measureWord(inMadinah, phone), isNot(closeTo(width, 0.1)));
      expect(measureWord(inAmiri, phone), width);
      // As wide as the text that is painted.
      expect(measureWord(inMadinah, phone), closeTo(inMadinah.width(30), 0.001));
      expect(measureWord(inAmiri, phone), closeTo(inAmiri.width(30), 0.001));
    });

    madinahTest('cells hold the text of the script, and the mark its own form', (tester) async {
      final lines = layoutIn(madinah, 2).lines;
      expect(lines.first.cells[3].text, madinah.textOf(ayah(2).words[3]));
      expect(lines.first.cells[3].text.text, 'رَيۡبَۛ');
      expect(lines.last.ayahMark!.text, madinah.ayahMark(2));
      expect(layout(2).lines.last.ayahMark!.text, env.repo.uthmani.ayahMark(2));
    });

    madinahTest('layouts are kept for one script only', (tester) async {
      final layouts = AyahLayouts(metrics: phone, width: column, script: madinah);
      expect(layouts.matches(phone, column, madinah), isTrue);
      expect(layouts.matches(phone, column, env.repo.uthmani), isFalse);
    });

    madinahTest('a block follows the font', (tester) async {
      await pumpShot(
        tester,
        AppFrame(
          repo: env.repo,
          store: env.store,
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: column,
              child: AyahBlock(ayah: ayah(3), metrics: phone),
            ),
          ),
        ),
        ShotSize.phone,
      );
      Set<ArabicFont> fonts() => {
        for (final view in tester.widgetList<AyahLineView>(find.byType(AyahLineView)))
          for (final cell in view.line.cells) cell.text.font,
      };
      expect(fonts(), {ArabicFont.madinah});
      env.store.updateSettings((s) => s.copyWith(arabicFont: ArabicFont.amiri));
      await tester.pump();
      expect(fonts(), {ArabicFont.amiri});
    });

    madinahTest('every word of the Quran keeps inside a plain line', (tester) async {
      // All words, side by side on rows that are far apart: there must be no
      // ink above the highlight of a plain word and none below the top of its
      // mark, or a sign would leave the one and touch the other.
      const q = 20.0;
      const m = AyahMetrics.reader(q: q, gap: 4);
      const size = Size(4000, 3000);
      const rowHeight = 4 * q;
      final outside = <String>[];
      await tester.runAsync(() async {
        final texts = <String, QuranText>{};
        for (final meta in env.repo.surahs) {
          for (final ayah in (await env.repo.surah(meta.number)).ayahs) {
            for (final word in ayah.words) {
              final text = madinah.textOf(word);
              texts[text.text] ??= text;
            }
          }
        }
        expect(texts, hasLength(21211));
        final waiting = texts.values.toList().reversed.toList();
        while (waiting.isNotEmpty) {
          final recorder = ui.PictureRecorder();
          final canvas = Canvas(recorder);
          final rows = <String>[];
          for (
            var top = 0.0;
            top + rowHeight <= size.height && waiting.isNotEmpty;
            top += rowHeight
          ) {
            var left = q;
            var row = '';
            while (waiting.isNotEmpty) {
              final painter = TextPainter(
                text: TextSpan(
                  text: waiting.last.text,
                  style: m.arabicStyle(ArabicFont.madinah).copyWith(color: const Color(0xFF000000)),
                ),
                textDirection: TextDirection.rtl,
              )..layout();
              if (left + painter.width + q > size.width) break;
              final baseline = painter.computeDistanceToActualBaseline(TextBaseline.alphabetic);
              painter.paint(canvas, Offset(left, top + 2 * q - baseline));
              left += painter.width + q / 2;
              painter.dispose();
              row += ' ${waiting.removeLast().text}';
            }
            rows.add(row);
          }
          final picture = recorder.endRecording();
          final image = await picture.toImage(size.width.toInt(), size.height.toInt());
          final bytes = (await image.toByteData())!;
          final alpha = Uint32List.sublistView(bytes);
          bool hasInk(double y) {
            final start = y.toInt() * image.width;
            return Iterable<int>.generate(
              image.width,
              (x) => alpha[start + x] >>> 24,
            ).any((a) => a > 60);
          }

          for (final (i, row) in rows.indexed) {
            final baseline = i * rowHeight + 2 * q;
            expect(hasInk(baseline - 4), isTrue);
            for (var y = i * rowHeight; y < (i + 1) * rowHeight; y++) {
              if (y >= baseline - m.highlightAbove(pause: false) &&
                  y < baseline + m.markTop(deep: false)) {
                continue;
              }
              if (hasInk(y)) outside.add('${(y - baseline) / q}q in$row');
            }
          }
          image.dispose();
          picture.dispose();
        }
      });
      expect(outside, isEmpty);
    });
  });

  group('finding words', () {
    envTest('every word is found, in reading order', (tester) async {
      final l = layout(282);
      for (final word in l.ayah.words) {
        final line = l.lines[l.lineOf(word.loc.word)];
        expect(line.contains(word.loc), isTrue);
        expect(line.cellOf(word.loc)!.word, word);
      }
      expect(l.lines.first.cellOf(const WordLoc(2, 281, 1)), isNull);
      expect(l.lines.first.cellOf(null), isNull);
    });

    envTest('the highlight has room for a pause sign and moves nothing', (tester) async {
      final l = layout(2);
      final pause = l.rectOf(4);
      expect(pause.top, closeTo((1.80 - 1.90) * 30, 0.001));
      expect(pause.bottom, closeTo((1.80 + 0.80) * 30 + 10, 0.001));
      expect(l.rectOf(1).top, closeTo((1.80 - 1.45) * 30, 0.001));
      expect(l.rectOf(6).top, closeTo(l.lines.first.height + 0.10 * 30, 0.001));
      expect(pause.width, l.lines.first.cells[3].width + 2);
    });

    envTest('taps in gaps go to the nearest word', (tester) async {
      final line = layout(3).lines.last;
      final (a, b) = (line.cells[0], line.cells[1]);
      expect(line.cellAt(Offset(a.left - 1, 0)), a);
      expect(line.cellAt(Offset(b.right + 1, line.height)), b);
      // Beside the first word, on the ayah mark, and out in the empty part.
      expect(line.cellAt(Offset(a.right + 3, 10)), a);
      expect(line.cellAt(Offset(line.ayahMark!.left + 20, 40)), isNull);
      final short = layout(2, metrics: phoneGloss).lines.last;
      expect(short.cellAt(const Offset(5, 40)), isNull);
      expect(short.nearestTo(5), short.cells.last);
    });

    envTest('a long flashcard shows the lines around the word', (tester) async {
      final l = layout(282, metrics: const AyahMetrics.flashcard(q: 28, gap: 3));
      List<int> shown(int word) => [for (final x in l.linesAround(word)) x.index];
      final last = l.lines.length - 1;
      expect(shown(1), [0, 1, 2]);
      expect(shown(128), [last - 2, last - 1, last]);
      final middle = l.lineOf(60);
      expect(shown(60), [middle - 1, middle, middle + 1]);
      expect(layout(3).linesAround(2).length, 2);
    });
  });

  envTest('2:282 is laid out well inside a frame', (tester) async {
    for (final metrics in [phone, phoneGloss]) {
      layout(282, metrics: metrics);
      final watch = Stopwatch()..start();
      for (var i = 0; i < 20; i++) {
        layout(282, metrics: metrics);
      }
      final each = watch.elapsedMicroseconds / 20;
      debugPrint('2:282, ${metrics.showGloss ? 'with' : 'no'} glosses: ${each.round()} µs');
      expect(each, lessThan(4000));
    }
  });

  group('AyahLineView', () {
    Future<void> pump(WidgetTester tester, Widget child) => pumpShot(
      tester,
      AppFrame(
        repo: env.repo,
        store: env.store,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 100),
          child: Align(alignment: Alignment.topLeft, child: child),
        ),
      ),
      ShotSize.phone,
    );

    envTest('tap and hold reach the nearest word; the ayah mark is free', (tester) async {
      final haptics = <Object?>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (
        call,
      ) async {
        if (call.method == 'HapticFeedback.vibrate') haptics.add(call.arguments);
        return null;
      });
      final line = layout(3).lines.last;
      final calls = <String>[];
      await pump(
        tester,
        GestureDetector(
          onTap: () => calls.add('around'),
          child: AyahLineView(
            line,
            onTap: (w) => calls.add('tap ${w.loc}'),
            onLongPress: (w) => calls.add('hold ${w.loc}'),
          ),
        ),
      );
      final origin = tester.getTopLeft(find.byType(AyahLineView));
      final gap = Offset(line.cells[1].right + 1, 2);
      await tester.tapAt(origin + gap);
      await tester.pump(kDoubleTapTimeout);
      expect(calls, ['tap 2:3:6']);

      final press = await tester.startGesture(origin + Offset(line.cells[2].centre, 80));
      await tester.pump(const Duration(milliseconds: 440));
      expect(calls.length, 1);
      await tester.pump(const Duration(milliseconds: 20));
      expect(calls.last, 'hold 2:3:7');
      expect(haptics, ['HapticFeedbackType.lightImpact']);
      await press.up();

      await tester.tapAt(origin + Offset(line.ayahMark!.left + 20, 40));
      await tester.pump(kDoubleTapTimeout);
      expect(calls, ['tap 2:3:6', 'hold 2:3:7', 'around']);
    });

    envTest('only the line with a changed lemma repaints', (tester) async {
      await pump(tester, AyahBlock(ayah: ayah(3), metrics: phone));
      final lines = find.descendant(
        of: find.byType(AyahLineView),
        matching: find.byWidgetPredicate((w) => w is RepaintBoundary),
      );
      List<Layer?> pictures() => [
        for (final e in lines.evaluate())
          ((e.renderObject! as RenderRepaintBoundary).debugLayer! as OffsetLayer).firstChild,
      ];
      final before = pictures();
      env.store.setFlag(lemma(3, 2), Flag.meaning, true);
      await settle(tester);
      final after = pictures();
      expect(after[0], isNot(same(before[0])));
      expect(after[1], same(before[1]));
    });

    envTest('the block lays out at its width and windows long ayahs', (tester) async {
      await pump(
        tester,
        AyahBlock(
          ayah: ayah(282),
          metrics: const AyahMetrics.flashcard(q: 28, gap: 3),
          selected: const WordLoc(2, 282, 10),
          maxLines: 3,
        ),
      );
      final shown = tester.widgetList<AyahLineView>(find.byType(AyahLineView)).toList();
      expect([for (final view in shown) view.line.index], [0, 1, 2]);
      expect(
        tester.getSize(find.byType(AyahBlock)),
        Size(350, shown.fold(0.0, (sum, view) => sum + view.line.height)),
      );
    });

    envTest('a gloss fades when it is hidden or revealed, only in its own line', (tester) async {
      Widget block({required bool guessing}) => AyahBlock(
        ayah: ayah(3),
        metrics: phoneGloss,
        hidesGloss: (w) => guessing && w.loc.word == 2,
      );
      // The layers each line paints: one for every gloss on its way.
      List<int> layers() => [
        for (final line in tester.widgetList<AyahLineView>(find.byType(AyahLineView)))
          () {
            final paint = find.descendant(
              of: find.byWidget(line),
              matching: find.byType(CustomPaint),
            );
            final canvas = _LayerCounter();
            tester.widget<CustomPaint>(paint).painter!.paint(canvas, tester.getSize(paint));
            return canvas.layers;
          }(),
      ];

      final all = layout(3, metrics: phoneGloss).lines.length;
      await pump(tester, block(guessing: false));
      expect(layers(), List.filled(all, 0));
      expect(tester.binding.transientCallbackCount, 0);

      for (final guessing in [true, false]) {
        await tester.pumpWidget(const SizedBox());
        await pump(tester, block(guessing: !guessing));
        await tester.pumpWidget(
          RepaintBoundary(
            key: const ValueKey('shot-boundary'),
            child: AppFrame(
              repo: env.repo,
              store: env.store,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 100),
                child: Align(
                  alignment: Alignment.topLeft,
                  child: block(guessing: guessing),
                ),
              ),
            ),
          ),
        );
        expect(tester.binding.transientCallbackCount, 1);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 80));
        expect(layers(), [2, for (var i = 1; i < all; i++) 0], reason: 'one goes, one comes');
        await tester.pump(const Duration(milliseconds: 100));
        expect(layers(), List.filled(all, 0));
      }

      // With less motion there is nothing to wait for.
      tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
        disableAnimations: true,
      );
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      final guessing = ValueNotifier(false);
      addTearDown(guessing.dispose);
      await pump(
        tester,
        ValueListenableBuilder(
          valueListenable: guessing,
          builder: (context, value, _) => block(guessing: value),
        ),
      );
      guessing.value = true;
      await tester.pump();
      expect(layers(), List.filled(all, 0));
    });

    envTest('screen readers hear one node per word', (tester) async {
      final handle = tester.ensureSemantics();
      final calls = <String>[];
      Widget block({bool guessing = false}) => AyahBlock(
        ayah: ayah(4),
        metrics: phone,
        selected: const WordLoc(2, 4, 2),
        hidesGloss: (w) => guessing && w.loc.word == 2,
        onTap: (w) => calls.add('tap ${w.loc}'),
        onLongPress: (w) => calls.add('hold ${w.loc}'),
      );
      await pump(tester, block());
      final word = find.semantics.byLabel(
        "yu'minūna, believe. Learning. Root known, family known, meaning not yet.",
      );
      expect(word, findsOne);
      expect(word.evaluate().single.getSemanticsData().flagsCollection.isSelected, Tristate.isTrue);
      final fresh = find.semantics.byLabel(
        RegExp(r'^yūqinūna, .*\. Not collected\. You have met its root\.$'),
      );
      expect(fresh, findsOne);

      final collect = CustomSemanticsAction.getIdentifier(
        const CustomSemanticsAction(label: 'Collect'),
      );
      expect(word.evaluate().single.getSemanticsData().customSemanticsActionIds, isEmpty);
      final node = fresh.evaluate().single;
      expect(node.getSemanticsData().customSemanticsActionIds, [collect]);
      node.owner!.performAction(node.id, SemanticsAction.customAction, collect);
      node.owner!.performAction(node.id, SemanticsAction.tap);
      expect(calls, ['hold 2:4:12', 'tap 2:4:12']);

      // In reading order, whatever the direction on screen.
      final heard = [
        for (final n in tester.semantics.simulatedAccessibilityTraversal())
          if (n.label.isNotEmpty) n.label.split(RegExp('[,.]')).first,
      ];
      expect(heard, [for (final w in ayah(4).words) w.translit]);

      await pump(tester, block(guessing: true));
      expect(find.semantics.byLabel(RegExp(r"^yu'minūna\. Learning\.")), findsOne);

      env.store.collect(lemma(4, 12));
      await settle(tester);
      expect(find.semantics.byLabel(RegExp(r'^yūqinūna, .*\. Learning\.')), findsOne);
      handle.dispose();
    });
  });
}

class _LayerCounter implements Canvas {
  int layers = 0;

  @override
  void saveLayer(Rect? bounds, Paint paint) => layers++;

  @override
  Float64List getTransform() => Matrix4.identity().storage;

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}
