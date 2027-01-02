import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/features/word/know_rows.dart';
import 'package:mufradat/features/word/word_controller.dart';
import 'package:mufradat/features/word/word_panel.dart';
import 'package:mufradat/features/word/word_revision.dart';
import 'package:mufradat/features/word/word_sheet.dart';
import 'package:mufradat/l10n/l10n.dart';
import 'package:mufradat/ui/shell/shell.dart';

import '../support/bangla.dart';
import '../support/shots.dart';

const _amana = WordLoc(2, 3, 2); // يُؤْمِنُونَ: root and family
const _min = WordLoc(2, 4, 8); // مِن: no root, no family

/// "Your revision" and the line at the top of the panel in Bangla, at the
/// smallest phones with large text, on a tablet and a desktop, light and dark.
/// Look at the pictures `bn-revision-*` in test/shots/out.
void main() {
  late DateTime now;
  setUp(() => now = DateTime(2026, 12, 20, 12));

  /// Grades [lemma] once for each answer, each time when it is due again.
  void history(UserStore store, Lemma lemma, List<(bool, bool, bool)> answers) {
    for (final (root, family, meaning) in answers) {
      store.grade(lemma, root: root, family: family, meaning: meaning);
      final due = DateTime.fromMillisecondsSinceEpoch(store.entryOf(lemma)!.sched.due);
      now = (due.isAfter(now) ? due : now).add(const Duration(hours: 8));
    }
  }

  const all = (true, true, true);
  const noMeaning = (true, true, false);

  /// The states a word can be in, each with what makes it so, and where it is
  /// opened from.
  final states = <String, (WordLoc, WordOrigin, void Function(UserStore, Lemma))>{
    'settling': (
      _amana,
      WordOrigin.library,
      (store, lemma) {
        store.collect(lemma);
        history(store, lemma, [all, all, noMeaning, all, all, all]);
        now = DateTime(2026, 12, 30, 9);
      },
    ),
    'guessing': (
      _amana,
      WordOrigin.reader,
      (store, lemma) {
        store.collect(lemma);
        history(store, lemma, [all, noMeaning]);
      },
    ),
    'starting': (_amana, WordOrigin.library, (store, lemma) => store.collect(lemma)),
    'remembered': (
      _min,
      WordOrigin.library,
      (store, lemma) {
        store.collect(lemma);
        history(store, lemma, [all, (false, false, false), all]);
        store.setRemembered(lemma, true);
      },
    ),
    'top': (
      _min,
      WordOrigin.library,
      (store, lemma) {
        store.collect(lemma);
        history(store, lemma, List.filled(8, all));
        store.grade(lemma, root: true, family: true, meaning: true);
      },
    ),
  };

  for (final (at, size, width, textScale, brightness) in [
    ('320', ShotSize.phone, 320.0, 1.0, Brightness.light),
    ('320-large', ShotSize.phone, 320.0, 1.3, Brightness.dark),
    ('360', ShotSize.phone, 360.0, 1.0, Brightness.dark),
    ('360-large', ShotSize.phone, 360.0, 1.3, Brightness.light),
    ('tablet', ShotSize.tablet, 0.0, 1.0, Brightness.light),
    ('tablet-dark', ShotSize.tablet, 0.0, 1.0, Brightness.dark),
    ('desktop', ShotSize.desktop, 0.0, 1.0, Brightness.light),
    ('desktop-large', ShotSize.desktop, 0.0, 1.3, Brightness.dark),
  ]) {
    shotTest('bn-revision-$at', (tester) async {
      final env = await ShotEnv.load(tester, empty: true, language: AppLanguage.bn);
      final repo = env.repo;
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      for (final MapEntry(key: name, value: (loc, origin, prepare)) in states.entries) {
        now = DateTime(2026, 12, 20, 12);
        late UserStore store;
        late Word word;
        await tester.runAsync(() async {
          store = await UserStore.open(
            repo: repo,
            storage: MemoryStorage(),
            clock: () => now,
            autosave: false,
          );
          word = await repo.wordAt(loc);
        });
        store.updateSettings((s) => s.copyWith(language: AppLanguage.bn));
        // More than five words, so that the key to the marks is not shown.
        for (final other in repo.lemmas.skip(100).take(5)) {
          store.collect(other);
        }
        final lemma = repo.lemmaOf(word)!;
        prepare(store, lemma);
        final words = WordController(repo: repo, store: store);
        final phone = size == ShotSize.phone;
        await pumpShot(
          tester,
          AppFrame(
            repo: repo,
            store: store,
            nav: RecordingAppNav(),
            brightness: brightness,
            child: phone
                ? WordSheet(controller: words)
                : Align(
                    alignment: Alignment.centerRight,
                    child: SizedBox(
                      width: WindowClass.forWidth(size.size.width).wordPaneWidth,
                      child: WordPanel(controller: words, onClose: words.close),
                    ),
                  ),
          ),
          size,
        );
        if (phone) {
          tester.view.physicalSize = Size(width, 1700) * size.pixelRatio;
          await settle(tester);
        }
        words.open(word, origin: origin);
        await settle(tester);
        if (phone) {
          await tester.dragFrom(Offset(width / 2, 850), const Offset(0, -1700));
          await settle(tester);
        }

        expect(tester.takeException(), isNull, reason: name);
        expect(find.text(l10n.word.yourRevision), findsOneWidget, reason: name);
        for (final within in [find.byType(WordRevision), find.byType(KnowRows)]) {
          _expectNothingCut(tester, within: within);
        }
        expect(latinTexts(tester, within: find.byType(WordRevision)), isEmpty, reason: name);
        final entry = store.entryOf(lemma)!;
        if (entry.status == WordStatus.remembered) {
          expect(find.text(l10n.word.notAsked), findsOneWidget);
          expect(find.text(l10n.common.stage(WordStage.remembered)), findsOneWidget);
        } else {
          expect(find.text(l10n.common.stage(stageOf(entry))), findsOneWidget, reason: name);
          expect(
            find.text(returnLine(entry, now.millisecondsSinceEpoch)),
            findsOneWidget,
            reason: name,
          );
        }
        // In a pane the section is further down than the window reaches.
        if (!phone) {
          await tester.ensureVisible(find.byType(WordRevision));
          await settle(tester);
        }
        await snap(tester, 'bn-revision-$at-$name');
        await tester.pumpWidget(const SizedBox());
        words.dispose();
      }
    });
  }
}

/// `expectNothingCut`, but for text with a widget in it (a note holds its
/// pencil), which cannot be asked for its narrowest width; an overflow there
/// shows in the pictures.
void _expectNothingCut(WidgetTester tester, {required Finder within}) {
  for (final element in find.descendant(of: within, matching: find.byType(RichText)).evaluate()) {
    final box = element.renderObject! as RenderParagraph;
    final text = box.text.toPlainText();
    expect(box.didExceedMaxLines, isFalse, reason: 'cut: "$text"');
    if (text.contains('\uFFFC')) continue;
    final needed = box.softWrap ? box.getMinIntrinsicWidth(double.infinity) : box.textSize.width;
    expect(box.size.width, greaterThanOrEqualTo(needed - 1), reason: 'too wide: "$text"');
  }
}
