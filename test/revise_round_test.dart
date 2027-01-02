import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/app.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/features/revise/edge_fades.dart';
import 'package:mufradat/features/revise/revise_session.dart';
import 'package:mufradat/features/revise/session_view.dart';
import 'package:mufradat/features/statistics/statistics_page.dart';
import 'package:mufradat/features/statistics/study_figures.dart';
import 'package:mufradat/features/word/word_panel.dart';
import 'package:mufradat/l10n/l10n.dart';
import 'package:mufradat/ui/shell/shell.dart';
import 'package:mufradat/ui/theme/theme.dart';
import 'package:mufradat/ui/widgets/widgets.dart';

import 'statistics_test.dart' show studyHistory;
import 'support/shots.dart';

/// The revision round as a whole (revise spec 7.1): what the packages only
/// saw apart. The session counts what moved up and the summary says it; the
/// link on Revise start opens the real Statistics page, and a root page opened
/// from a word there leads back to it; the card fits the smallest phone.
void main() {
  group('a session to its end', () {
    testWidgets('the summary says how many words moved up a step', (tester) async {
      final env = await ShotEnv.load(tester, empty: true);
      _collect(env, 3);
      await _inApp(tester, env.store, env.repo);
      await _tap(tester, 'Start');
      await _answer(tester, known: true);
      await _answer(tester, known: false);
      await _answer(tester, known: true, last: true);
      expect(find.text('2 words moved up a step.'), findsOneWidget);
    });

    testWidgets('one word is "1 word", and a word marked remembered does not count', (
      tester,
    ) async {
      final env = await ShotEnv.load(tester, empty: true);
      _collect(env, 2);
      await _inApp(tester, env.store, env.repo);
      await _tap(tester, 'Start');
      await _answer(tester, known: true);
      await _tap(tester, 'Reveal');
      await _tap(tester, 'Mark remembered');
      expect(find.text('1 word moved up a step.'), findsOneWidget);
      await tester.pump(const Duration(seconds: 7)); // the undo bar
      await settle(tester);
    });
  });

  group('Statistics from Revise start', () {
    testWidgets('the link opens the page with its blocks', (tester) async {
      final repo = (await ShotEnv.load(tester)).repo;
      final store = await studyHistory(tester, repo);
      await _inApp(tester, store, repo);
      await _tap(tester, 'Statistics');
      expect(find.byType(StatisticsPage), findsOneWidget);
      for (final label in ['In the Quran', 'Last 4 weeks', 'What you know', 'Worth another look']) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      await tester.tap(find.byType(BackLink));
      await settle(tester);
      expect(find.byType(StatisticsPage), findsNothing);
    });

    testWidgets('a root page opened from a word there leads back to the page', (tester) async {
      final repo = (await ShotEnv.load(tester)).repo;
      final store = await studyHistory(tester, repo);
      await _inApp(tester, store, repo, size: ShotSize.desktop);
      await _tap(tester, 'Statistics');
      final entry = worthAnotherLook(store.entries).first;
      await tester.ensureVisible(find.byKey(ValueKey(entry.lemma.id)));
      await settle(tester);
      await tester.tap(find.byKey(ValueKey(entry.lemma.id)));
      await settle(tester);
      final root = repo.rootOf(entry.lemma)!;
      AppNav.of(tester.element(find.byType(WordPanel))).openRoot(root);
      await settle(tester);
      final back = tester.widget<BackLink>(find.byType(BackLink).last);
      expect(back.label, isNull, reason: 'the plain way back, not "Revise"');
      expect(find.text('Back'), findsOneWidget);
      await tester.tap(find.text('Back'));
      await settle(tester);
      expect(find.byType(StatisticsPage), findsOneWidget);
      expect(find.text('Worth another look'), findsOneWidget);
    });
  });

  group('the card fits the smallest phone', () {
    for (final language in AppLanguage.values) {
      for (final font in ArabicFont.values) {
        for (final scale in [1.0, 1.3]) {
          testWidgets('${language.name}, ${font.name}, scale $scale', (tester) async {
            final env = await ShotEnv.load(tester, empty: true, font: font, language: language);
            final repo = env.repo;
            final now = shotNow.millisecondsSinceEpoch;
            // The longest ayah, and a word asked for the first time.
            for (final (i, loc) in const [WordLoc(2, 282, 10), WordLoc(2, 2, 2)].indexed) {
              final lemma = repo.lemmaOf(
                repo.surahIfLoaded(2)!.ayah(loc.ayah).words[loc.word - 1],
              )!;
              env.store.collect(lemma, at: loc);
              if (i == 0) env.store.setFlag(lemma, Flag.root, true);
              expect(env.store.entryOf(lemma)!.sched.due, lessThanOrEqualTo(now));
            }
            tester.platformDispatcher.textScaleFactorTestValue = scale;
            addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
            final session = ReviseSession(env.store, limit: 20);
            addTearDown(session.dispose);
            await pumpShot(
              tester,
              AppFrame(repo: repo, store: env.store, child: SessionView(session)),
              ShotSize.phone,
            );
            tester.view.physicalSize = const Size(320, 568) * ShotSize.phone.pixelRatio;
            await settle(tester);
            for (var card = 0; card < 2; card++) {
              await _tapText(tester, l10n.card.reveal);
              _expectMeaningShows(tester);
              expect(tester.takeException(), isNull);
              await _tapText(tester, l10n.revise.allThree, orElse: l10n.revise.both);
              expect(tester.takeException(), isNull);
              if (card == 0) await _tapText(tester, l10n.card.nextWord);
            }
          });
        }
      }
    }
  });
}

