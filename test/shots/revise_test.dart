import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/app.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/features/revise/edge_fades.dart';
import 'package:mufradat/features/revise/revise_screen.dart';
import 'package:mufradat/ui/ayah/ayah.dart';
import 'package:mufradat/ui/shell/shell.dart';
import 'package:mufradat/ui/theme/theme.dart';

import '../support/shots.dart';

/// Revise in all its states, reached by real taps.
void main() {
  for (final size in ShotSize.values) {
    for (final dark in [false, true]) {
      final name = '${size.name}${dark ? '-dark' : ''}';

      shotTest('start $name', (tester) async {
        final env = await _nineWaiting(tester);
        await _open(tester, env, size, dark: dark);
        expect(find.text('9 words are ready'), findsOneWidget);
        await snap(tester, 'revise-start-$name');
      });

      shotTest('card $name', (tester) async {
        final env = await _cardFour(tester, const WordLoc(2, 3, 2));
        await _open(tester, env, size, dark: dark);
        await _start(tester, skip: 3);
        await snap(tester, 'revise-front-$name');
        final before = tester.getTopLeft(find.byType(AyahBlock));
        await _tap(tester, 'Reveal');
        expect(tester.getTopLeft(find.byType(AyahBlock)), before);
        await snap(tester, 'revise-neutral-$name');
        await _grade(tester, 'Root');
        await _grade(tester, 'Family');
        expect(tester.getTopLeft(find.byType(AyahBlock)), before);
        await snap(tester, 'revise-$name');
      });

      shotTest('summary $name', (tester) async {
        final env = await _nineWaiting(tester);
        env.store.saveSession(_poorSession);
        await _open(tester, env, size, dark: dark);
        await _tap(tester, 'All 9');
        await _start(tester);
        for (var i = 0; i < 9; i++) {
          await _tap(tester, 'Reveal');
          if (i.isEven) {
            await _tap(tester, find.text('All three').evaluate().isEmpty ? 'Both' : 'All three');
          } else {
            await _grade(tester, 'Meaning');
          }
          await _tap(tester, i == 8 ? 'Finish' : 'Next word');
        }
        expect(find.text('9 words revised'), findsOneWidget);
        await snap(tester, 'revise-summary-$name');
      });
    }

    shotTest('long ayah ${size.name}', (tester) async {
      final env = await _cardFour(tester, const WordLoc(2, 282, 10));
      await _open(tester, env, size);
      await _start(tester, skip: 3);
      await snap(tester, 'revise-front-long-${size.name}');
      await _tap(tester, 'Reveal');
      await snap(tester, 'revise-long-${size.name}');
      await _tap(tester, 'Show the whole ayah');
      await snap(tester, 'revise-long-whole-${size.name}');
    });

    shotTest('not applicable ${size.name}', (tester) async {
      final env = await _cardFour(tester, const WordLoc(2, 2, 2));
      await _open(tester, env, size);
      await _start(tester, skip: 3);
      await _tap(tester, 'Reveal');
      await _tap(tester, 'Both');
      await snap(tester, 'revise-na-${size.name}');
    });
  }

  shotTest('whole ayah opened on the front, then revealed', (tester) async {
    final env = await _cardFour(tester, const WordLoc(2, 282, 10));
    await _open(tester, env, ShotSize.phone);
    await _start(tester, skip: 3);
    await _tap(tester, 'Show the whole ayah');
    await _tap(tester, 'Reveal');
    await settle(tester);
    await snap(tester, 'revise-long-whole-revealed-phone');
  });

  shotTest('mark remembered shows the undo bar', (tester) async {
    for (final size in [ShotSize.phone, ShotSize.tabletLandscape, ShotSize.desktop]) {
      final env = await _cardFour(tester, const WordLoc(2, 3, 2));
      await _open(tester, env, size);
      await _start(tester, skip: 3);
      await _tap(tester, 'Reveal');
      await _tap(tester, 'Mark remembered');
      await snap(tester, 'revise-undo-${size.name}');
      expect(find.text('Undo'), findsOneWidget);
      await _tap(tester, 'Reveal');
      expect(find.text('Undo'), findsNothing, reason: 'it would lie on the answers');
      await snap(tester, 'revise-undo-revealed-${size.name}');
      await tester.pump(const Duration(seconds: 7));
      await settle(tester);
      await tester.pumpWidget(const SizedBox());
    }
  });

  shotTest('nothing is waiting, and nothing is collected', (tester) async {
    for (final size in [ShotSize.phone, ShotSize.desktop]) {
      final env = await _nineWaiting(tester);
      for (final entry in env.store.dueNow()) {
        env.store.grade(entry.lemma, root: true, family: true, meaning: true);
      }
      await _open(tester, env, size);
      expect(find.text('Practise'), findsOneWidget);
      await snap(tester, 'revise-practise-${size.name}');
      await tester.pumpWidget(const SizedBox());

      await _open(tester, await ShotEnv.load(tester, empty: true), size);
      await snap(tester, 'revise-empty-${size.name}');
      await tester.pumpWidget(const SizedBox());
    }
  });

  shotTest('three pieces, and a word without root or family', (tester) async {
    for (final (name, loc) in [
      ('pieces', const WordLoc(2, 3, 7)),
      ('particle', const WordLoc(2, 4, 8)),
    ]) {
      for (final size in [ShotSize.phone, ShotSize.tablet]) {
        final env = await _cardFour(tester, loc);
        await _open(tester, env, size);
        await _start(tester, skip: 3);
        await _tap(tester, 'Reveal');
        await snap(tester, 'revise-$name-${size.name}');
        await tester.pumpWidget(const SizedBox());
      }
    }
  });

  shotTest('large text, narrow, low and foldable windows', (tester) async {
    for (final (name, size, scale) in [
      ('large-text', const Size(390, 844), 1.3),
      ('narrow', const Size(320, 568), 1.0),
      ('narrow-large-text', const Size(320, 640), 1.3),
      ('low', const Size(844, 390), 1.0),
      ('fold', const Size(620, 760), 1.0),
      ('fold-large-text', const Size(620, 900), 1.3),
    ]) {
      final env = await _cardFour(tester, const WordLoc(2, 3, 2));
      env.store.saveSession(_poorSession);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await _open(tester, env, ShotSize.phone, exact: size);
      await snap(tester, 'revise-$name-start');
      await _start(tester, skip: 3);
      await snap(tester, 'revise-$name-front');
      await _tap(tester, 'Reveal');
      await snap(tester, 'revise-$name');
      await _tap(tester, 'All three');
      await _tap(tester, 'Next word');
      await _tap(tester, 'End session');
      await snap(tester, 'revise-$name-summary');
      await tester.pumpWidget(const SizedBox());
    }
  });

  // The user must have seen the meaning before he says what he knew.
  for (final font in ArabicFont.values) {
    for (final size in _phones) {
      for (final scale in [1.0, 1.3]) {
        final at =
            '${size.width.toInt()}x${size.height.toInt()}${scale > 1 ? '-large' : ''}'
            '${font == ArabicFont.madinah ? '-madinah' : ''}';
        shotTest('the meaning shows after reveal at $at', (tester) async {
          for (final (name, loc) in _cards) {
            final env = await _cardFour(tester, loc, font: font);
            tester.platformDispatcher.textScaleFactorTestValue = scale;
            addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
            _insets(tester, ShotSize.phone);
            await _open(tester, env, ShotSize.phone, exact: size);
            await _start(tester, skip: 3);
            final ayah = tester.getTopLeft(find.byType(AyahBlock));
            await _tap(tester, 'Reveal');
            await snap(tester, 'revise-fit-$name-$at');

            final view = tester.getRect(find.byType(EdgeFades));
            final position = tester
                .state<ScrollableState>(
                  find
                      .descendant(of: find.byType(EdgeFades), matching: find.byType(Scrollable))
                      .first,
                )
                .position;
            final meaning = tester.getRect(
              find.byWidgetPredicate(
                (w) => w is Text && w.style?.fontSize == AppType.answer.fontSize,
              ),
            );
            final clear = position.extentAfter > 1 ? EdgeFades.height : 0;
            expect(meaning.bottom, lessThanOrEqualTo(view.bottom - clear + 0.01), reason: name);
            expect(meaning.top, greaterThanOrEqualTo(view.top), reason: name);
            expect(_shownFades(tester), (above: position.pixels > 1, below: clear > 0));
            if (position.maxScrollExtent == 0) {
              expect(tester.getTopLeft(find.byType(AyahBlock)), ayah, reason: name);
            }
            if (scale == 1 && size.height >= 844) {
              expect(position.pixels, lessThan(16), reason: 'the ayah stays where it is');
            }
            await tester.pumpWidget(const SizedBox());
          }
        });
      }
    }
  }

  // Whole sessions in the Madinah font, the app's default.
  for (final (at, size, scale) in [
    ('360', const Size(360, 800), 1.0),
    ('360-large', const Size(360, 800), 1.3),
    ('448', const Size(448, 997), 1.0),
    ('fold', const Size(620, 900), 1.0),
    ('tablet', const Size(834, 1194), 1.0),
    ('landscape', const Size(1194, 834), 1.0),
    ('desktop', const Size(1440, 900), 1.0),
    ('desktop-large', const Size(1440, 900), 1.3),
  ]) {
    for (final dark in [false, true]) {
      final suffix = '$at-${dark ? 'dark' : 'light'}';
      shotTest('in Madinah, $suffix', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        for (final (name, loc) in [
          ('verb', const WordLoc(2, 3, 2)), // يُؤْمِنُونَ
          ('noun', const WordLoc(2, 7, 11)), // عَذَابٌ
          ('long', const WordLoc(2, 137, 15)), // فَسَيَكْفِيكَهُمُ
          ('outside', const WordLoc(2, 260, 15)), // لِّيَطْمَئِنَّ
        ]) {
          final env = await _cardFour(tester, loc, font: ArabicFont.madinah);
          env.store.saveSession(_poorSession);
          await _open(tester, env, ShotSize.phone, dark: dark, exact: size);
          if (name == 'verb') await snap(tester, 'revise-madinah-start-$suffix');
          await _start(tester, skip: 3);
          await snap(tester, 'revise-madinah-$name-front-$suffix');
          await _tap(tester, 'Reveal');
          await snap(tester, 'revise-madinah-$name-$suffix');
          if (name == 'verb') {
            await _tap(tester, 'All three');
            for (var i = 0; i < 4; i++) {
              await _tap(tester, 'Next word');
              await _tap(tester, 'Reveal');
              final all = find.text('All three').evaluate().isEmpty ? 'Both' : 'All three';
              await _tap(tester, all);
            }
            await _tap(tester, 'Next word');
            await _tap(tester, 'End session');
            await snap(tester, 'revise-madinah-summary-$suffix');
          }
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
        }
      });
    }
  }

  shotTest('a tight card in the dark', (tester) async {
    final env = await _cardFour(tester, const WordLoc(2, 3, 2));
    _insets(tester, ShotSize.phone);
    await _open(tester, env, ShotSize.phone, dark: true, exact: const Size(360, 800));
    await _start(tester, skip: 3);
    await _tap(tester, 'Reveal');
    expect(_shownFades(tester), (above: true, below: true));
    await snap(tester, 'revise-tight-dark');
  });

  shotTest('a note above the on-screen keyboard', (tester) async {
    final env = await _cardFour(tester, const WordLoc(2, 3, 2));
    await _open(tester, env, ShotSize.phone);
    await _start(tester, skip: 3);
    await _tap(tester, 'Reveal');
    await tester.tap(find.bySemanticsLabel(RegExp('^Note on how it morphed')));
    await settle(tester);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300 * 2);
    await settle(tester);
    expect(find.text('Next word'), findsNothing);
    expect(tester.getBottomLeft(find.byType(EditableText)).dy, lessThan(844 - 300));
    await snap(tester, 'revise-editing-phone');
    tester.view.viewInsets = FakeViewPadding.zero;
    await settle(tester);
    await _tap(tester, 'Next word');
    await settle(tester);
  });

  shotTest('in the app, with its navigation', (tester) async {
    final env = await _cardFour(tester, const WordLoc(2, 3, 2));
    for (final size in [ShotSize.phone, ShotSize.desktop]) {
      _insets(tester, size);
      await pumpShot(tester, _app(env), size);
      await tester.tap(find.text('Revise').last);
      await settle(tester);
      await snap(tester, 'revise-app-start-${size.name}');
      await _start(tester, skip: 3);
      if (size == ShotSize.phone) expect(find.text('Library'), findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await settle(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.digit1);
      await tester.sendKeyEvent(LogicalKeyboardKey.digit2);
      await settle(tester);
      await snap(tester, 'revise-app-${size.name}');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);
      expect(find.text('Start'), findsOneWidget);
      expect(find.text('Library'), findsWidgets);
      await tester.pumpWidget(const SizedBox());
    }
  });
}

