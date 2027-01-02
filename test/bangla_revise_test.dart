import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/app.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/features/revise/revise_screen.dart';
import 'package:mufradat/features/revise/revise_session.dart';
import 'package:mufradat/features/revise/summary_view.dart';
import 'package:mufradat/l10n/l10n.dart';
import 'package:mufradat/ui/shell/shell.dart';
import 'package:mufradat/ui/widgets/widgets.dart';

import 'support/bangla.dart';
import 'support/shots.dart';

/// The revise start screen and the summary in Bangla, and every sentence they
/// can say in both languages. Look at the pictures in `test/shots/out`, their
/// names begin with `bn-revise`.
void main() {
  group('how long a word still waits', () {
    final now = DateTime(2026, 3, 1, 9).millisecondsSinceEpoch;
    Wait after(int days, {int hours = 0}) =>
        Sched(due: DateTime(2026, 3, 1 + days, 9 + hours).millisecondsSinceEpoch).waitLabel(now);

    /// The English as it was when `waitLabel` still made the words itself, and
    /// the Bangla of the reviewed table.
    final cases = <(Wait, String, String)>[
      (after(-1), 'soon', 'একটু পরেই'),
      (after(0), 'soon', 'একটু পরেই'),
      (after(0, hours: 1), 'soon', 'একটু পরেই'),
      (after(0, hours: 2), 'later today', 'আজই'),
      (after(1), 'in 1 day', 'আগামীকাল'),
      (after(2), 'in 2 days', '২ দিন পরে'),
      (after(3), 'in 3 days', '৩ দিন পরে'),
      (after(14), 'in 14 days', '১৪ দিন পরে'),
      (after(29), 'in 29 days', '২৯ দিন পরে'),
      (after(30), 'in 1 month', '১ মাস পরে'),
      (after(44), 'in 1 month', '১ মাস পরে'),
      (after(45), 'in 2 months', '২ মাস পরে'),
      (after(74), 'in 2 months', '২ মাস পরে'),
      (after(75), 'in 3 months', '৩ মাস পরে'),
      (after(240), 'in 8 months', '৮ মাস পরে'),
      (after(800), 'in 27 months', '২৭ মাস পরে'),
    ];

    test('is a kind and a number', () {
      expect(after(0), (kind: WaitKind.soon, count: 0));
      expect(after(0, hours: 2), (kind: WaitKind.laterToday, count: 0));
      expect(after(1), (kind: WaitKind.days, count: 1));
      expect(after(29), (kind: WaitKind.days, count: 29));
      expect(after(30), (kind: WaitKind.months, count: 1));
      expect(after(45), (kind: WaitKind.months, count: 2));
    });

    test('is said in both languages', () {
      for (final (wait, en, bn) in cases) {
        expect(L10n.en.revise.waitPhrase(wait), en);
        expect(L10n.en.revise.comesBack(wait), 'Comes back $en');
        expect(
          L10n.en.revise.nextComesBack(wait),
          'The next word comes back $en. You can still practise a few words.',
        );
        expect(L10n.bn.revise.waitPhrase(wait), bn);
        expect(L10n.bn.revise.comesBack(wait), '$bn আবার আসবে');
        expect(
          L10n.bn.revise.nextComesBack(wait),
          'পরের শব্দ $bn আসবে। চাইলে এখনই কয়েকটি অনুশীলন করতে পারেন।',
        );
      }
    });

    test('every number of days up to a month', () {
      for (var days = 2; days < 30; days++) {
        expect(L10n.en.revise.waitPhrase(after(days)), 'in $days days');
        expect(L10n.bn.revise.waitPhrase(after(days)), '${L10n.bn.common.number(days)} দিন পরে');
      }
    });
  });

  group('sentences', () {
    final bn = L10n.bn.revise;
    final en = L10n.en.revise;

    test('of the start screen', () {
      expect(bn.wordsReady(1), '১টি শব্দ তৈরি');
      expect(bn.wordsReady(18), '১৮টি শব্দ তৈরি');
      expect(en.wordsReady(1), '1 word is ready');
      expect(en.wordsReady(18), '18 words are ready');
      expect(bn.allWords(9), 'সব ৯টি');
      expect(en.allWords(9), 'All 9');
      expect(bn.aboutMinutes(1), 'প্রায় ১ মিনিট। যখন ইচ্ছা থামুন, বাকিগুলো অপেক্ষা করবে।');
      expect(en.aboutMinutes(1), 'About 1 minute. Stop whenever you like, the rest will wait.');
      expect(en.aboutMinutes(3), 'About 3 minutes. Stop whenever you like, the rest will wait.');
    });

    test('of the summary', () {
      expect(bn.wordsRevised(1), '১টি শব্দের রিভিশন হলো');
      expect(bn.wordsRevised(9), '৯টি শব্দের রিভিশন হলো');
      expect(bn.knewMoreOn(2), 'গতবারের চেয়ে ২টি শব্দে বেশি পেরেছেন।');
      expect(bn.knewMoreOn(19), 'গতবারের চেয়ে ১৯টি শব্দে বেশি পেরেছেন।');
      expect(en.knewMoreOn(2), 'You knew more than last time on two of them.');
      expect(en.knewMoreOn(19), 'You knew more than last time on nineteen of them.');
      expect(bn.knownOfSpoken(3, 9), '৯টির মধ্যে ৩টি');
      expect(en.knownOfSpoken(3, 9), '3 of 9');
    });

    test('what a word gained, all seven', () {
      const r = Flag.root, f = Flag.family, m = Flag.meaning;
      for (final (flags, english, bangla) in [
        ([r], 'root', 'মূল'),
        ([f], 'family', 'বাব'),
        ([m], 'meaning', 'অর্থ'),
        ([r, f], 'root and family', 'মূল ও বাব'),
        ([r, m], 'root and meaning', 'মূল ও অর্থ'),
        ([f, m], 'family and meaning', 'বাব ও অর্থ'),
        ([r, f, m], 'root, family and meaning', 'মূল, বাব ও অর্থ'),
      ]) {
        expect(en.newToday(flags), '$english, new today');
        expect(bn.newToday(flags), '$bangla, আজ নতুন জানা');
      }
    });

    testWidgets('the link of the grade buttons and the line under them', (tester) async {
      final env = await ShotEnv.load(tester, empty: true, language: AppLanguage.bn);
      setAppLanguage(AppLanguage.bn);
      final session = ReviseSession(env.store, limit: 0);
      addTearDown(session.dispose);
      // A verb has a root and a family; a noun here has no family.
      final labels = <String?>[];
      for (final loc in const [WordLoc(2, 3, 2), WordLoc(2, 2, 2)]) {
        final lemma = env.repo.lemmaOf(
          env.repo.surahIfLoaded(loc.surah)!.ayah(loc.ayah).words[loc.word - 1],
        )!;
        env.store.collect(lemma);
        final card = ReviseCard(env.store, lemma)..reveal();
        labels.add(card.allLabel);
        expect(card.comesBack, 'একটু পরেই আবার আসবে');
        card.toggleAll();
        labels.add(card.allLabel);
        expect(card.comesBack, 'আগামীকাল আবার আসবে');
        card.dispose();
      }
      expect(labels, ['সবগুলো', 'তুলে দিন', 'দুটিই', 'তুলে দিন']);
    });
  });

  for (final (sizeName, size, scale) in _sizes) {
    for (final dark in [false, true]) {
      final suffix = '$sizeName${dark ? '-dark' : ''}';

      shotTest('start screen, $suffix', (tester) async {
        for (final (name, prepare, said) in _starts) {
          final env = await ShotEnv.load(tester, empty: true, language: AppLanguage.bn);
          await prepare(env);
          await _open(tester, env, const ReviseScreen(), size, scale: scale, dark: dark);
          for (final text in said) {
            expect(find.text(text), findsOneWidget, reason: '$name: $text');
          }
          _allBangla(tester, find.byType(ReviseScreen));
          await snap(tester, 'bn-revise-$name-$suffix');
          await tester.pumpWidget(const SizedBox());
        }
      });

      shotTest('summary, $suffix', (tester) async {
        for (final (name, graded, gradeAs, said) in _summaries) {
          final env = await ShotEnv.load(tester, empty: true, language: AppLanguage.bn);
          _collect(env, 9);
          env.store.saveSession(_poorSession);
          final session = ReviseSession(env.store, limit: 20);
          addTearDown(session.dispose);
          for (var i = 0; i < graded; i++) {
            final card = session.card..reveal();
            gradeAs(i, card);
            session.grade();
          }
          session.end();
          await _open(
            tester,
            env,
            SummaryView(summary: session.summary, onAnotherRound: () {}, onDone: () {}),
            size,
            scale: scale,
            dark: dark,
          );
          // Several words can have gained the same, so that line may stand more
          // than once.
          for (final text in said) {
            expect(find.text(text), findsWidgets, reason: '$name: $text');
          }
          _allBangla(tester, find.byType(SummaryView));
          await snap(tester, 'bn-revise-summary-$name-$suffix');
          await tester.pumpWidget(const SizedBox());
        }
      });
    }
  }

  shotTest('the counts of the summary are spoken whole', (tester) async {
    final env = await ShotEnv.load(tester, empty: true, language: AppLanguage.bn);
    _collect(env, 2);
    final session = ReviseSession(env.store, limit: 20);
    addTearDown(session.dispose);
    session.card
      ..reveal()
      ..toggle(Flag.root);
    session.grade();
    session.end();
    await _open(
      tester,
      env,
      SummaryView(summary: session.summary, onAnotherRound: null, onDone: () {}),
      ShotSize.phone,
    );
    expect(find.text('১ / ১'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^মূল\n১টির মধ্যে ১টি\$')), findsOneWidget);
    expect(find.text('আরেকবার'), findsNothing);
    _allBangla(tester, find.byType(SummaryView));
  });

  // The smallest phone a user has, where the start screen has to scroll.
  shotTest('start screen on a low phone', (tester) async {
    for (final (name, prepare, _) in _starts) {
      final env = await ShotEnv.load(tester, empty: true, language: AppLanguage.bn);
      await prepare(env);
      await _open(tester, env, const ReviseScreen(), const Size(360, 640), scale: 1.3);
      _allBangla(tester, find.byType(ReviseScreen));
      await snap(tester, 'bn-revise-low-$name');
      await tester.pumpWidget(const SizedBox());
    }
  });

  shotTest('start screen in the app, and in the other language at once', (tester) async {
    final env = await ShotEnv.load(tester, empty: true, language: AppLanguage.bn);
    _collect(env, 9);
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpShot(tester, MufradatApp(repo: env.repo, store: env.store), ShotSize.phone);
    tester.view.physicalSize = const Size(360, 800) * tester.view.devicePixelRatio;
    await settle(tester);
    await tester.tap(find.text('রিভিশন').last);
    await settle(tester);
    expect(find.text('৯টি শব্দ তৈরি'), findsOneWidget);
    await snap(tester, 'bn-revise-app');

    // No sentence of the screen is kept from before.
    env.store.updateSettings((s) => s.copyWith(language: AppLanguage.en));
    await settle(tester);
    expect(find.text('9 words are ready'), findsOneWidget);
    expect(find.text('5 words'), findsOneWidget);
    expect(find.text('All 9'), findsOneWidget);
    env.store.updateSettings((s) => s.copyWith(language: AppLanguage.bn));
    await settle(tester);
    expect(find.text('৯টি শব্দ তৈরি'), findsOneWidget);
    expect(find.text('সব ৯টি'), findsOneWidget);
  });
}

const _sizes = [
  ('phone', Size(360, 800), 1.3),
  ('tablet', Size(834, 1194), 1.0),
  ('desktop', Size(1440, 900), 1.0),
];

/// The states of the start screen, each with what it has to say.
final _starts = <(String, Future<void> Function(ShotEnv), List<String>)>[
  (
    'first-use',
    (env) async {},
    [
      'রিভিশন',
      'পড়ার সময় কোনো শব্দ সংগ্রহে রাখুন, এখানে তার রিভিশন দিন।',
      'কুরআন খুলুন',
      'সেটিংসে গিয়ে আপনার শব্দগুলো ইমপোর্ট করুন।',
    ],
  ),
  (
    'nothing',
    (env) async {
      for (final lemma in _collect(env, 3)) {
        env.store.setRemembered(lemma, true);
      }
    },
    ['পড়ার সময় কোনো শব্দ সংগ্রহে রাখুন, এখানে তার রিভিশন দিন।', 'কুরআন খুলুন'],
  ),
  (
    'practise',
    (env) async {
      _collect(env, 9);
      for (final entry in env.store.dueNow()) {
        env.store.grade(entry.lemma, root: true, family: true, meaning: true);
      }
    },
    [
      'এখন কোনো শব্দ অপেক্ষায় নেই',
      'পরের শব্দ আগামীকাল আসবে। চাইলে এখনই কয়েকটি অনুশীলন করতে পারেন।',
      'অনুশীলন করুন',
    ],
  ),
  (
    'due',
    (env) async => _collect(env, 9),
    [
      '৯টি শব্দ তৈরি',
      'প্রায় ৩ মিনিট। যখন ইচ্ছা থামুন, বাকিগুলো অপেক্ষা করবে।',
      '৫টি শব্দ',
      'সব ৯টি',
      'শুরু করুন',
    ],
  ),
  (
    'many',
    (env) async => _collect(env, 30),
    ['কিছু শব্দ তৈরি', '৫টি শব্দ', '১০টি শব্দ', '২০টি শব্দ', 'শুরু করুন'],
  ),
];

/// The kinds of summary: how many words are graded, how, and what it says.
final _summaries = <(String, int, void Function(int, ReviseCard), List<String>)>[
  (
    'all-known',
    9,
    (i, card) {
      for (final flag in card.applicable) {
        card.toggle(flag);
      }
    },
    ['৯টি শব্দের রিভিশন হলো', 'গতবারের চেয়ে সবগুলোতে বেশি পেরেছেন।', 'আরেকবার', 'হয়ে গেছে'],
  ),
  (
    'some-not-yet',
    9,
    (i, card) {
      if (i % 3 == 0) return;
      if (i % 3 == 1) return card.toggle(Flag.meaning);
      for (final flag in card.applicable) {
        card.toggle(flag);
      }
    },
    ['৯টি শব্দের রিভিশন হলো', 'গতবারের চেয়ে ৬টি শব্দে বেশি পেরেছেন।', 'অর্থ, আজ নতুন জানা'],
  ),
  (
    'ended-early',
    1,
    (i, card) => card.toggle(Flag.root),
    ['১টি শব্দের রিভিশন হলো', 'গতবারের চেয়ে বেশি পেরেছেন।', 'মূল, আজ নতুন জানা'],
  ),
];

const _poorSession = SessionStats(
  words: 5,
  rootKnown: 1,
  rootOf: 5,
  familyKnown: 1,
  familyOf: 4,
  meaningKnown: 1,
  meaningOf: 5,
  at: 1,
);

/// Collects [count] words with a root from the second surah, all due.
List<Lemma> _collect(ShotEnv env, int count) {
  final words = [for (final ayah in env.repo.surahIfLoaded(2)!.ayahs.take(40)) ...ayah.words];
  final lemmas = <Lemma>{
    for (final word in words) ?env.repo.lemmaOf(word),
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
  Object size, {
  double scale = 1,
  bool dark = false,
}) async {
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final exact = size is Size ? size : (size as ShotSize).size;
  final shot = exact.width < 600
      ? ShotSize.phone
      : exact.width < 1200
      ? ShotSize.tablet
      : ShotSize.desktop;
  await pumpShot(
    tester,
    AppFrame(
      repo: env.repo,
      store: env.store,
      brightness: dark ? Brightness.dark : Brightness.light,
      child: child,
    ),
    shot,
  );
  tester.view.physicalSize = exact * tester.view.devicePixelRatio;
  await settle(tester);
}

/// No Latin is left, nothing is cut, and no button had to shrink its label.
void _allBangla(WidgetTester tester, Finder within) {
  expect(latinTexts(tester, within: within), isEmpty);
  expectNothingCut(tester, within: within);
  for (final element in find.descendant(of: within, matching: find.byType(AppButton)).evaluate()) {
    final button = find.byWidget(element.widget);
    final label = tester.getSize(find.descendant(of: button, matching: find.byType(Row)));
    final room = tester.getSize(find.descendant(of: button, matching: find.byType(FittedBox)));
    expect(label.width, lessThanOrEqualTo(room.width), reason: 'a button label is shrunk');
  }
}
