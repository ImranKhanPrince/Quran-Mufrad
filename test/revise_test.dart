import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/features/revise/revise_screen.dart';
import 'package:mufradat/features/revise/revise_session.dart';
import 'package:mufradat/features/revise/session_plan.dart';
import 'package:mufradat/features/revise/summary_view.dart';
import 'package:mufradat/l10n/l10n.dart';
import 'package:mufradat/ui/shell/shell.dart';
import 'package:mufradat/ui/widgets/widgets.dart';

import 'support/shots.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late QuranRepo repo;
  late UserStore store;
  final now = DateTime(2026, 12, 26, 21, 30);

  late Lemma verb; // آمَنَ: root and family
  late Lemma book; // كِتاب: no family
  late Lemma min; // مِن: only a meaning

  setUpAll(() async => repo = await QuranRepo.load());

  setUp(() async {
    store = await UserStore.open(
      repo: repo,
      storage: MemoryStorage(),
      clock: () => now,
      autosave: false,
    );
    Lemma at(int a, int w) => repo.lemmaOf(repo.surahIfLoaded(2)!.ayah(a).words[w - 1])!;
    await repo.surah(2);
    verb = at(3, 2);
    book = at(2, 2);
    min = at(4, 8);
  });

  ReviseSession begin(List<Lemma> lemmas, {int limit = 20}) {
    lemmas.forEach(store.collect);
    final session = ReviseSession(store, limit: limit);
    addTearDown(session.dispose);
    return session;
  }

  void gradeWith(ReviseSession session, Set<Flag> flags) {
    session.card.reveal();
    flags.forEach(session.card.toggle);
    session.grade();
  }

  group('length control', () {
    test('offers what is below the total, and all of it', () {
      expect(SessionPlan.lengthsFor(3), isEmpty);
      expect(SessionPlan.lengthsFor(5), isEmpty);
      expect(SessionPlan.lengthsFor(9), {5: '5 words', 9: 'All 9'});
      expect(SessionPlan.lengthsFor(10), {5: '5 words', 10: 'All 10'});
      expect(SessionPlan.lengthsFor(14), {5: '5 words', 10: '10 words', 14: 'All 14'});
      expect(SessionPlan.lengthsFor(20), {5: '5 words', 10: '10 words', 20: 'All 20'});
      expect(SessionPlan.lengthsFor(30), {5: '5 words', 10: '10 words', 20: '20 words'});
    });

    SessionPlan planFor(int words) {
      repo.lemmas.take(words).forEach(store.collect);
      return SessionPlan.of(store);
    }

    test('starts at the last choice or the nearest shorter one', () {
      final plan = planFor(9);
      expect(plan.lengthFrom(5), 5);
      expect(plan.lengthFrom(10), 9);
      expect(plan.lengthFrom(3), 5);
      expect(plan.remembered(5), 5);
      expect(plan.remembered(9), 20);
      expect(plan.preview, hasLength(9));
    });

    test('words the start screen', () {
      expect(planFor(0).headline, 'Nothing is waiting');
      expect(planFor(1).headline, '1 word is ready');
      expect(planFor(1).explanationFor(1), startsWith('About 1 minute. '));
      final nine = planFor(9);
      expect(nine.headline, '9 words are ready');
      expect(
        nine.explanationFor(5),
        'About 3 minutes. Stop whenever you like, the rest will wait.',
      );
      expect(planFor(20).headline, '20 words are ready');
      final many = planFor(30);
      expect(many.headline, 'Some words are ready');
      expect(many.preview, hasLength(9));
      expect(many.lengthFrom(20), 20);
    });

    test('three words need no choice', () => expect(planFor(3).lengthFrom(5), 3));
  });

  group('session', () {
    test('takes the queue once and never more than twenty', () {
      final session = begin([verb, book]);
      store.collect(min);
      expect(session.total, 2);
      expect(begin(repo.lemmas.take(30).toList(), limit: 50).total, 20);
      expect(begin([], limit: 5).total, 5);
    });

    test('grades what is switched on, from a neutral start', () {
      store
        ..collect(verb)
        ..setFlag(verb, Flag.root, true);
      final session = begin([book]);
      final card = session.card;
      expect(card.lemma, verb);
      expect(card.before.root, isTrue);
      expect(card.now.root, isFalse);
      card.toggle(Flag.root);
      expect(card.got(Flag.root), isFalse, reason: 'the answer is still hidden');
      gradeWith(session, {Flag.root, Flag.family});
      final mark = store.markOf(verb);
      expect((mark.root, mark.family, mark.meaning), (true, true, false));
      expect(store.entryOf(verb)!.sched.lapses, 1);
      expect(session.position, 2);
      expect(session.progress, 0.5);
      expect(session.isLast, isTrue);
    });

    test('a flag that does not apply cannot be tapped and does not count', () {
      final session = begin([book, min]);
      final card = session.card..reveal();
      card.toggle(Flag.family);
      expect(card.got(Flag.family), isFalse);
      expect(card.allLabel, 'Both');
      expect(card.comesBack, 'Comes back soon');
      card.toggleAll();
      expect(card.allLabel, 'Clear');
      expect(card.comesBack, 'Comes back in 1 day');
      session.grade();
      expect(store.entryOf(book)!.sched.box, 1);
      expect(session.card.allLabel, isNull);
    });

    test('the link switches everything on and off', () {
      final card = begin([verb]).card..reveal();
      expect(card.allLabel, 'All three');
      card.toggleAll();
      expect(card.gotAll, isTrue);
      card.toggleAll();
      expect(Flag.values.any(card.got), isFalse);
    });

    test('skip touches nothing and leaves the word waiting', () {
      final session = begin([verb, book]);
      final before = store.entryOf(verb);
      session.skip();
      expect(identical(store.entryOf(verb), before), isTrue);
      expect(session.card.lemma, book);
      gradeWith(session, {});
      expect(session.isFinished, isTrue);
      expect(session.summary.stats.words, 1);
      expect(store.dueNow().map((e) => e.lemma), [verb]);
    });

    test('mark remembered goes on, and undo returns to the word', () {
      store
        ..collect(verb)
        ..setFlag(verb, Flag.root, true)
        ..setNote(verb, 'a note');
      final session = begin([book]);
      final before = store.entryOf(verb);
      session.card
        ..reveal()
        ..toggle(Flag.meaning);
      final undo = session.markRemembered();
      expect(store.markOf(verb).remembered, isTrue);
      expect(session.card.lemma, book);
      undo();
      expect(identical(store.entryOf(verb), before), isTrue);
      expect(session.position, 1);
      expect(session.card.lemma, verb);
      expect(session.card.got(Flag.meaning), isTrue);
      expect(session.hasSummary, isFalse);
      undo();
      expect(session.position, 1, reason: 'a second undo does nothing');
    });

    test('undo after another word was graded keeps that grade', () {
      final session = begin([verb, book, min]);
      session.card.reveal();
      final undo = session.markRemembered();
      gradeWith(session, {Flag.root});
      expect(session.card.lemma, min);
      undo();
      expect(session.card.lemma, verb);
      expect(session.nextCard!.lemma, min);
      expect(session.position, 2);
      gradeWith(session, {});
      gradeWith(session, {});
      expect(session.summary.stats.words, 3);
    });

    test('undo from the summary reopens the session', () {
      final session = begin([verb]);
      session.card.reveal();
      final undo = session.markRemembered();
      expect(session.isFinished, isTrue);
      expect(store.lastSession!.words, 1);
      undo();
      expect(session.isFinished, isFalse);
      expect(session.card.lemma, verb);
      expect(store.lastSession!.words, 0);
      session.end();
      expect(session.hasSummary, isFalse);
    });

    test('ending counts only graded words, or nothing at all', () {
      final session = begin([verb, book]);
      gradeWith(session, {Flag.root});
      session.card
        ..reveal()
        ..toggleAll();
      session.end();
      expect(session.isFinished, isTrue);
      expect(session.summary.stats.words, 1);
      expect(store.lastSession!.words, 1);
      expect(store.entryOf(book)!.sched.reviews, 0);

      final next = begin([]);
      next.end();
      expect(next.hasSummary, isFalse);
      expect(store.lastSession!.words, 1);
    });

    test('a word removed elsewhere leaves the session', () {
      final session = begin([verb, book, min]);
      store.remove(book);
      expect(session.total, 2);
      expect(session.card.lemma, verb);
      store.setRemembered(verb, true);
      expect(session.card.lemma, min);
      store.remove(min);
      expect(session.isFinished, isTrue);
      expect(store.entryOf(verb)!.status, WordStatus.remembered);
    });
  });

  group('practice, when nothing is due', () {
    final words = <Lemma>[];
    late DateTime time;

    setUp(() async {
      time = now;
      store = await UserStore.open(
        repo: repo,
        storage: MemoryStorage(),
        clock: () => time,
        autosave: false,
      );
      words
        ..clear()
        ..addAll(repo.lemmas.take(8));
      for (final word in words) {
        store.collect(word);
        store.grade(word, root: true, family: true, meaning: true);
        time = time.add(const Duration(minutes: 1));
      }
    });

    test('the start screen says when the next word comes back', () {
      final plan = SessionPlan.of(store);
      expect(plan.headline, 'Nothing is waiting');
      expect(
        plan.explanationFor(0),
        'The next word comes back in 1 day. You can still practise a few words.',
      );
      time = DateTime(2026, 12, 27, 1);
      expect(l10n.revise.waitPhrase(SessionPlan.of(store).next!), 'later today');
      time = DateTime(2026, 12, 27, 4);
      expect(SessionPlan.of(store).headline, '8 words are ready');
      expect(SessionPlan.of(store).next, isNull);
    });

    test('a known word stays where it is, and the card says so', () {
      final session = begin([], limit: 5);
      final due = store.entryOf(session.card.lemma)!.sched.due;
      session.card
        ..reveal()
        ..toggleAll();
      expect(session.card.comesBack, 'Comes back in 1 day');
      final lemma = session.card.lemma;
      session.grade();
      expect(store.entryOf(lemma)!.sched.due, due);
    });

    test('another round brings the other words first', () {
      Iterable<Lemma> round() sync* {
        final session = begin([], limit: 5);
        while (!session.isFinished) {
          yield session.card.lemma;
          session.card
            ..reveal()
            ..toggleAll();
          session.grade();
          time = time.add(const Duration(seconds: 25));
        }
      }

      expect(round().toList(), words.take(5));
      expect(round().toList(), [...words.skip(5), ...words.take(2)]);
    });

    test('words not seen today come before those that were', () {
      time = DateTime(2026, 12, 27, 5);
      for (final word in words.take(4)) {
        store.grade(word, root: true, family: true, meaning: true);
      }
      time = DateTime(2026, 12, 28, 3);
      for (final word in words.skip(4)) {
        store.grade(word, root: true, family: true, meaning: true);
      }
      expect(store.dueCount, 0);
      expect(SessionPlan.queue(store, limit: 5), [...words.take(4), words[4]]);
    });
  });

  group('summary', () {
    const last = SessionStats(
      words: 4,
      rootKnown: 2,
      rootOf: 4,
      familyKnown: 1,
      familyOf: 2,
      meaningKnown: 2,
      meaningOf: 4,
      at: 1,
    );

    test('counts each flag out of the words it applies to', () {
      store
        ..collect(verb)
        ..setFlag(verb, Flag.root, true)
        ..saveSession(last);
      final session = begin([book, min]);
      gradeWith(session, {Flag.root, Flag.family});
      session.card.reveal();
      session.markRemembered();
      gradeWith(session, {});
      final summary = session.summary;
      expect(summary.headline, '3 words revised');
      expect((summary.knownOf(Flag.root), summary.outOf(Flag.root)), (2, 2));
      expect((summary.knownOf(Flag.family), summary.outOf(Flag.family)), (1, 1));
      expect((summary.knownOf(Flag.meaning), summary.outOf(Flag.meaning)), (1, 3));
      expect(summary.comparison, 'You knew more than last time on two of them.');
      expect([for (final g in summary.gains) g.lemma], [verb, book]);
      expect(ReviseSummary.describeGain(summary.gains.first.flags), 'family, new today');
      expect(ReviseSummary.describeGain(summary.gains.last.flags), 'root and meaning, new today');
      expect(store.lastSession!.words, 3);
    });

    test('compares only when something improved and there was a last time', () {
      final first = begin([verb]);
      gradeWith(first, {Flag.root});
      expect(first.summary.comparison, isNull, reason: 'the first session');

      store.saveSession(last);
      store.restore(verb, null);
      final worse = begin([verb]);
      gradeWith(worse, {});
      expect(worse.summary.comparison, isNull);
    });
  });

  /// Opens the card of [loc] with its answer showing.
  Future<ShotEnv> reveal(
    WidgetTester tester,
    WordLoc loc,
    Size size, {
    Widget? screen,
    ArabicFont font = ArabicFont.amiri,
    VoidCallback? atStart,
  }) async {
    final env = await ShotEnv.load(tester, empty: true, font: font);
    await tester.runAsync(() => env.repo.surah(loc.surah));
    final word = env.repo.surahIfLoaded(loc.surah)!.ayah(loc.ayah).words[loc.word - 1];
    env.store.collect(env.repo.lemmaOf(word)!, at: loc);
    await pumpShot(
      tester,
      AppFrame(repo: env.repo, store: env.store, child: screen ?? const ReviseScreen()),
      ShotSize.phone,
    );
    tester.view.physicalSize = size * tester.view.devicePixelRatio;
    await settle(tester);
    atStart?.call();
    await tester.tap(find.text('Start'));
    await settle(tester);
    await tester.tap(find.text('Reveal'));
    await settle(tester);
    return env;
  }

  testWidgets('with no words, a line leads to Import in Settings', (tester) async {
    final line = find.bySemanticsLabel('Used Iqra before? Import your words in Settings.');
    final env = await ShotEnv.load(tester, empty: true);
    final nav = RecordingAppNav(tab: AppTab.revise);
    await pumpShot(
      tester,
      AppFrame(repo: env.repo, store: env.store, nav: nav, child: const ReviseScreen()),
      ShotSize.phone,
    );
    for (final width in [320.0, 360.0, 448.0, 834.0, 1440.0]) {
      tester.view.physicalSize = Size(width, 700) * tester.view.devicePixelRatio;
      await settle(tester);
      expect(tester.takeException(), isNull, reason: '$width');
      final link = tester.getRect(line);
      expect(link.top, greaterThan(tester.getRect(find.text('Open the reader')).bottom));
      expect(tester.getSemantics(line).rect.height, greaterThanOrEqualTo(44));
    }
    await tester.tap(find.text('Used Iqra before? ')); // the whole line is the link
    expect(nav.calls, ['go settings']);

    final lemma = env.repo.lemmas.first;
    env.store.collect(lemma);
    await settle(tester);
    expect(line, findsNothing);
    env.store.setRemembered(lemma, true); // nothing to revise, but there are words
    await settle(tester);
    expect(find.text('Open the reader'), findsOneWidget);
    expect(line, findsNothing);
  });

  testWidgets('the family is that of the word on the card', (tester) async {
    const size = Size(390, 844);
    await reveal(tester, const WordLoc(7, 48, 9), size); // أَغْنَىٰ
    expect(find.textContaining('Family IV'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await reveal(tester, const WordLoc(7, 92, 6), size); // يَغْنَوْا۟, in the same entry
    expect(find.text('Family I'), findsOneWidget);
    expect(find.textContaining('Family IV'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await reveal(tester, const WordLoc(9, 111, 25), size); // أَوْفَىٰ, a noun
    expect(find.text('No verb family'), findsOneWidget);
    expect(find.textContaining('Family IV'), findsNothing);
  });

  testWidgets('the word and all made from it follow the font, the root does not', (tester) async {
    Set<(String, String?)> arabic() => {
      for (final text in tester.widgetList<Text>(
        find.descendant(of: find.byType(ArabicText), matching: find.byType(Text)),
      ))
        (text.data!, text.style!.fontFamily),
    };
    const loc = WordLoc(2, 257, 5); // يُخْرِجُهُم
    for (final font in ArabicFont.values) {
      for (final size in const [Size(390, 844), Size(834, 1194)]) {
        late Set<(String, String?)> waiting;
        final env = await reveal(tester, loc, size, font: font, atStart: () => waiting = arabic());
        final script = env.repo.scriptIfLoaded(font)!;
        final word = env.repo.surahIfLoaded(2)!.ayah(257).words[4];
        final lemma = env.repo.lemmaOf(word)!;
        final dictionaryWord = (script.spell(lemma.text).text, font.family);
        expect(waiting, {dictionaryWord});
        expect(arabic(), {
          (env.repo.rootOf(lemma)!.spaced, ArabicFont.amiri.family),
          for (final text in [
            script.plainTextOf(word),
            for (final piece in word.segments) script.spell(piece.form),
            script.spell(familyInfo(4)!.perfect),
          ])
            (text.text, font.family),
        });
        await tester.tap(find.text('All three'));
        await settle(tester);
        await tester.tap(find.text('Finish'));
        await settle(tester);
        expect(find.text('1 word revised'), findsOneWidget);
        expect(arabic(), {dictionaryWord});
        await tester.pumpWidget(const SizedBox());
      }
    }
  });

  testWidgets('a long word on the card makes room for its transliteration', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    const loc = WordLoc(2, 137, 15); // فَسَيَكْفِيكَهُمُ
    await reveal(tester, loc, const Size(340, 800), font: ArabicFont.madinah);
    final translit = find.text('fasayakfīkahumu', skipOffstage: false);
    expect(tester.getSize(translit).height, lessThan(2 * 24 * 1.3), reason: 'one line');
  });

  testWidgets('in large text the new words of the summary keep clear of each other', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final env = await ShotEnv.load(tester);
    const flags = [Flag.root, Flag.family, Flag.meaning];
    await pumpShot(
      tester,
      AppFrame(
        repo: env.repo,
        store: env.store,
        child: Center(
          child: SizedBox(
            width: 320,
            child: SummaryView(
              summary: ReviseSummary(
                stats: const SessionStats(
                  words: 2,
                  rootKnown: 2,
                  rootOf: 2,
                  familyKnown: 2,
                  familyOf: 2,
                  meaningKnown: 2,
                  meaningOf: 2,
                  at: 1,
                ),
                last: null,
                improvedWords: 0,
                gains: [(lemma: verb, flags: flags), (lemma: verb, flags: flags)],
              ),
              onAnotherRound: null,
              onDone: () {},
            ),
          ),
        ),
      ),
      ShotSize.phone,
    );
    final lines = find.text(ReviseSummary.describeGain(flags));
    final (first, second) = (tester.getRect(lines.first), tester.getRect(lines.last));
    expect(first.height, greaterThan(40), reason: 'two lines');
    expect(second.top - first.bottom, greaterThanOrEqualTo(8));
  });

  testWidgets('pieces have plus signs on one line only', (tester) async {
    for (final (loc, width, pluses) in const [
      (WordLoc(2, 3, 2), 390.0, 1),
      (WordLoc(2, 3, 7), 390.0, 0),
      (WordLoc(2, 3, 7), 620.0, 2),
      (WordLoc(2, 282, 10), 320.0, 0),
      (WordLoc(2, 282, 10), 390.0, 0),
      (WordLoc(2, 282, 10), 610.0, 3),
      (WordLoc(2, 282, 10), 1440.0, 3),
    ]) {
      await reveal(tester, loc, Size(width, 900));
      final found = find.text('+');
      expect(found, findsNWidgets(pluses), reason: '$loc at $width');
      final lines = {
        for (final e in found.evaluate()) tester.getTopLeft(find.byWidget(e.widget)).dy,
      };
      expect(lines.length, lessThanOrEqualTo(1), reason: '$loc at $width');
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('the invitation to a root note stands beside the letters', (tester) async {
    final env = await reveal(tester, const WordLoc(2, 3, 7), const Size(390, 844));
    final invitation = find.bySemanticsLabel('Add what this root means');
    expect(tester.getSize(invitation).height, greaterThanOrEqualTo(44));
    final uses = tester.getRect(find.text('123×'));
    expect(tester.getRect(invitation).right, lessThan(uses.left));
    expect(tester.getCenter(invitation).dy, closeTo(uses.center.dy, 12));

    await tester.tap(invitation);
    await settle(tester);
    // The field has the whole column, under the letters.
    expect(tester.getTopLeft(find.byType(EditableText)).dy, greaterThan(uses.bottom));
    expect(tester.getSize(find.byType(EditableText)).width, greaterThan(200));
    await tester.enterText(find.byType(EditableText), 'to provide');
    await tester.tap(
      find.text('Next word').evaluate().isEmpty ? find.text('Finish') : find.text('Next word'),
    );
    await settle(tester);
    expect(env.store.rootNote(env.repo.rootByLetters('رزق')!), 'to provide');
  });

  testWidgets('a bar from another page does not stay on the answers', (tester) async {
    final onScreen = ValueNotifier(true);
    addTearDown(onScreen.dispose);
    await reveal(
      tester,
      const WordLoc(2, 3, 2),
      const Size(390, 844),
      screen: ValueListenableBuilder(
        valueListenable: onScreen,
        builder: (context, on, child) => TickerMode(enabled: on, child: child!),
        child: const ReviseScreen(),
      ),
    );
    onScreen.value = false;
    await settle(tester);
    UndoBar.show(
      tester.element(find.byType(ReviseScreen)),
      'Removed from your words',
      onUndo: () {},
    );
    await settle(tester);
    expect(find.text('Undo'), findsOneWidget);
    onScreen.value = true;
    await settle(tester);
    expect(find.text('Undo'), findsNothing);
  });

  testWidgets('the hidden start screen does no work until it shows', (tester) async {
    final env = await ShotEnv.load(tester, empty: true);
    env.store.collect(env.repo.lemmas.first);
    final onScreen = ValueNotifier(true);
    addTearDown(onScreen.dispose);
    await pumpShot(
      tester,
      AppFrame(
        repo: env.repo,
        store: env.store,
        child: ValueListenableBuilder(
          valueListenable: onScreen,
          builder: (context, on, child) => TickerMode(enabled: on, child: child!),
          child: const ReviseScreen(),
        ),
      ),
      ShotSize.phone,
    );
    onScreen.value = false;
    await settle(tester);
    env.store.collect(env.repo.lemmas[1]);
    await settle(tester);
    expect(find.text('1 word is ready'), findsOneWidget);
    onScreen.value = true;
    await settle(tester);
    expect(find.text('2 words are ready'), findsOneWidget);
  });

  testWidgets('keyboard runs a session, and back ends it', (tester) async {
    final env = await ShotEnv.load(tester);
    final nav = RecordingAppNav();
    await pumpShot(
      tester,
      AppFrame(repo: env.repo, store: env.store, nav: nav, child: const ReviseScreen()),
      ShotSize.desktop,
    );
    await tester.tap(find.text('Start'));
    await settle(tester);
    expect(nav.chromeHidden, isTrue);

    Future<void> key(LogicalKeyboardKey k) async {
      await tester.sendKeyEvent(k);
      await settle(tester);
    }

    await key(LogicalKeyboardKey.enter);
    expect(find.text('Next word'), findsNothing, reason: 'nothing is graded before the answer');
    await key(LogicalKeyboardKey.space);
    expect(find.text('Next word'), findsOneWidget);
    await key(LogicalKeyboardKey.digit1);
    expect(find.text('Got it'), findsOneWidget);
    await key(LogicalKeyboardKey.keyA);
    expect(find.text('Clear'), findsOneWidget);
    await key(LogicalKeyboardKey.enter);
    expect(find.textContaining('2 of ', findRichText: true), findsOneWidget);
    await key(LogicalKeyboardKey.space);
    await key(LogicalKeyboardKey.keyR);
    expect(find.text('Marked remembered'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await settle(tester);
    expect(find.textContaining('2 of ', findRichText: true), findsOneWidget);
    expect(find.text('Next word'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.text('1 word revised'), findsOneWidget);
    expect(nav.chromeHidden, isTrue);
    await tester.tap(find.text('Done'));
    await settle(tester);
    expect(find.text('Revise'), findsOneWidget);
    expect(nav.chromeHidden, isFalse);
    await tester.pump(const Duration(seconds: 7));
    await tester.pump();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('keys belong to a note being edited, and going on saves it', (tester) async {
    final env = await ShotEnv.load(tester);
    await pumpShot(
      tester,
      AppFrame(repo: env.repo, store: env.store, child: const ReviseScreen()),
      ShotSize.phone,
    );
    await tester.tap(find.text('Start'));
    await settle(tester);
    final lemma = env.store.dueNow().first.lemma;
    await tester.tap(find.text('Reveal'));
    await settle(tester);
    await tester.tap(find.bySemanticsLabel(RegExp('how it morphed')).last);
    await settle(tester);
    await tester.enterText(find.byType(EditableText), 'ra and a1');
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    await settle(tester);
    expect(find.text('Got it'), findsNothing, reason: 'keys belong to the field');
    await tester.tap(find.text('Next word'));
    await settle(tester);
    expect(env.store.entryOf(lemma)!.note, 'ra and a1');
    expect(env.store.entryOf(lemma)!.sched.reviews, 1);
  });
}