/// Phones from the smallest to a large one.
const _phones = [Size(320, 568), Size(360, 640), Size(360, 800), Size(390, 844), Size(412, 915)];

const _cards = [
  ('short', WordLoc(2, 3, 2)),
  ('pieces', WordLoc(2, 3, 7)),
  ('long', WordLoc(2, 282, 10)),
];

({bool above, bool below}) _shownFades(WidgetTester tester) {
  final fades = tester
      .widgetList<AnimatedOpacity>(
        find.descendant(of: find.byType(EdgeFades), matching: find.byType(AnimatedOpacity)),
      )
      .toList();
  return (above: fades.first.opacity == 1, below: fades.last.opacity == 1);
}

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

Widget _app(ShotEnv env) => MufradatApp(repo: env.repo, store: env.store);

/// The nine words of the mockup, all due.
Future<ShotEnv> _nineWaiting(WidgetTester tester, {ArabicFont font = ArabicFont.amiri}) async {
  final env = await ShotEnv.load(tester, empty: true, font: font);
  final repo = env.repo;
  for (final (i, (text, root)) in const [
    ('آمَنَ', 'أمن'),
    ('أَنفَقَ', 'نفق'),
    ('مُتَّقي', 'وقي'),
    ('يَقِين', 'يقن'),
    ('إِيمان', 'أمن'),
    ('أَنْعَمَ', 'نعم'),
    ('مَغْضُوب', 'غضب'),
    ('ضالّ', 'ضلل'),
    ('أَمِين', 'أمن'),
  ].indexed) {
    final lemma = repo
        .lemmasOfRoot(repo.rootByLetters(root)!)
        .firstWhere((l) => stripMarks(l.text) == stripMarks(text));
    _put(env.store, lemma, order: i);
  }
  return env;
}

