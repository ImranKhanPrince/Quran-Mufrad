import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/app.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/features/revise/revise_screen.dart';
import 'package:mufradat/features/revise/revise_session.dart';
import 'package:mufradat/features/revise/summary_view.dart';
import 'package:mufradat/features/statistics/statistics_page.dart';
import 'package:mufradat/ui/shell/shell.dart';
import 'package:mufradat/ui/theme/theme.dart';
import 'package:mufradat/ui/widgets/grow_line.dart';
import 'package:mufradat/ui/widgets/widgets.dart';

import 'support/shots.dart';

/// The end of a session that shows what moved, and the way from the revise
/// start screen to the statistics.
void main() {
  group('what moved', () {
    testWidgets('a line says how many words moved up, and none says nothing', (tester) async {
      final env = await ShotEnv.load(tester, empty: true);
      for (final (moved, said) in [
        (0, null),
        (1, '1 word moved up a step.'),
        (3, '3 words moved up a step.'),
      ]) {
        await _showSummary(tester, env, _summary(movedUp: moved));
        expect(find.textContaining('moved up'), said == null ? findsNothing : findsOneWidget);
        if (said != null) expect(find.text(said), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('the next word is named only while no other round is offered', (tester) async {
      final env = await ShotEnv.load(tester, empty: true);
      const next = (kind: WaitKind.days, count: 1);
      const said = 'The next word comes back in 1 day.';

      await _showSummary(tester, env, _summary(movedUp: 2), next: next);
      expect(find.text(said), findsOneWidget);
      await tester.pumpWidget(const SizedBox());

      await _showSummary(tester, env, _summary(movedUp: 2), next: next, another: true);
      expect(find.text('Another round'), findsOneWidget);
      expect(find.text(said), findsNothing);
      await tester.pumpWidget(const SizedBox());

      await _showSummary(tester, env, _summary());
      expect(find.textContaining('comes back'), findsNothing);
    });

    testWidgets('the two lines stand centred, 16 under the rest and 4 apart', (tester) async {
      final env = await ShotEnv.load(tester, empty: true);
      await _showSummary(tester, env, _summary(movedUp: 3), next: (kind: WaitKind.soon, count: 0));
      final up = tester.getRect(find.text('3 words moved up a step.'));
      final next = tester.getRect(find.text('The next word comes back soon.'));
      final last = tester.getRect(find.byType(GrowLine).last);
      expect(up.top - last.bottom, closeTo(16, 0.01));
      expect(next.top - up.bottom, closeTo(4, 0.01));
      final width = tester.view.physicalSize.width / tester.view.devicePixelRatio;
      for (final line in [up, next]) {
        expect(line.center.dx, closeTo(width / 2, 0.5));
      }
      final style = tester.widget<Text>(find.text('3 words moved up a step.')).style!;
      expect(style.fontSize, AppType.meta.fontSize);
      expect(style.color, AppColors.light.t2);
    });

    testWidgets('after a session the screen says what is true', (tester) async {
      // All known: a day on, and no other round.
      var env = await _session(tester, words: 2);
      await _answer(tester, known: true);
      await _answer(tester, known: true, last: true);
      expect(find.text('The next word comes back in 1 day.'), findsOneWidget);
      expect(find.text('Another round'), findsNothing);
      expect(find.text('Statistics'), findsNothing, reason: 'not linked from the summary');
      await tester.pumpWidget(const SizedBox());

      // Not known: it is back in ten minutes.
      env = await _session(tester, words: 1);
      await _answer(tester, known: false, last: true);
      expect(find.text('The next word comes back soon.'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());

      // One word left waiting: another round, and nothing about later.
      env = await _session(tester, words: 2);
      await _answer(tester, known: true);
      await _tap(tester, 'Skip');
      expect(env.store.dueCount, 1);
      expect(find.text('Another round'), findsOneWidget);
      expect(find.textContaining('next word'), findsNothing);
      await tester.pumpWidget(const SizedBox());

      // No word is being learned any more: there is no next one.
      env = await _session(tester, words: 1);
      await _tap(tester, 'Reveal');
      await _tap(tester, 'Mark remembered');
      expect(find.text('1 word revised'), findsOneWidget);
      expect(env.store.learningCount, 0);
      expect(find.textContaining('next word'), findsNothing);
      expect(find.text('Another round'), findsNothing);
      await tester.pump(const Duration(seconds: 7)); // the undo bar
      await settle(tester);
    });
  });

  group('the lines under the rows', () {
    testWidgets('each is as long as what was known, in the hue of its mark', (tester) async {
      final env = await ShotEnv.load(tester, empty: true);
      await _showSummary(tester, env, _summary());
      final lines = tester.widgetList<GrowLine>(find.byType(GrowLine)).toList();
      const c = AppColors.light;
      expect(
        [for (final l in lines) (l.share, l.color, l.index, l.height)],
        [(7 / 9, c.root, 0, 2.0), (2 / 6, c.family, 1, 2.0), (0.0, c.meaning, 2, 2.0)],
      );
      // 44 a row, the line with it, under the one hairline.
      expect(find.byType(Hairline), findsOneWidget);
      final tops = [for (var i = 0; i < 3; i++) tester.getTopLeft(find.byType(GrowLine).at(i)).dy];
      expect(tops[1] - tops[0], 44);
      expect(tops[2] - tops[1], 44);
      expect(tops[0] + 2 - tester.getBottomLeft(find.byType(Hairline)).dy, 44);
      for (final text in ['7 of 9', '2 of 6', '0 of 4']) {
        expect(find.text(text), findsOneWidget);
      }
    });

    testWidgets('a flag that no word has gives no row, and the lines still count from 0', (
      tester,
    ) async {
      final env = await ShotEnv.load(tester, empty: true);
      await _showSummary(
        tester,
        env,
        const ReviseSummary(
          stats: SessionStats(
            words: 1,
            rootKnown: 1,
            rootOf: 1,
            familyKnown: 0,
            familyOf: 0,
            meaningKnown: 1,
            meaningOf: 1,
            at: 1,
          ),
          last: null,
          improvedWords: 0,
          gains: [],
        ),
      );
      expect([for (final l in tester.widgetList<GrowLine>(find.byType(GrowLine))) l.index], [0, 1]);
    });

    testWidgets('they grow from nothing while the numbers stand', (tester) async {
      final env = await ShotEnv.load(tester, empty: true);
      final shown = await _appearing(tester, env);
      shown.value = true;
      await tester.pump();
      expect(find.text('7 of 9'), findsOneWidget);
      expect(_filled(tester), [0, 0, 0]);
      await tester.pump(const Duration(milliseconds: 200));
      final half = _filled(tester);
      expect(half[0], inExclusiveRange(0, 7 / 9));
      expect(find.text('7 of 9'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 500));
      expect(_filled(tester), [7 / 9, 2 / 6, 0]);
    });

    testWidgets('with animations off they are there at once', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
        disableAnimations: true,
      );
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      final env = await ShotEnv.load(tester, empty: true);
      final shown = await _appearing(tester, env);
      shown.value = true;
      await tester.pump();
      expect(_filled(tester), [7 / 9, 2 / 6, 0]);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('a row is read as before, the line says nothing', (tester) async {
      final handle = tester.ensureSemantics();
      final env = await ShotEnv.load(tester, empty: true);
      await _showSummary(tester, env, _summary(movedUp: 3));
      expect(find.bySemanticsLabel(RegExp('^Root\n7 of 9\$')), findsOneWidget);
      expect(find.bySemanticsLabel('3 words moved up a step.'), findsOneWidget);
      handle.dispose();
    });
  });

  group('touch', () {
    testWidgets('the summary is felt once as it opens, its buttons not at all', (tester) async {
      final felt = _haptics(tester);
      final env = await _session(tester, words: 2);
      expect(felt, isEmpty, reason: 'Start is not felt');
      await _answer(tester, known: true);
      await _tap(tester, 'Reveal');
      felt.clear(); // what the card did is its own
      await _tap(tester, 'Finish');
      expect(find.text('2 words revised'), findsOneWidget);
      expect(felt, ['HapticFeedbackType.lightImpact']);

      // Nor is it felt again when it is drawn again, in another language.
      env.store.updateSettings((s) => s.copyWith(language: AppLanguage.bn));
      await settle(tester);
      expect(felt, hasLength(1));
      env.store.updateSettings((s) => s.copyWith(language: AppLanguage.en));
      await settle(tester);

      await _tap(tester, 'Done');
      expect(felt, hasLength(1));
    });

    testWidgets('it is the same when nothing was known', (tester) async {
      final felt = _haptics(tester);
      await _session(tester, words: 1);
      await _tap(tester, 'Reveal');
      felt.clear();
      await _tap(tester, 'Finish');
      expect(felt, ['HapticFeedbackType.lightImpact']);
    });
  });

  group('the way to the statistics', () {
    testWidgets('stands at the end of the title row, on its baseline', (tester) async {
      for (final (width, gutter) in [(390.0, 20.0), (834.0, 48.0), (1440.0, 48.0)]) {
        final env = await ShotEnv.load(tester, empty: true);
        _collect(env, 3);
        await _open(tester, env, Size(width, 844));
        final link = tester.getRect(find.text('Statistics'));
        final title = tester.getRect(find.text('Revise'));
        expect(link.right, width - gutter, reason: '$width');
        expect(title.left, gutter);
        expect(_baseline(tester, 'Statistics'), closeTo(_baseline(tester, 'Revise'), 0.01));
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('is there only once a word is collected, in every state', (tester) async {
      final env = await ShotEnv.load(tester, empty: true);
      await _open(tester, env, const Size(390, 844));
      expect(find.text('Statistics'), findsNothing);

      final words = _collect(env, 2);
      await settle(tester);
      expect(find.text('2 words are ready'), findsOneWidget);
      expect(find.text('Statistics'), findsOneWidget);

      for (final lemma in words) {
        env.store.grade(lemma, root: true, family: true, meaning: true);
      }
      await settle(tester);
      expect(find.text('Practise'), findsOneWidget);
      expect(find.text('Statistics'), findsOneWidget);

      // Only remembered words: nothing to revise, and still something to count.
      for (final lemma in words) {
        env.store.setRemembered(lemma, true);
      }
      await settle(tester);
      expect(find.text('Open the reader'), findsOneWidget);
      expect(find.text('Statistics'), findsOneWidget);

      words.forEach(env.store.remove);
      await settle(tester);
      expect(find.text('Statistics'), findsNothing);
    });

    testWidgets('takes a finger in 44, opens the page, and back returns', (tester) async {
      final handle = tester.ensureSemantics();
      final env = await ShotEnv.load(tester, empty: true);
      _collect(env, 3);
      await _open(tester, env, const Size(390, 844));
      final target = tester.getSemantics(find.bySemanticsLabel('Statistics'));
      expect(target.rect.height, greaterThanOrEqualTo(44));
      expect(target.flagsCollection.isButton, isTrue);

      final centre = tester.getCenter(find.text('Statistics'));
      for (final away in const [Offset.zero, Offset(0, -21), Offset(0, 21)]) {
        await tester.tapAt(centre + away);
        await settle(tester);
        expect(find.byType(StatisticsPage), findsOneWidget, reason: '$away');
        expect(find.text('3 words are ready'), findsNothing);
        await tester.tap(find.byType(BackLink));
        await settle(tester);
        expect(find.byType(StatisticsPage), findsNothing);
        expect(find.text('3 words are ready'), findsOneWidget);
      }
      handle.dispose();
    });

    testWidgets('in the app, back and the Revise tab lead to the start again', (tester) async {
      final env = await ShotEnv.load(tester, empty: true);
      _collect(env, 3);
      await pumpShot(tester, MufradatApp(repo: env.repo, store: env.store), ShotSize.phone);
      await tester.tap(find.text('Revise').last);
      await settle(tester);

      await _tap(tester, 'Statistics');
      expect(find.byType(StatisticsPage), findsOneWidget);
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(find.byType(StatisticsPage), findsNothing);
      expect(find.text('3 words are ready'), findsOneWidget);

      await _tap(tester, 'Statistics');
      await tester.tap(find.text('Revise').last); // the tab in the bar
      await settle(tester);
      expect(find.byType(StatisticsPage), findsNothing);
      expect(find.text('3 words are ready'), findsOneWidget);

      // What changed while the page covered the start is there on return.
      await _tap(tester, 'Statistics');
      env.store.collect(env.repo.lemmas.first);
      await settle(tester);
      await tester.tap(find.byType(BackLink));
      await settle(tester);
      expect(find.text('4 words are ready'), findsOneWidget);
    });

    testWidgets('title and link share one line on the narrowest phone, large text too', (
      tester,
    ) async {
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      for (final scale in [1.0, 1.3]) {
        for (final width in [320.0, 360.0]) {
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          final env = await ShotEnv.load(tester, empty: true);
          _collect(env, 30);
          await _open(tester, env, Size(width, 568));
          final link = tester.getRect(find.text('Statistics'));
          final title = tester.getRect(find.text('Revise'));
          expect(link.left, greaterThanOrEqualTo(title.right + 16), reason: '$width $scale');
          expect(link.right, width - 20);
          expect(link.height, lessThan(21 * scale + 1), reason: 'one line');
          expect(find.text('Start').hitTestable(), findsOneWidget);
          await tester.pumpWidget(const SizedBox());
        }
      }
    });
  });
}

/// Nine words, of which root was known 7 times, family 2 of 6 and meaning
/// none of 4.
ReviseSummary _summary({int movedUp = 0}) => ReviseSummary(
  stats: const SessionStats(
    words: 9,
    rootKnown: 7,
    rootOf: 9,
    familyKnown: 2,
    familyOf: 6,
    meaningKnown: 0,
    meaningOf: 4,
    at: 1,
  ),
  last: null,
  improvedWords: 0,
  gains: const [],
  movedUp: movedUp,
);

Future<void> _showSummary(
  WidgetTester tester,
  ShotEnv env,
  ReviseSummary summary, {
  Wait? next,
  bool another = false,
}) => pumpShot(
  tester,
  AppFrame(
    repo: env.repo,
    store: env.store,
    child: SummaryView(
      summary: summary,
      onAnotherRound: another ? () {} : null,
      onDone: () {},
      next: next,
    ),
  ),
  ShotSize.phone,
);

/// A frame that shows a summary only once told to, so that its first frame can
/// be looked at.
Future<ValueNotifier<bool>> _appearing(WidgetTester tester, ShotEnv env) async {
  final shown = ValueNotifier(false);
  addTearDown(shown.dispose);
  await pumpShot(
    tester,
    AppFrame(
      repo: env.repo,
      store: env.store,
      child: ValueListenableBuilder(
        valueListenable: shown,
        builder: (context, on, _) => on
            ? SummaryView(summary: _summary(), onAnotherRound: null, onDone: () {})
            : const SizedBox(),
      ),
    ),
    ShotSize.phone,
  );
  return shown;
}

/// How much of each line is filled now.
List<double> _filled(WidgetTester tester) => [
  for (final paint in tester.widgetList<CustomPaint>(
    find.descendant(of: find.byType(GrowLine), matching: find.byType(CustomPaint)),
  ))
    (paint.painter! as GrowLinePainter).shown,
];

/// Every touch the phone is asked to give back from now on.
List<String> _haptics(WidgetTester tester) {
  final felt = <String>[];
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'HapticFeedback.vibrate') felt.add('${call.arguments}');
    return null;
  });
  addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
  return felt;
}

/// Collects [count] words of the second surah, all due.
List<Lemma> _collect(ShotEnv env, int count) {
  final lemmas = <Lemma>{
    for (final ayah in env.repo.surahIfLoaded(2)!.ayahs.take(40))
      for (final word in ayah.words) ?env.repo.lemmaOf(word),
  }.where((l) => l.hasRoot).take(count).toList();
  expect(lemmas, hasLength(count));
  lemmas.forEach(env.store.collect);
  return lemmas;
}

Future<void> _open(WidgetTester tester, ShotEnv env, Size size) async {
  await pumpShot(
    tester,
    AppFrame(repo: env.repo, store: env.store, child: const ReviseScreen()),
    ShotSize.phone,
  );
  tester.view.physicalSize = size * tester.view.devicePixelRatio;
  await settle(tester);
}

/// A session of [words] words, just started.
Future<ShotEnv> _session(WidgetTester tester, {required int words}) async {
  final env = await ShotEnv.load(tester, empty: true);
  _collect(env, words);
  await _open(tester, env, const Size(390, 844));
  await _tap(tester, 'Start');
  return env;
}

Future<void> _tap(WidgetTester tester, String text) async {
  await tester.tap(find.text(text));
  await settle(tester);
}

/// Reveals the card on screen, grades it all known or not, and goes on.
Future<void> _answer(WidgetTester tester, {required bool known, bool last = false}) async {
  await _tap(tester, 'Reveal');
  if (known) {
    await _tap(tester, find.text('All three').evaluate().isEmpty ? 'Both' : 'All three');
  }
  await _tap(tester, last ? 'Finish' : 'Next word');
}

/// Where the letters of [text] stand, from the top of the window.
double _baseline(WidgetTester tester, String text) {
  final box = tester.renderObject<RenderParagraph>(find.text(text));
  return box.localToGlobal(Offset.zero).dy +
      box.getDryBaseline(box.constraints, TextBaseline.alphabetic)!;
}
