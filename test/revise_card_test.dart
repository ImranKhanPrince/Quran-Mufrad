import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/features/revise/card_answers.dart';
import 'package:mufradat/features/revise/flashcard_view.dart';
import 'package:mufradat/features/revise/revise_session.dart';
import 'package:mufradat/features/revise/session_view.dart';
import 'package:mufradat/l10n/l10n.dart';
import 'package:mufradat/ui/ayah/ayah.dart';
import 'package:mufradat/ui/shell/shell.dart';
import 'package:mufradat/ui/theme/theme.dart';
import 'package:mufradat/ui/widgets/step_line.dart';

import 'support/shots.dart';

/// The card of a session answers the hand (revise spec 2.1 to 2.4 and 7.1):
/// why the word is here, the prompt, the answers that settle in, the step
/// line, the press and the haptics, the guard against a double tap, the cards
/// that move on, the gliding progress line, and what moved up a step.
const _verb = WordLoc(2, 3, 2); // يُؤْمِنُونَ: root, family and meaning
const _noun = WordLoc(2, 2, 2); // ٱلْكِتَـٰبُ: root and meaning
const _harf = WordLoc(2, 4, 8); // مِن: only a meaning

void main() {
  group('the model', () {
    late QuranRepo repo;
    late UserStore store;
    late DateTime time;
    late Lemma verb;
    late Lemma noun;
    late Lemma harf;

    setUpAll(() async => repo = await QuranRepo.load());

    setUp(() async {
      time = DateTime(2026, 12, 26, 21, 30);
      store = await UserStore.open(
        repo: repo,
        storage: MemoryStorage(),
        clock: () => time,
        autosave: false,
      );
      await repo.surah(2);
      Lemma at(WordLoc loc) =>
          repo.lemmaOf(repo.surahIfLoaded(loc.surah)!.ayah(loc.ayah).words[loc.word - 1])!;
      verb = at(_verb);
      noun = at(_noun);
      harf = at(_harf);
    });

    ReviseSession begin({int limit = 20}) {
      final session = ReviseSession(store, limit: limit);
      addTearDown(session.dispose);
      return session;
    }

    void later(Duration by) => time = time.add(by);

    /// All of it known, on step [box], due now.
    void put(
      Lemma lemma, {
      int box = 0,
      int reviews = 1,
      bool known = true,
      int? due,
      DateTime? last,
    }) {
      final now = time.millisecondsSinceEpoch;
      store.restore(
        lemma,
        WordEntry(
          lemma: lemma,
          status: WordStatus.learning,
          root: known && lemma.hasRoot,
          family: known && lemma.hasFamily,
          meaning: known,
          note: '',
          sources: const [],
          addedAt: now - const Duration(days: 60).inMilliseconds,
          updatedAt: now,
          sched: Sched(
            box: box,
            due: due ?? now - 1000,
            reviews: reviews,
            last: last?.millisecondsSinceEpoch ?? now - const Duration(days: 3).inMilliseconds,
          ),
        ),
      );
    }

    group('why the word is here', () {
      test('first time', () {
        store.collect(verb);
        final card = begin().card;
        expect(card.why.reason, CardReason.first);
        expect(l10n.card.why(card.why), 'First time');
        expect(card.isFirst, isTrue);
      });

      test('starting again, after "Back to learning"', () {
        store.collect(verb);
        store.setRemembered(verb, true);
        later(const Duration(minutes: 5));
        store.setRemembered(verb, false);
        final card = begin().card;
        expect(l10n.card.why(card.why), 'Starting again');
        expect(card.isFirst, isFalse);
      });

      test('extra practice, when nothing is due', () {
        store.collect(verb);
        store.grade(verb, root: true, family: true, meaning: true);
        final card = begin(limit: 5).card;
        expect(card.lemma, verb);
        expect(l10n.card.why(card.why), 'Extra practice');
      });

      test('trying again, after something was not known', () {
        store.collect(verb);
        store.grade(verb, root: true, family: false, meaning: true);
        later(const Duration(minutes: 11));
        expect(l10n.card.why(begin().card.why), 'Trying again');
      });

      test('last seen, in calendar days', () {
        put(verb);
        expect(l10n.card.why(begin().card.why), 'Last seen 3 days ago');
        // Calendar days: late yesterday evening is yesterday.
        put(verb, last: DateTime(2026, 12, 25, 23, 50));
        expect(l10n.card.why(begin().card.why), 'Last seen yesterday');
      });

      test('does not change once the card is graded', () {
        store.collect(verb);
        store.collect(noun);
        final session = begin();
        final card = session.card..reveal();
        final why = card.why;
        card.toggleAll();
        session.grade();
        expect(card.why, why);
        expect(card.isFirst, isTrue);
      });
    });

    group('the prompt', () {
      test('shows while there were fewer than ten reviews in all', () {
        put(verb, reviews: 5);
        put(noun, reviews: 4);
        expect(begin().prompts, isTrue);
        put(harf, reviews: 1);
        expect(begin().prompts, isFalse);
      });

      test('is fixed when the session starts', () {
        put(verb, reviews: 9);
        final session = begin();
        session.card
          ..reveal()
          ..toggleAll();
        session.grade();
        expect(session.prompts, isTrue);
      });
    });

    group('the step line', () {
      test('fills only when all of it is known, the word due and below the top', () {
        put(verb, box: 2);
        final card = begin().card..reveal();
        expect(card.stepsUp, isFalse);
        card
          ..toggle(Flag.root)
          ..toggle(Flag.family);
        expect(card.stepsUp, isFalse);
        card.toggle(Flag.meaning);
        expect(card.stepsUp, isTrue);
        card.toggle(Flag.family);
        expect(card.stepsUp, isFalse, reason: 'one switched off');
      });

      test('not for extra practice, nor on the top step', () {
        put(verb, box: 2, due: time.add(const Duration(days: 2)).millisecondsSinceEpoch);
        final practice = begin(limit: 5).card
          ..reveal()
          ..toggleAll();
        expect(practice.stepsUp, isFalse);
        put(verb, box: 8);
        final top = begin().card
          ..reveal()
          ..toggleAll();
        expect(top.stepsUp, isFalse);
        expect(top.comesBack, 'Comes back in 8 months');
      });

      test('the card that was just graded keeps its step', () {
        put(verb, box: 2);
        put(noun, box: 2);
        final session = begin();
        final card = session.card
          ..reveal()
          ..toggleAll();
        final spoken = card.comesBackSpoken;
        session.grade();
        expect(store.entryOf(card.lemma)!.sched.box, 3);
        expect(card.sched.box, 2);
        expect(card.stepsUp, isTrue);
        expect(card.comesBack, 'Comes back in 7 days');
        expect(card.comesBackSpoken, spoken);
      });

      test('says the step to a screen reader', () {
        put(verb, box: 2);
        final card = begin().card..reveal();
        expect(card.comesBackSpoken, 'Comes back soon. Step 2 of 8.');
        card.toggleAll();
        expect(card.comesBackSpoken, 'Comes back in 7 days. Step 3 of 8.');
      });
    });

    group('moved up a step', () {
      test('from 0 to 1, not 8 to 8, not practice, not remembered', () {
        store.collect(verb); // step 0
        put(noun, box: 8);
        put(harf, box: 3);
        final session = begin();
        final order = <Lemma>[];
        while (!session.isFinished) {
          final card = session.card..reveal();
          order.add(card.lemma);
          if (card.lemma == harf) {
            session.markRemembered();
          } else {
            card.toggleAll();
            session.grade();
          }
        }
        expect(order.toSet(), {verb, noun, harf});
        expect(session.summary.movedUp, 1);

        // Nothing is due now: another round is practice.
        final practice = begin(limit: 5);
        while (!practice.isFinished) {
          practice.card
            ..reveal()
            ..toggleAll();
          practice.grade();
        }
        expect(practice.summary.stats.words, greaterThan(0));
        expect(practice.summary.movedUp, 0);
      });

      test('a miss does not count, and an undo leaves the count right', () {
        put(verb, box: 1);
        put(noun, box: 1);
        put(harf, box: 1);
        final session = begin();
        session.card.reveal();
        final undo = session.markRemembered();
        session.card
          ..reveal()
          ..toggleAll();
        session.grade();
        session.card.reveal();
        session.grade(); // nothing known
        expect(session.isFinished, isTrue);
        expect(session.summary.movedUp, 1);
        undo();
        expect(session.summary.movedUp, 1);
        session.card
          ..reveal()
          ..toggleAll();
        session.grade();
        expect(session.summary.movedUp, 2);
      });
    });
  });

  group('on screen', () {
    testWidgets('the front says why the word is here; the prompt goes with Reveal', (tester) async {
      final env = await _env(tester, [_verb, _noun], reviews: 9);
      final session = await _open(tester, env);
      expect(session.prompts, isTrue);
      expect(find.text('First time'), findsNothing);
      expect(find.text('Last seen 3 days ago'), findsOneWidget);
      expect(find.text('Say the answer to yourself first.'), findsOneWidget);
      await _tap(tester, 'Reveal');
      expect(find.text('Say the answer to yourself first.'), findsNothing);
      expect(find.text('Last seen 3 days ago'), findsOneWidget);
      expect(find.text('Last time'), findsOneWidget);

      final fewer = await _env(tester, [_verb, _noun], reviews: 10);
      await tester.pumpWidget(const SizedBox());
      await _open(tester, fewer);
      expect(find.text('Say the answer to yourself first.'), findsNothing);
    });

    for (final language in AppLanguage.values) {
      shotTest('in a wide, low window the prompt is centred under the ayah (${language.name})', (
        tester,
      ) async {
        final env = await _env(tester, [_verb, _noun], reviews: 9, language: language);
        final session = await _open(tester, env, size: ShotSize.desktop);
        tester.view.physicalSize = const Size(900, 480) * tester.view.devicePixelRatio;
        await settle(tester);
        expect(session.prompts, isTrue);
        final prompt = find.text(L10n.of(language).card.prompt);
        expect(prompt, findsOneWidget);
        expect(tester.widget<Text>(prompt).textAlign, TextAlign.center);
        final ayah = tester.getRect(find.byType(AyahBlock));
        final text = tester.getRect(prompt);
        expect(text.center.dx, moreOrLessEquals(ayah.center.dx, epsilon: 1));
        expect(text.top, greaterThan(ayah.bottom));
        expect(tester.takeException(), isNull);
        await snap(tester, 'rev-card-prompt-900x480-${language.name}');
      });
    }

    testWidgets('a word asked for the first time has no last time', (tester) async {
      final env = await _env(tester, [_verb], reviews: 0);
      await _open(tester, env);
      await _tap(tester, 'Reveal');
      expect(find.text('Last time'), findsNothing);
      expect(find.text('First time'), findsNWidgets(2), reason: 'the why line, and the marks');
      expect(find.text('now'), findsOneWidget);
    });

    testWidgets('the ayah is not built again on Reveal or grading, nor moved', (tester) async {
      final env = await _env(tester, [_verb, _noun], reviews: 0);
      for (final size in [ShotSize.phone, ShotSize.tablet, ShotSize.desktop]) {
        await _open(tester, env, size: size);
        final ayah = tester.widget<AyahBlock>(find.byType(AyahBlock));
        final at = tester.getTopLeft(find.byType(AyahBlock));
        await _tap(tester, 'Reveal');
        await _tap(tester, 'All three');
        await _grade(tester, Flag.family, on: true);
        expect(identical(tester.widget<AyahBlock>(find.byType(AyahBlock)), ayah), isTrue);
        expect(tester.getTopLeft(find.byType(AyahBlock)), at, reason: size.name);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('the answers settle in: root, then family, then meaning', (tester) async {
      final env = await _env(tester, [_verb], reviews: 0);
      await _open(tester, env);
      await tester.tap(find.text('Reveal'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 90));
      final fades = _answerFades(tester);
      expect(fades, hasLength(3));
      expect(fades[0], greaterThan(fades[1]));
      expect(fades[1], greaterThan(fades[2]));
      await tester.pump(const Duration(milliseconds: 240));
      expect(_answerFades(tester), [1, 1, 1]);
    });

    group('the step line', () {
      testWidgets('fills when all of it is known, empties when one goes off', (tester) async {
        final env = await _env(tester, [_verb, _noun], box: 2);
        await _open(tester, env);
        await _tap(tester, 'Reveal');
        expect(_steps(tester), [2]);
        await _tap(tester, 'All three');
        expect(_steps(tester), [3]);
        await _grade(tester, Flag.root, on: true);
        expect(_steps(tester), [2]);
        await _grade(tester, Flag.root);
        expect(_steps(tester), [3]);

        // The card that goes never fills a second part.
        await tester.tap(find.text('Next word'));
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 40));
          expect(_steps(tester), [3]);
        }
        await settle(tester);
        expect(find.text('Reveal'), findsOneWidget);
      });

      testWidgets('says the step to a screen reader', (tester) async {
        final env = await _env(tester, [_verb], box: 2);
        await _open(tester, env);
        await _tap(tester, 'Reveal');
        // Read with the other texts of the card, in place of what is seen.
        Finder spoken(String text) => find.bySemanticsLabel(RegExp('\n${RegExp.escape(text)}\$'));
        expect(spoken('Comes back soon. Step 2 of 8.'), findsOneWidget);
        await _tap(tester, 'All three');
        expect(spoken('Comes back in 7 days. Step 3 of 8.'), findsOneWidget);
        expect(find.bySemanticsLabel(RegExp('Comes back in 7 days\n')), findsNothing);
        expect(find.text('Comes back in 7 days'), findsOneWidget);
      });
    });

    group('haptics', () {
      testWidgets('answer the hand as the table says, and keys are silent', (tester) async {
        final felt = _feel(tester);
        final env = await _env(tester, [_verb, _noun, _harf], box: 0);
        await _open(tester, env);
        await _tap(tester, 'Reveal');
        expect(felt.take(), ['touch']);
        await _grade(tester, Flag.root);
        await _grade(tester, Flag.family);
        expect(felt.take(), ['tick', 'tick']);
        await _grade(tester, Flag.meaning);
        expect(felt.take(), ['done'], reason: 'the step fills with it');
        await _tap(tester, 'Clear');
        expect(felt.take(), ['tick']);
        await _tap(tester, 'All three');
        expect(felt.take(), ['done']);
        await _tap(tester, 'Next word');
        expect(felt.take(), isEmpty);

        // Keys: Space, the digits, A, Enter.
        for (final key in [
          LogicalKeyboardKey.space,
          LogicalKeyboardKey.digit1,
          LogicalKeyboardKey.keyA,
          LogicalKeyboardKey.enter,
        ]) {
          await tester.sendKeyEvent(key);
          await settle(tester);
        }
        expect(felt.take(), isEmpty);
        expect(env.store.entryOf(_lemma(env, _noun))!.sched.reviews, 2, reason: 'graded by Enter');

        await _tap(tester, 'Reveal');
        expect(felt.take(), ['touch']);
        await _tap(tester, 'Mark remembered');
        expect(felt.take(), ['done']);
        expect(env.store.markOf(_lemma(env, _harf)).remembered, isTrue);
      });

      testWidgets('"Both" ticks when no step fills; Skip and End are silent', (tester) async {
        final felt = _feel(tester);
        final env = await _env(tester, [_noun, _verb], box: 8);
        await _open(tester, env);
        await _tap(tester, 'Reveal');
        felt.take();
        await _tap(tester, 'Both');
        expect(felt.take(), ['tick'], reason: 'on the top step nothing fills');
        await _tap(tester, 'Skip');
        await _tap(tester, 'End session');
        expect(felt.take(), isEmpty);
      });
    });

    group('a double tap on Reveal', () {
      for (final still in [false, true]) {
        final name = still ? ', with animations off' : '';
        testWidgets('does not grade the word$name', (tester) async {
          if (still) _reduceMotion(tester);
          final env = await _env(tester, [_verb, _noun, _harf], box: 1);
          final session = await _open(tester, env);
          final verb = _lemma(env, _verb);
          final record = env.store.entryOf(verb);
          final at = tester.getCenter(find.text('Reveal'));
          await tester.tapAt(at);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 120));
          await tester.tapAt(at);
          await tester.pump();
          expect(session.position, 1);
          expect(session.card.lemma, verb);
          expect(identical(env.store.entryOf(verb), record), isTrue);
          for (final other in ['Mark remembered', 'Next word']) {
            await tester.tap(find.text(other));
            await tester.pump();
          }
          expect(session.position, 1, reason: 'both wait for the double tap to pass');

          await tester.pump(const Duration(milliseconds: 190));
          await tester.tap(find.text('Next word'));
          await tester.pump();
          expect(session.position, 2, reason: 'after 300 ms Next word works');
          expect(env.store.entryOf(verb)!.sched.reviews, record!.sched.reviews + 1);
          await settle(tester);
        });

        testWidgets('a grade one frame after Reveal counts$name', (tester) async {
          if (still) _reduceMotion(tester);
          final env = await _env(tester, [_verb, _noun], box: 1);
          final session = await _open(tester, env);
          await tester.tap(find.text('Reveal'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 16));
          await tester.tap(_button(Flag.family, on: false));
          await tester.pump();
          expect(session.card.got(Flag.family), isTrue);
          await tester.tap(find.text('All three'));
          await tester.pump();
          expect(session.card.gotAll, isTrue);
          await settle(tester);
        });
      }
    });

    testWidgets('Reveal 60 ms after Next word reveals the new card', (tester) async {
      final env = await _env(tester, [_verb, _noun], box: 1);
      final session = await _open(tester, env);
      await _tap(tester, 'Reveal');
      await tester.tap(find.text('Next word'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(find.byType(FlashcardView), findsNWidgets(2), reason: 'still moving');
      await tester.tap(find.text('Reveal'));
      await tester.pump();
      expect(session.position, 2);
      expect(session.card.revealed, isTrue);
      await settle(tester);
    });

    testWidgets('cards move on to the left, and back to the right on undo', (tester) async {
      final env = await _env(tester, [_verb, _noun, _harf], box: 1);
      await _open(tester, env);
      final rest = tester.getTopLeft(find.byType(FlashcardView)).dx;
      await _tap(tester, 'Reveal');
      await tester.tap(find.text('Next word'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      var cards = _cardsAt(tester);
      expect(cards.old, lessThan(rest));
      expect(cards.young, greaterThan(rest));
      await settle(tester);
      expect(tester.getTopLeft(find.byType(FlashcardView)).dx, rest);

      await _tap(tester, 'Reveal');
      await _tap(tester, 'Mark remembered');
      await tester.tap(find.text('Undo'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      cards = _cardsAt(tester);
      expect(cards.old, greaterThan(rest));
      expect(cards.young, lessThan(rest));
      await settle(tester);
    });

    testWidgets('the progress line glides, also back on undo', (tester) async {
      final env = await _env(tester, [_verb, _noun, _harf], box: 1);
      await _open(tester, env);
      expect(_progress(tester), 0);
      await _tap(tester, 'Reveal');
      await tester.tap(find.text('Next word'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(_progress(tester), inExclusiveRange(0, 1 / 3));
      await settle(tester);
      expect(_progress(tester), 1 / 3);
      await _tap(tester, 'Reveal');
      await _tap(tester, 'Mark remembered');
      await tester.tap(find.text('Undo'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(_progress(tester), inExclusiveRange(1 / 3, 2 / 3));
      await settle(tester);
      expect(_progress(tester), 1 / 3);
    });

    testWidgets('with animations off one frame shows the end of every change', (tester) async {
      _reduceMotion(tester);
      final env = await _env(tester, [_verb, _noun], box: 2);
      await _open(tester, env);
      await tester.tap(find.text('Reveal'));
      await tester.pump();
      expect(_answerFades(tester), [1, 1, 1]);
      await tester.tap(find.text('All three'));
      await tester.pump();
      expect(_steps(tester), [3]);
      expect(tester.widgetList(find.byType(AnimatedScale)), isEmpty);
      await tester.pump(const Duration(milliseconds: 310));
      await tester.tap(find.text('Next word'));
      await tester.pump();
      expect(find.byType(FlashcardView), findsOneWidget);
      expect(_progress(tester), 0.5);
      expect(tester.getTopLeft(find.byType(FlashcardView)).dx, 0);
    });

    testWidgets('a grade button gives a little under the finger', (tester) async {
      final env = await _env(tester, [_verb], box: 1);
      await _open(tester, env);
      await _tap(tester, 'Reveal');
      final button = _button(Flag.root, on: false);
      final gesture = await tester.startGesture(tester.getCenter(button));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(_scaleIn(tester, button), 0.97);
      await gesture.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(_scaleIn(tester, _button(Flag.root, on: true)), 1);
    });
  });
}

// ---------------------------------------------------------------- helpers

Lemma _lemma(ShotEnv env, WordLoc loc) =>
    env.repo.lemmaOf(env.repo.surahIfLoaded(loc.surah)!.ayah(loc.ayah).words[loc.word - 1])!;

/// The words at [locs], due in this order, all of them known before, on
/// [box]. With [reviews] 0 they are new; otherwise they were last seen three
/// days ago, and the reviews of all of them add up to [reviews].
Future<ShotEnv> _env(
  WidgetTester tester,
  List<WordLoc> locs, {
  int box = 0,
  int reviews = 20,
  AppLanguage language = AppLanguage.en,
}) async {
  final env = await ShotEnv.load(tester, empty: true, language: language);
  final now = shotNow.millisecondsSinceEpoch;
  for (final (i, loc) in locs.indexed) {
    final lemma = _lemma(env, loc);
    final first = reviews == 0;
    env.store.restore(
      lemma,
      WordEntry(
        lemma: lemma,
        status: WordStatus.learning,
        root: !first && lemma.hasRoot,
        family: !first && lemma.hasFamily,
        meaning: !first,
        note: '',
        sources: [loc],
        addedAt: first ? now : now - const Duration(days: 30).inMilliseconds,
        updatedAt: now,
        sched: Sched(
          box: box,
          due: now - 1000 + i,
          reviews: first ? 0 : (i == 0 ? reviews - locs.length + 1 : 1),
          last: first ? 0 : now - const Duration(days: 3).inMilliseconds,
        ),
      ),
    );
  }
  return env;
}

Future<ReviseSession> _open(
  WidgetTester tester,
  ShotEnv env, {
  ShotSize size = ShotSize.phone,
}) async {
  final session = ReviseSession(env.store, limit: 20);
  addTearDown(session.dispose);
  await pumpShot(
    tester,
    AppFrame(repo: env.repo, store: env.store, child: SessionView(session)),
    size,
  );
  return session;
}

Future<void> _tap(WidgetTester tester, String label) async {
  await tester.ensureVisible(find.text(label).last);
  await tester.tap(find.text(label).last);
  await settle(tester);
}

Finder _button(Flag flag, {bool on = false}) =>
    find.bySemanticsLabel(l10n.card.gradeButton(flag, got: on));

Future<void> _grade(WidgetTester tester, Flag flag, {bool on = false}) async {
  final button = _button(flag, on: on);
  await tester.ensureVisible(button);
  await tester.tap(button);
  await settle(tester);
}

void _reduceMotion(WidgetTester tester) {
  tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
    disableAnimations: true,
  );
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
}

/// How far each step line on screen is gold.
List<double> _steps(WidgetTester tester) => [
  for (final paint in tester.widgetList<CustomPaint>(
    find.descendant(of: find.byType(StepLine), matching: find.byType(CustomPaint)),
  ))
    (paint.painter! as StepLinePainter).filled,
];

/// The opacity of root, family and meaning on the card on screen.
List<double> _answerFades(WidgetTester tester) => [
  for (final fade in tester.widgetList<FadeTransition>(
    find.descendant(of: find.byType(CardAnswers), matching: find.byType(FadeTransition)),
  ))
    fade.opacity.value,
];

double _progress(WidgetTester tester) {
  final gold = AppColors.of(tester.element(find.byType(SessionView))).gold;
  final line = find.byWidgetPredicate((w) => w is ColoredBox && w.color == gold);
  return tester
      .widget<FractionallySizedBox>(
        find.ancestor(of: line, matching: find.byType(FractionallySizedBox)).first,
      )
      .widthFactor!;
}

/// Where the card that goes and the one that comes are, left edge.
({double old, double young}) _cardsAt(WidgetTester tester) {
  final cards = find.byType(FlashcardView);
  expect(cards, findsNWidgets(2));
  // The card that goes is first in the stack.
  return (old: tester.getTopLeft(cards.first).dx, young: tester.getTopLeft(cards.last).dx);
}

double _scaleIn(WidgetTester tester, Finder button) => tester
    .widget<AnimatedScale>(find.descendant(of: button, matching: find.byType(AnimatedScale)))
    .scale;

/// The haptics felt, by the names of `Haptics`.
class _Felt {
  final List<String> _all = [];

  List<String> take() {
    final all = [..._all];
    _all.clear();
    return all;
  }
}

_Felt _feel(WidgetTester tester) {
  final felt = _Felt();
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'HapticFeedback.vibrate') {
      felt._all.add(switch (call.arguments) {
        'HapticFeedbackType.selectionClick' => 'tick',
        'HapticFeedbackType.lightImpact' => 'touch',
        'HapticFeedbackType.mediumImpact' => 'done',
        final other => '$other',
      });
    }
    return null;
  });
  addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
  return felt;
}
