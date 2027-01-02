import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/features/library/library_screen.dart';
import 'package:mufradat/features/word/know_rows.dart';
import 'package:mufradat/features/word/word_controller.dart';
import 'package:mufradat/features/word/word_panel.dart';
import 'package:mufradat/features/word/word_revision.dart';
import 'package:mufradat/ui/shell/shell.dart';
import 'package:mufradat/ui/widgets/widgets.dart';

import 'support/shots.dart';

const _amana = WordLoc(2, 3, 2); // يُؤْمِنُونَ: root and family
const _yuqin = WordLoc(2, 4, 12); // يُوقِنُونَ, not collected

typedef _Panel = ({UserStore store, WordController words, RecordingAppNav nav, QuranRepo repo});

/// "Your revision" in the word panel, and the line at its top (revise spec 2.6,
/// 2.7 and the origin Statistics of 4.2).
void main() {
  /// The time of the store, moved by the tests.
  late DateTime now;

  /// The panel in a pane of [width], with a store of its own whose clock is
  /// [now]; [prepare] fills it before the word is opened.
  Future<_Panel> pump(
    WidgetTester tester, {
    WordLoc loc = _amana,
    WordOrigin origin = WordOrigin.reader,
    double width = 344,
    double textScale = 1,
    void Function(UserStore store, Lemma lemma)? prepare,
  }) async {
    final env = await ShotEnv.load(tester, empty: true);
    final repo = env.repo;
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
    prepare?.call(store, repo.lemmaOf(word)!);
    final words = WordController(repo: repo, store: store);
    addTearDown(words.dispose);
    final nav = RecordingAppNav();
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpShot(
      tester,
      AppFrame(
        repo: repo,
        store: store,
        nav: nav,
        child: Align(
          alignment: Alignment.centerRight,
          child: SizedBox(
            width: width,
            child: WordPanel(controller: words),
          ),
        ),
      ),
      ShotSize.tablet,
    );
    words.open(word, origin: origin);
    await settle(tester);
    return (store: store, words: words, nav: nav, repo: repo);
  }

  /// Grades [lemma] once for each answer of [answers] (root, family, meaning),
  /// each time when it is due again, or at least a minute later.
  void history(UserStore store, Lemma lemma, List<(bool, bool, bool)> answers) {
    for (final (root, family, meaning) in answers) {
      store.grade(lemma, root: root, family: family, meaning: meaning);
      final due = DateTime.fromMillisecondsSinceEpoch(store.entryOf(lemma)!.sched.due);
      now = (due.isAfter(now) ? due : now).add(const Duration(hours: 8));
    }
  }

  /// The texts of "Your revision".
  List<String> section(WidgetTester tester) => [
    for (final text in tester.widgetList<Text>(
      find.descendant(of: find.byType(WordRevision), matching: find.byType(Text)),
    ))
      text.data!,
  ];

  /// The texts in the head of "What you know".
  Finder inHeader(String text) =>
      find.descendant(of: find.byType(KnowRows), matching: find.text(text));

  const all = (true, true, true);
  const noMeaning = (true, true, false);

  setUp(() => now = DateTime(2026, 12, 20, 12));

  testWidgets('absent for a word that is not collected', (tester) async {
    await pump(tester, loc: _yuqin);
    expect(find.text('Your revision'), findsNothing);
    expect(find.byType(StepLine), findsNothing);
  });

  testWidgets('a new word: starting, ready, "1 day"; while guessing nothing is given away', (
    tester,
  ) async {
    final (:words, store: _, nav: _, repo: _) = await pump(
      tester,
      prepare: (store, lemma) => store.collect(lemma),
    );
    expect(words.isGuessing, isTrue);
    expect(find.byType(Veil), findsNWidgets(3));
    expect(section(tester), [
      'Your revision',
      'Starting',
      'Ready to revise. Know all of it, and it waits 1 day.',
    ]);
    expect(find.byType(StepLine), findsOneWidget);
    expect(tester.widget<StepLine>(find.byType(StepLine)).step, 0);
    // "Reveal all" has the place of the return line.
    expect(inHeader('Reveal all'), findsOneWidget);
    expect(inHeader('Ready to revise'), findsNothing);

    words.revealAll();
    await settle(tester);
    expect(inHeader('Ready to revise'), findsOneWidget);
    expect(find.text('Your revision'), findsOneWidget);
  });

  testWidgets('after reviews: stage, step, the gap, the tally and the five last answers', (
    tester,
  ) async {
    late Lemma lemma;
    final (:words, :store, nav: _, repo: _) = await pump(
      tester,
      prepare: (store, l) {
        lemma = l;
        store.collect(l);
        history(store, l, [all, all, noMeaning, all, all, all]);
        now = DateTime(2026, 12, 30, 9);
      },
    );
    final sched = store.entryOf(lemma)!.sched;
    expect((sched.box, sched.reviews, sched.lapses), (3, 6, 1));
    expect(section(tester), [
      'Your revision',
      'Settling',
      'Comes back in 5 days. Know all of it then, and it waits 14 days.',
      'All known 5 of 6 times.',
      'Last answers',
    ]);
    expect(tester.widget<StepLine>(find.byType(StepLine)).step, 3);
    expect(tester.widget<StepLine>(find.byType(StepLine)).fills, isFalse);
    final marks = [
      for (final mark in tester.widgetList<FlagMark>(
        find.descendant(of: find.byType(WordRevision), matching: find.byType(FlagMark)),
      ))
        (mark.mark.root, mark.mark.family, mark.mark.meaning),
    ];
    // Oldest left: the second answer to the sixth.
    expect(marks, [all, noMeaning, all, all, all]);
    // While guessing it is there, and the header leaves its place to "Reveal all".
    expect(words.isGuessing, isTrue);
    expect(inHeader('Comes back in 5 days'), findsNothing);
    words.revealAll();
    await settle(tester);
    expect(inHeader('Comes back in 5 days'), findsOneWidget);
  });

  testWidgets('one day is "1 day", and the panel follows a review', (tester) async {
    late Lemma lemma;
    final (:store, words: _, nav: _, repo: _) = await pump(
      tester,
      origin: WordOrigin.library,
      prepare: (store, l) {
        lemma = l;
        store.collect(l);
      },
    );
    expect(find.textContaining('All known'), findsNothing);
    store.grade(lemma, root: true, family: true, meaning: true);
    now = now.add(const Duration(hours: 1));
    await settle(tester);
    expect(section(tester), [
      'Your revision',
      'Fresh',
      'Comes back in 1 day. Know all of it then, and it waits 3 days.',
      'All known 1 of 1 time.',
      'Last answers',
    ]);
    expect(inHeader('Comes back in 1 day'), findsOneWidget);
    expect(find.textContaining('1 days'), findsNothing);
  });

  testWidgets('on the top step there is no gap after the next review', (tester) async {
    late Lemma lemma;
    final (:store, words: _, nav: _, repo: _) = await pump(
      tester,
      origin: WordOrigin.library,
      prepare: (store, l) {
        lemma = l;
        store.collect(l);
        history(store, l, List.filled(8, all));
      },
    );
    expect(store.entryOf(lemma)!.sched.box, 8);
    expect(section(tester), [
      'Your revision',
      'Firm',
      'Ready to revise.',
      'All known 8 of 8 times.',
      'Last answers',
    ]);
    store.grade(lemma, root: true, family: true, meaning: true);
    now = now.add(const Duration(hours: 1));
    await settle(tester);
    expect(section(tester)[2], 'Comes back in 8 months.');
    expect(find.textContaining('it waits'), findsNothing);
  });

  testWidgets('a remembered word: no stage, not asked, one "Remembered" in the panel', (
    tester,
  ) async {
    final (:words, store: _, nav: _, repo: _) = await pump(
      tester,
      prepare: (store, lemma) {
        store.collect(lemma);
        history(store, lemma, [all, noMeaning]);
        store.setRemembered(lemma, true);
      },
    );
    expect(words.isGuessing, isFalse);
    expect(section(tester), [
      'Your revision',
      'You marked it remembered, so it is not asked.',
      'All known 1 of 2 times.',
      'Last answers',
    ]);
    for (final stage in ['Starting', 'Fresh', 'Settling', 'Firm']) {
      expect(find.text(stage), findsNothing);
    }
    // Once in the action bar; the key to the marks has its own, until five words are collected.
    final inKey = find.descendant(of: find.byType(MarksKey), matching: find.text('Remembered'));
    expect(find.text('Remembered').evaluate().length - inKey.evaluate().length, 1);
    expect(find.byType(StepLine), findsNothing);
    expect(inHeader('What you know'), findsOneWidget);
    expect(find.textContaining('Comes back'), findsNothing);
    expect(find.textContaining('Ready to revise'), findsNothing);
  });

  testWidgets('the header leaves the return line out where it does not fit', (tester) async {
    await pump(
      tester,
      origin: WordOrigin.library,
      width: 300,
      textScale: 1.3,
      prepare: (store, lemma) {
        store.collect(lemma);
        store.grade(lemma, root: true, family: true, meaning: true);
      },
    );
    expect(tester.takeException(), isNull);
    expect(inHeader('What you know'), findsOneWidget);
    expect(inHeader('Comes back in 1 day'), findsNothing);
    expect(
      find.text('Comes back in 1 day. Know all of it then, and it waits 3 days.'),
      findsOneWidget,
    );
  });

  testWidgets('screen readers hear a header, the stage with its step, and each answer', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pump(
      tester,
      origin: WordOrigin.library,
      prepare: (store, lemma) {
        store.collect(lemma);
        history(store, lemma, [all, all, noMeaning, all, all, all]);
        now = DateTime(2026, 12, 30, 9);
      },
    );
    expect(
      tester.getSemantics(find.text('Your revision')),
      isSemantics(isHeader: true, label: 'Your revision'),
    );
    expect(find.bySemanticsLabel('Settling, step 3 of 8'), findsOneWidget);
    expect(
      find.bySemanticsLabel('24 December: Learning. Root known, family known, meaning not yet.'),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel(RegExp(r'^\d+ December: Learning\.')), findsNWidgets(5));
    semantics.dispose();
  });

  testWidgets('from the Library the panel opens revealed, with "Your revision"', (tester) async {
    final env = await ShotEnv.load(tester);
    await pumpShot(
      tester,
      AppFrame(
        repo: env.repo,
        store: env.store,
        nav: RecordingAppNav(tab: AppTab.library),
        child: const LibraryScreen(),
      ),
      ShotSize.tablet,
    );
    await tester.tap(find.text('he spent'));
    await settle(tester);
    final words = tester.widget<WordPanel>(find.byType(WordPanel)).controller;
    expect(words.origin, WordOrigin.library);
    expect(words.isGuessing, isFalse);
    expect(section(tester), [
      'Your revision',
      'Starting',
      'Ready to revise. Know all of it, and it waits 1 day.',
    ]);
    expect(inHeader('Ready to revise'), findsOneWidget);
  });

  testWidgets('from Statistics the word opens hidden, and its heading leads to the ayah', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final (:words, :nav, store: _, repo: _) = await pump(
      tester,
      origin: WordOrigin.statistics,
      prepare: (store, lemma) {
        store.collect(lemma);
        history(store, lemma, [all, noMeaning]);
      },
    );
    expect(words.isGuessing, isTrue);
    expect(
      {for (final f in Flag.values) f: words.isHidden(f)},
      {Flag.root: true, Flag.family: true, Flag.meaning: true},
    );
    expect(find.text('Your revision'), findsOneWidget);
    expect(find.text('Last answers'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel(RegExp(r'Open 2:3, word 2 in the reader$')));
    await settle(tester);
    expect(nav.calls, ['openInReader 2:3:2']);
    semantics.dispose();
  });
}
