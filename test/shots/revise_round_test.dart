import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/app.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/features/revise/revise_screen.dart';
import 'package:mufradat/features/revise/session_view.dart';
import 'package:mufradat/features/statistics/statistics_page.dart';
import 'package:mufradat/features/statistics/study_figures.dart';
import 'package:mufradat/features/word/word_panel.dart';
import 'package:mufradat/l10n/l10n.dart';
import 'package:mufradat/ui/widgets/widgets.dart';

import '../statistics_test.dart' show freshStore, studyHistory;
import '../support/bangla.dart';
import '../support/shots.dart';

/// Every screen of the revision round in the real app, in both languages and
/// themes, from the smallest phone to the desktop: Revise start, the card's
/// front, Reveal and grading, the summary, the word panel with "Your
/// revision", and Statistics empty, on the first days and full. Look at the
/// pictures in `test/shots/out` (round-…).
typedef _Window = ({String name, ShotSize size, Size? exact, double scale});

const List<_Window> _windows = [
  (name: '320', size: ShotSize.phone, exact: Size(320, 568), scale: 1),
  (name: '360-large', size: ShotSize.phone, exact: Size(360, 800), scale: 1.3),
  (name: 'tablet', size: ShotSize.tablet, exact: null, scale: 1),
  (name: 'desktop', size: ShotSize.desktop, exact: null, scale: 1),
];

void main() {
  for (final language in AppLanguage.values) {
    for (final theme in [AppTheme.light, AppTheme.dark]) {
      for (final window in _windows) {
        final name =
            'round-${language.name}-${window.name}${theme == AppTheme.dark ? '-dark' : ''}';

        shotTest('$name: the first days, a session and its end, then no words', (tester) async {
          final repo = (await ShotEnv.load(tester, language: language)).repo;
          final store = await freshStore(tester, repo, words: 6);
          await _app(tester, repo, store, window, language, theme);
          _check(tester, find.byType(ReviseScreen), language);
          await snap(tester, '$name-start');

          await _tap(tester, l10n.statistics.title);
          _check(tester, find.byType(StatisticsPage), language);
          await snap(tester, '$name-stats-first');
          await tester.tap(find.byType(BackLink));
          await settle(tester);

          await _tap(tester, l10n.revise.start);
          _check(tester, find.byType(SessionView), language);
          await snap(tester, '$name-front');
          await _tap(tester, l10n.card.reveal);
          _check(tester, find.byType(SessionView), language);
          await snap(tester, '$name-reveal');
          // All known: the step line fills.
          await _tap(
            tester,
            [
              l10n.revise.allThree,
              l10n.revise.both,
              l10n.common.notYet,
            ].firstWhere((label) => find.text(label).evaluate().isNotEmpty),
          );
          _check(tester, find.byType(SessionView), language);
          await snap(tester, '$name-grading');
          await _tap(tester, l10n.card.nextWord);
          await _tap(tester, l10n.card.endSession);
          expect(find.text(l10n.revise.movedUp(1)), findsOneWidget);
          _check(tester, find.byType(ReviseScreen), language);
          await snap(tester, '$name-summary');
          await _tap(tester, l10n.revise.done);

          await _tap(tester, l10n.statistics.title);
          for (final entry in [...store.entries]) {
            store.remove(entry.lemma);
          }
          await settle(tester);
          _check(tester, find.byType(StatisticsPage), language);
          await snap(tester, '$name-stats-empty');
          await tester.pump(const Duration(seconds: 7)); // the undo bar
          await settle(tester);
        });

        shotTest('$name: six weeks of revision, and a word from Statistics', (tester) async {
          final repo = (await ShotEnv.load(tester, language: language)).repo;
          final store = await studyHistory(tester, repo);
          await _app(tester, repo, store, window, language, theme);
          await _tap(tester, l10n.statistics.title);
          _check(tester, find.byType(StatisticsPage), language);
          await snap(tester, '$name-stats');
          final scroll = tester
              .state<ScrollableState>(
                find
                    .descendant(of: find.byType(StatisticsPage), matching: find.byType(Scrollable))
                    .first,
              )
              .position;
          scroll.jumpTo(scroll.maxScrollExtent);
          await settle(tester);
          await snap(tester, '$name-stats-end');

          final entry = worthAnotherLook(store.entries).first;
          await tester.ensureVisible(find.byKey(ValueKey(entry.lemma.id)));
          await settle(tester);
          await tester.tap(find.byKey(ValueKey(entry.lemma.id)));
          await settle(tester);
          await tester.ensureVisible(find.text(l10n.word.yourRevision));
          await settle(tester);
          _check(tester, find.byType(WordPanel), language);
          await snap(tester, '$name-panel');
        });
      }
    }
  }
}

Future<void> _app(
  WidgetTester tester,
  QuranRepo repo,
  UserStore store,
  _Window window,
  AppLanguage language,
  AppTheme theme,
) async {
  store.updateSettings((s) => s.copyWith(language: language, theme: theme));
  tester.platformDispatcher.textScaleFactorTestValue = window.scale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await pumpShot(tester, MufradatApp(repo: repo, store: store), window.size);
  if (window.exact case final exact?) {
    tester.view.physicalSize = exact * window.size.pixelRatio;
    await settle(tester);
  }
  await _tap(tester, l10n.common.revise);
}

Future<void> _tap(WidgetTester tester, String label) async {
  await tester.ensureVisible(find.text(label).last);
  await settle(tester);
  await tester.tap(find.text(label).last);
  await settle(tester);
}

/// Nothing overflows or is cut, and Bangla shows no Latin text but the
/// transliteration of a word.
void _check(WidgetTester tester, Finder within, AppLanguage language) {
  expect(tester.takeException(), isNull);
  for (final element in find.descendant(of: within, matching: find.byType(RichText)).evaluate()) {
    final box = element.renderObject! as RenderParagraph;
    final text = box.text.toPlainText();
    expect(box.didExceedMaxLines, isFalse, reason: 'cut: "$text"');
    // A text with a widget in it (a mark, the pencil) cannot be measured.
    if (!box.text.visitChildren((span) => span is! PlaceholderSpan)) continue;
    expect(
      box.size.width,
      greaterThanOrEqualTo(
        box.softWrap ? box.getMinIntrinsicWidth(double.infinity) - 1 : box.textSize.width - 1,
      ),
      reason: 'too wide: "$text"',
    );
  }
  if (language == AppLanguage.bn) {
    final latin = latinTexts(tester, within: within);
    expect(
      latin.where((t) => !RegExp(r'^[a-zāīūḥṣḍṭẓʿʾ\- ]+$', caseSensitive: false).hasMatch(t)),
      isEmpty,
    );
  }
}