/// Nine words waiting, of which the fourth is the one at [loc].
Future<ShotEnv> _cardFour(
  WidgetTester tester,
  WordLoc loc, {
  ArabicFont font = ArabicFont.amiri,
}) async {
  final env = await _nineWaiting(tester, font: font);
  final ShotEnv(:repo, :store) = env;
  final word = repo.surahIfLoaded(loc.surah)!.ayah(loc.ayah).words[loc.word - 1];
  final lemma = repo.lemmaOf(word)!;
  store.remove(lemma);
  while (store.collectedCount > 8) {
    store.remove(store.dueNow().last.lemma);
  }
  final others = store.dueNow().map((e) => e.lemma).toList();
  for (final (i, l) in others.indexed) {
    _put(store, l, order: i < 3 ? i : i + 1);
  }
  final amana = lemma.text == 'آمَنَ';
  _put(
    store,
    lemma,
    order: 3,
    loc: loc,
    root: amana,
    meaning: !amana,
    // Another correct answer brings it back in three days.
    box: 1,
    note: amana ? 'safety → to give trust → to believe' : '',
  );
  store.setRootNote(repo.rootByLetters('أمن')!, 'safety, security, being free from fear');
  return env;
}

void _put(
  UserStore store,
  Lemma lemma, {
  required int order,
  WordLoc? loc,
  bool root = false,
  bool meaning = false,
  int box = 0,
  String note = '',
}) {
  final now = shotNow.millisecondsSinceEpoch;
  store.restore(
    lemma,
    WordEntry(
      lemma: lemma,
      status: WordStatus.learning,
      root: root,
      family: false,
      meaning: meaning,
      note: note,
      sources: [?loc],
      addedAt: now,
      updatedAt: now,
      sched: Sched(box: box, due: now - 1000 + order),
    ),
  );
}

