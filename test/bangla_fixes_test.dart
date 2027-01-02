import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/features/word/word_controller.dart';
import 'package:mufradat/features/word/word_sections.dart';
import 'package:mufradat/features/word/word_sheet.dart';
import 'package:mufradat/l10n/l10n.dart';
import 'package:mufradat/ui/shell/shell.dart';
import 'package:mufradat/ui/theme/theme.dart';

import 'support/bangla.dart';
import 'support/shots.dart';

/// What the seven translations of the screens left over: the undo bar on a
/// narrow phone, Bangla numbers, the short way back. Look at the pictures in
/// `test/shots/out`, their names begin with `bn-fixes`.
void main() {
  group('the undo bar', _undoBar);
  group('numbers', _numbers);
  group('the labels of the breakdown', _breakdownLabels);

  test('the short way back is a common text', () {
    expect(L10n.en.common.backShort, 'Back');
    expect(L10n.bn.common.backShort, 'ফিরুন');
  });
}

// ----------------------------------------------------------------- undo bar

/// The messages of the undo bar; the longest of each language among them.
List<(String, String Function(), WordLoc?)> _messages() => [
  ('removed', () => l10n.word.removed, null),
  ('collected', () => l10n.common.collectedNow, const WordLoc(15, 22, 8)),
  ('remembered', () => l10n.common.markedRemembered, null),
  ('learning', () => l10n.word.learningAgain, null),
  ('imported', () => l10n.backup.imported(1214), null),
  ('browser', () => l10n.links.noBrowser, null),
];

/// How many lines the message in [text] takes; a line of the bar is 20 high.
int _lines(WidgetTester tester, Finder text, double scale) =>
    (tester.getSize(text).height / (20 * scale)).round();

Finder get _bar =>
    find.ancestor(of: find.text(l10n.common.undo), matching: find.byType(Container)).first;

void _undoBar() {
  for (final language in AppLanguage.values) {
    for (final width in [320.0, 360.0]) {
      for (final scale in [1.0, 1.3]) {
        final at = '${language.name}-${width.toInt()}-$scale';
        shotTest('no message is cut, $at', (tester) async {
          final env = await ShotEnv.load(tester, language: language);
          await tester.runAsync(() => env.repo.surah(15));
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          await pumpShot(
            tester,
            AppFrame(
              repo: env.repo,
              store: env.store,
              child: const ColoredBox(
                color: Colors.white,
                child: Center(child: Text('—')),
              ),
            ),
            ShotSize.phone,
          );
          tester.view.physicalSize = Size(width, 700) * tester.view.devicePixelRatio;
          await settle(tester);
          final context = tester.element(find.text('—'));
          for (final (name, message, loc) in _messages()) {
            final word = loc == null
                ? null
                : AppScope.of(context).script.plainTextOf(await env.repo.wordAt(loc));
            UndoBar.tell(context, message, word: word, onUndo: () {});
            await tester.pumpAndSettle(const Duration(milliseconds: 50));
            final texts = find.descendant(of: _bar, matching: find.byType(RichText));
            for (final element in texts.evaluate()) {
              final box = element.renderObject! as RenderParagraph;
              expect(box.didExceedMaxLines, isFalse, reason: '$at $name');
            }
            final bar = tester.getRect(_bar);
            final lines = _lines(tester, texts.first, scale);
            // Inside the bar with room for the signs above and below.
            final text = tester.getRect(texts.first);
            expect(text.top - bar.top, greaterThanOrEqualTo(lines == 1 ? 10 : 9.9));
            expect(bar.bottom - text.bottom, greaterThanOrEqualTo(9.9));
            expect(bar.height, greaterThanOrEqualTo(48 * scale - 0.01));
            expect(bar.bottom, lessThanOrEqualTo(700));
            if (lines == 1) expect(bar.height, closeTo(48 * scale, 0.01), reason: name);
            await snap(tester, 'bn-fixes-undo-$name-$at');
            UndoBar.hide(context);
            await tester.pumpAndSettle();
          }
        });
      }
    }
  }

  shotTest('in English at today\'s sizes it is one line, 48 high', (tester) async {
    final env = await ShotEnv.load(tester);
    await pumpShot(
      tester,
      AppFrame(
        repo: env.repo,
        store: env.store,
        child: const ColoredBox(
          color: Colors.white,
          child: Center(child: Text('—')),
        ),
      ),
      ShotSize.phone,
    );
    final context = tester.element(find.text('—'));
    for (final (name, message, _) in _messages()) {
      UndoBar.tell(context, message, onUndo: () {});
      await tester.pumpAndSettle(const Duration(milliseconds: 50));
      final texts = find.descendant(of: _bar, matching: find.byType(RichText));
      expect(_lines(tester, texts.first, 1), 1);
      expect(tester.getRect(_bar).height, 48, reason: name);
      UndoBar.hide(context);
      await tester.pumpAndSettle();
    }
  });

  shotTest('two lines at the top of a region stay below its top', (tester) async {
    final env = await ShotEnv.load(tester, language: AppLanguage.bn);
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpShot(
      tester,
      AppFrame(
        repo: env.repo,
        store: env.store,
        child: const Padding(
          padding: EdgeInsets.only(top: 60),
          child: UndoBarRegion(gutter: 20, atTop: true, child: Center(child: Text('—'))),
        ),
      ),
      ShotSize.phone,
    );
    tester.view.physicalSize = const Size(320, 700) * tester.view.devicePixelRatio;
    await settle(tester);
    UndoBar.tell(tester.element(find.text('—')), () => l10n.word.removed, onUndo: () {});
    await tester.pumpAndSettle(const Duration(milliseconds: 50));
    final bar = tester.getRect(_bar);
    expect(bar.height, greaterThan(48 * 1.3));
    expect(bar.top, moreOrLessEquals(72, epsilon: 0.01));
    UndoBar.hide(tester.element(find.text('—')));
    await tester.pumpAndSettle();
  });
}

