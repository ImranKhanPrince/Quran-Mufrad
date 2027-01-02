import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/features/revise/revise_screen.dart';
import 'package:mufradat/features/revise/revise_session.dart';
import 'package:mufradat/features/revise/summary_view.dart';
import 'package:mufradat/ui/shell/shell.dart';
import 'package:mufradat/ui/widgets/widgets.dart';

import 'support/bangla.dart';
import 'support/shots.dart';

/// The link to the statistics and what moved at the end of a session, in
/// Bangla, from the narrowest phone to the desktop. Look at the pictures in
/// `test/shots/out`, their names begin with `bn-rev-`.
void main() {
  for (final (name, size, scale) in _sizes) {
    for (final dark in [false, true]) {
      final suffix = '$name${dark ? '-dark' : ''}';

      shotTest('start with the link, $suffix', (tester) async {
        for (final (state, prepare) in _starts) {
          final env = await ShotEnv.load(tester, empty: true, language: AppLanguage.bn);
          prepare(env);
          await _open(tester, env, const ReviseScreen(), size, scale: scale, dark: dark);

          final link = tester.getRect(find.text('পরিসংখ্যান'));
          final title = tester.getRect(find.text('রিভিশন'));
          expect(link.right, size.width - (size.width < 600 ? 20 : 48), reason: state);
          expect(link.left, greaterThanOrEqualTo(title.right + 16), reason: state);
          expect(_baseline(tester, 'পরিসংখ্যান'), closeTo(_baseline(tester, 'রিভিশন'), 0.01));
          _allBangla(tester, find.byType(ReviseScreen));
          await snap(tester, 'bn-rev-start-$state-$suffix');
          await tester.pumpWidget(const SizedBox());
        }
      });

      shotTest('summary that shows what moved, $suffix', (tester) async {
        final env = await ShotEnv.load(tester, empty: true, language: AppLanguage.bn);
        final words = _collect(env, 4);
        await _open(
          tester,
          env,
          SummaryView(
            summary: _summary(words),
            onAnotherRound: null,
            onDone: () {},
            next: (kind: WaitKind.days, count: 3),
          ),
          size,
          scale: scale,
          dark: dark,
        );
        const up = '৩টি শব্দ এক ধাপ এগিয়েছে।';
        const next = 'পরের শব্দ ৩ দিন পরে আসবে।';
        expect(find.text(up), findsOneWidget);
        expect(find.text(next), findsOneWidget);
        _allBangla(tester, find.byType(SummaryView));
        await snap(tester, 'bn-rev-summary-$suffix');

        // On a low window the end of it is scrolled to, clear of "Done".
        await tester.ensureVisible(find.text(next));
        await settle(tester);
        expect(
          tester.getBottomLeft(find.text(next)).dy,
          lessThanOrEqualTo(tester.getTopLeft(find.byType(AppButton)).dy),
        );
        await snap(tester, 'bn-rev-summary-end-$suffix');
      });
    }
  }

  shotTest('every wait the summary can name', (tester) async {
    final env = await ShotEnv.load(tester, empty: true, language: AppLanguage.bn);
    for (final (wait, said) in const <(Wait, String)>[
      ((kind: WaitKind.soon, count: 0), 'পরের শব্দ একটু পরেই আসবে।'),
      ((kind: WaitKind.laterToday, count: 0), 'পরের শব্দ আজই আসবে।'),
      ((kind: WaitKind.days, count: 1), 'পরের শব্দ আগামীকাল আসবে।'),
      ((kind: WaitKind.months, count: 2), 'পরের শব্দ ২ মাস পরে আসবে।'),
    ]) {
      await _open(
        tester,
        env,
        SummaryView(summary: _summary(const []), onAnotherRound: null, onDone: () {}, next: wait),
        const Size(320, 568),
        scale: 1.3,
      );
      expect(find.text(said), findsOneWidget);
      _allBangla(tester, find.byType(SummaryView));
      await tester.pumpWidget(const SizedBox());
    }
  });

  shotTest('the two lines follow the language at once', (tester) async {
    final env = await ShotEnv.load(tester, empty: true, language: AppLanguage.bn);
    await _open(
      tester,
      env,
      SummaryView(
        summary: _summary(const []),
        onAnotherRound: null,
        onDone: () {},
        next: (kind: WaitKind.days, count: 1),
      ),
      const Size(390, 844),
    );
    expect(find.text('৩টি শব্দ এক ধাপ এগিয়েছে।'), findsOneWidget);
    env.store.updateSettings((s) => s.copyWith(language: AppLanguage.en));
    await settle(tester);
    expect(find.text('3 words moved up a step.'), findsOneWidget);
    expect(find.text('The next word comes back in 1 day.'), findsOneWidget);
  });
}