void _insets(WidgetTester tester, ShotSize size) {
  final phone = size == ShotSize.phone;
  tester.view.padding = tester.view.viewPadding = FakeViewPadding(
    top: phone ? 32 * size.pixelRatio : 0,
    bottom: phone ? 20 * size.pixelRatio : 0,
  );
}

Future<void> _open(
  WidgetTester tester,
  ShotEnv env,
  ShotSize size, {
  bool dark = false,
  Size? exact,
}) async {
  if (exact == null) _insets(tester, size);
  final app = AppFrame(
    repo: env.repo,
    store: env.store,
    brightness: dark ? Brightness.dark : Brightness.light,
    child: const ReviseScreen(),
  );
  await pumpShot(tester, app, size);
  if (exact != null) {
    tester.view.physicalSize = exact * size.pixelRatio;
    await settle(tester);
  }
}

Future<void> _tap(WidgetTester tester, String label) async {
  await tester.ensureVisible(find.text(label).last);
  await tester.tap(find.text(label).last);
  await settle(tester);
}

Future<void> _start(WidgetTester tester, {int skip = 0}) async {
  if (skip > 0 && find.text('All 9').evaluate().isNotEmpty) await _tap(tester, 'All 9');
  await _tap(tester, 'Start');
  for (var i = 0; i < skip; i++) {
    await _tap(tester, 'Skip');
  }
}

Future<void> _grade(WidgetTester tester, String flag) async {
  final button = find.bySemanticsLabel(RegExp('^$flag, '));
  await tester.ensureVisible(button);
  await tester.tap(button);
  await settle(tester);
}