/// Collects [count] words of the second surah, all due.
void _collect(ShotEnv env, int count) {
  final lemmas = <Lemma>{
    for (final ayah in env.repo.surahIfLoaded(2)!.ayahs.take(40))
      for (final word in ayah.words) ?env.repo.lemmaOf(word),
  }.where((l) => l.hasRoot).take(count).toList();
  expect(lemmas, hasLength(count));
  lemmas.forEach(env.store.collect);
}

/// The real app on the Revise tab.
Future<void> _inApp(
  WidgetTester tester,
  UserStore store,
  QuranRepo repo, {
  ShotSize size = ShotSize.phone,
}) async {
  await pumpShot(tester, MufradatApp(repo: repo, store: store), size);
  await tester.tap(find.text('Revise').last);
  await settle(tester);
}

Future<void> _tap(WidgetTester tester, String text) async {
  await tester.tap(find.text(text).last);
  await settle(tester);
}

Future<void> _tapText(WidgetTester tester, String text, {String? orElse}) async {
  final label = orElse != null && find.text(text).evaluate().isEmpty ? orElse : text;
  await tester.ensureVisible(find.text(label).last);
  await tester.tap(find.text(label).last);
  await settle(tester);
}

/// Reveals the card on screen, grades it all known or not, and goes on.
Future<void> _answer(WidgetTester tester, {required bool known, bool last = false}) async {
  await _tap(tester, 'Reveal');
  if (known) await _tap(tester, find.text('All three').evaluate().isEmpty ? 'Both' : 'All three');
  await _tap(tester, last ? 'Finish' : 'Next word');
}

/// The meaning is inside the card's view after Reveal, clear of its fade.
void _expectMeaningShows(WidgetTester tester) {
  final view = tester.getRect(find.byType(EdgeFades));
  final position = tester
      .state<ScrollableState>(
        find.descendant(of: find.byType(EdgeFades), matching: find.byType(Scrollable)).first,
      )
      .position;
  final meaning = tester.getRect(
    find.byWidgetPredicate(
      (w) =>
          w is Text &&
          w.style?.fontSize == AppType.answer.fontSize &&
          w.style?.fontFamily == AppType.answer.fontFamily,
    ),
  );
  final clear = position.extentAfter > 1 ? EdgeFades.height : 0;
  expect(meaning.bottom, lessThanOrEqualTo(view.bottom - clear + 0.01));
  expect(meaning.top, greaterThanOrEqualTo(view.top));
}