const _sizes = [
  ('320', Size(320, 568), 1.0),
  ('320-large', Size(320, 568), 1.3),
  ('360', Size(360, 800), 1.0),
  ('360-large', Size(360, 800), 1.3),
  ('tablet', Size(834, 1194), 1.0),
  ('desktop', Size(1440, 900), 1.0),
];

/// The states of the start screen that have the link.
final _starts = <(String, void Function(ShotEnv))>[
  ('due', (env) => _collect(env, 9)),
  ('many', (env) => _collect(env, 30)),
  (
    'remembered',
    (env) {
      for (final lemma in _collect(env, 3)) {
        env.store.setRemembered(lemma, true);
      }
    },
  ),
  (
    'practise',
    (env) {
      for (final lemma in _collect(env, 3)) {
        env.store.grade(lemma, root: true, family: true, meaning: true);
      }
    },
  ),
];

/// Nine words, with the most new words a summary lists, and three a step up.
ReviseSummary _summary(List<Lemma> gained) => ReviseSummary(
  stats: const SessionStats(
    words: 9,
    rootKnown: 7,
    rootOf: 9,
    familyKnown: 2,
    familyOf: 6,
    meaningKnown: 5,
    meaningOf: 9,
    at: 1,
  ),
  last: null,
  improvedWords: 0,
  movedUp: 3,
  gains: [
    for (final (i, lemma) in gained.indexed)
      (lemma: lemma, flags: i.isEven ? const [Flag.root, Flag.meaning] : Flag.values),
  ],
);

/// Collects [count] words with a root from the second surah, all due.
List<Lemma> _collect(ShotEnv env, int count) {
  final lemmas = <Lemma>{
    for (final ayah in env.repo.surahIfLoaded(2)!.ayahs.take(40))
      for (final word in ayah.words) ?env.repo.lemmaOf(word),
  }.where((l) => l.hasRoot).take(count).toList();
  expect(lemmas, hasLength(count));
  lemmas.forEach(env.store.collect);
  return lemmas;
}

/// Shows [child] as the app frames it, in a window of [size].
Future<void> _open(
  WidgetTester tester,
  ShotEnv env,
  Widget child,
  Size size, {
  double scale = 1,
  bool dark = false,
}) async {
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await pumpShot(
    tester,
    AppFrame(
      repo: env.repo,
      store: env.store,
      brightness: dark ? Brightness.dark : Brightness.light,
      child: child,
    ),
    size.width < 600
        ? ShotSize.phone
        : size.width < 1200
        ? ShotSize.tablet
        : ShotSize.desktop,
  );
  tester.view.physicalSize = size * tester.view.devicePixelRatio;
  await settle(tester);
}

/// No Latin is left and nothing is cut.
void _allBangla(WidgetTester tester, Finder within) {
  expect(latinTexts(tester, within: within), isEmpty);
  expectNothingCut(tester, within: within);
}

/// Where the letters of [text] stand, from the top of the window.
double _baseline(WidgetTester tester, String text) {
  final box = tester.renderObject<RenderParagraph>(find.text(text));
  return box.localToGlobal(Offset.zero).dy +
      box.getDryBaseline(box.constraints, TextBaseline.alphabetic)!;
}