// ------------------------------------------------------------------ numbers

void _numbers() {
  // The guide, section 3: "Bangla grouping: three, then twos".
  test('Bangla groups three, then twos', () {
    final bn = L10n.bn.common;
    for (final (n, text) in [
      (7, '৭'),
      (999, '৯৯৯'),
      (1651, '১,৬৫১'),
      (77429, '৭৭,৪২৯'),
      (123456, '১,২৩,৪৫৬'),
      (1234567, '১২,৩৪,৫৬৭'),
      (123456789, '১২,৩৪,৫৬,৭৮৯'),
    ]) {
      expect(bn.number(n), text);
    }
    expect(L10n.en.common.number(1234567), '1,234,567');
    expect(bn.times(123456), '১,২৩,৪৫৬×');
    expect(bn.words(123456).text, '১,২৩,৪৫৬টি শব্দ');
  });
}

// ---------------------------------------------------- labels of the breakdown

double _width(String text, TextStyle style) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width;
}

/// The words of the Quran that carry the ten widest labels of harf and
/// pronouns, and the ten widest meanings, in the language that is on.
List<(String, Word)> _widest(List<Word> all) {
  final labels = <String, Word>{};
  final meanings = <String, Word>{};
  for (final word in all) {
    for (var i = 0; i < word.segments.length; i++) {
      final note = pieceNote(word, i);
      if (note == null) continue;
      // A word of one piece shows no breakdown: one of more pieces is taken.
      void add(Map<String, Word> found, String text) {
        if (text.isEmpty || (found[text]?.segments.length ?? 0) > 1) return;
        found[text] = word;
      }

      add(labels, note.label);
      add(meanings, note.meaning.isNotEmpty ? '(${note.meaning})' : note.remark);
    }
  }
  List<(String, Word)> top(Map<String, Word> found, TextStyle style) {
    final widths = {for (final text in found.keys) text: _width(text, style)};
    return (found.entries.toList()..sort((a, b) => widths[b.key]!.compareTo(widths[a.key]!)))
        .take(10)
        .map((e) => (e.key, e.value))
        .toList();
  }

  return [...top(labels, AppType.meta), ...top(meanings, AppType.gloss)];
}

void _breakdownLabels() {
  for (final language in AppLanguage.values) {
    shotTest('the ten widest labels and meanings, 360, text scale 1.3, ${language.name}', (
      tester,
    ) async {
      final env = await ShotEnv.load(tester, language: language);
      final all = <Word>[];
      await tester.runAsync(() async {
        await env.repo.loadPieceNotes();
        for (var s = 1; s <= 114; s++) {
          for (final ayah in (await env.repo.surah(s)).ayahs) {
            all.addAll(ayah.words);
          }
        }
      });
      env.store.updateSettings((s) => s.copyWith(pieceMeanings: true));
      setAppLanguage(language); // the notes are in it
      final widest = _widest(all);
      expect(widest, hasLength(20));

      final words = WordController(repo: env.repo, store: env.store);
      addTearDown(words.dispose);
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpShot(
        tester,
        AppFrame(
          repo: env.repo,
          store: env.store,
          child: WordSheet(controller: words),
        ),
        ShotSize.phone,
      );
      tester.view.physicalSize = const Size(360, 1700) * tester.view.devicePixelRatio;
      await settle(tester);
      for (final (i, (text, word)) in widest.indexed) {
        words.open(word);
        await settle(tester);
        if (i == 0) {
          await tester.dragFrom(const Offset(180, 850), const Offset(0, -1700));
          await settle(tester);
        }
        words.revealAll();
        await settle(tester);
        final breakdown = find.byType(Breakdown);
        expect(
          find.descendant(of: breakdown, matching: find.text(text)),
          findsWidgets,
          reason: '${word.loc.label}: $text',
        );
        expectNothingCut(tester, within: breakdown);
        final box = tester.getRect(breakdown);
        expect(box.left, greaterThanOrEqualTo(0));
        expect(box.right, lessThanOrEqualTo(360));
        await snap(tester, 'bn-fixes-breakdown-${language.name}-$i');
      }
    });
  }
}
