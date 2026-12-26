import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/features/dictionary/dictionary_screen.dart';
import 'package:mufradat/features/dictionary/occurrences_page.dart';
import 'package:mufradat/features/dictionary/root_list_row.dart';
import 'package:mufradat/features/library/root_page.dart';
import 'package:mufradat/features/reader/reader_screen.dart';
import 'package:mufradat/features/revise/revise_screen.dart';
import 'package:mufradat/features/word/word_panel.dart';
import 'package:mufradat/ui/shell/navigation_bars.dart';
import 'package:mufradat/ui/theme/theme.dart';
import 'package:mufradat/ui/widgets/widgets.dart';

import 'app_driver.dart';
import 'support/shots.dart';

/// The connections between the areas, in the real app.
void main() {
  const amana = WordLoc(2, 3, 2); // يُؤْمِنُونَ, collected, 537 places
  const yuqin = WordLoc(2, 4, 12); // يُوقِنُونَ, not collected
  const yunfiqun = WordLoc(2, 3, 8); // يُنفِقُونَ, collected

  final bottomBar = find.byType(BottomBar);
  final rail = find.byType(NavRail);
  Finder label(String pattern) => find.bySemanticsLabel(RegExp(pattern));

  /// What a list row says about the dictionary word at [loc].
  String rowTitle(AppDriver app, WordLoc loc) {
    final word = app.env.repo.surahIfLoaded(loc.surah)!.ayah(loc.ayah).words[loc.word - 1];
    return app.env.repo.lemmaOf(word)!.gloss.trim();
  }

  /// The box of the undo bar with [text] in it.
  Rect undoBar(WidgetTester tester, String text) => tester.getRect(
    find
        .ancestor(
          of: find.textContaining(text, findRichText: true),
          matching: find.byWidgetPredicate(
            (w) =>
                w is Container &&
                w.decoration is BoxDecoration &&
                (w.decoration! as BoxDecoration).color == AppColors.light.accent,
          ),
        )
        .first,
  );

  testWidgets('tabs keep their state', (tester) async {
    final app = await AppDriver.start(tester, ShotSize.tablet);
    await app.tapWord(amana);
    await app.tapText('Library');
    await app.tapText('Roots');
    await app.tapText('Settings');
    await app.tapText('Read');
    expect(app.selectedWord, amana);
    expect(find.text('Guess, then reveal'), findsOneWidget);
    await app.tapText('Library');
    expect(find.text('My roots'), findsOneWidget);
    await app.finish();
  });

  testWidgets('word panel to root page, inside the content area, and back', (tester) async {
    final app = await AppDriver.start(tester, ShotSize.tablet);
    await app.tapWord(amana);
    await app.tapText('Tap to reveal');
    await app.tap(label('Open root page, 879 uses'));
    expect(find.byType(RootPage), findsOneWidget);
    expect(tester.getRect(find.byType(RootPage)), const Rect.fromLTRB(72, 0, 834, 1194));
    expect(rail, findsOneWidget);
    expect(find.text('· · ·'), findsOneWidget, reason: 'the meaning is still being guessed');
    await app.tapText('Read'); // the back link; the rail's label comes later in the tree
    expect(app.selectedWord, amana);
    expect(find.text('Guess, then reveal'), findsOneWidget);
    await app.finish();
  });

  testWidgets('word panel to all places, and a place opens in the reader', (tester) async {
    final app = await AppDriver.start(tester, ShotSize.phone);
    await app.tapWord(amana);
    // Root and family bring up the dictionary word, but the list of places
    // would give the meaning away.
    await app.tapText('Tap to reveal');
    await app.tapText('Tap to reveal');
    expect(find.text('537× in the Quran', skipOffstage: false), findsOneWidget);
    expect(label('^Show all 537'), findsNothing);
    await app.tapText('Reveal all');
    await tester.ensureVisible(find.text('537× in the Quran'));
    await settle(tester);
    await app.tap(label('^Show all 537'));
    expect(find.byType(OccurrencesPage), findsOneWidget);
    expect(bottomBar, findsOneWidget);

    await app.tap(label('Open root page'));
    expect(find.byType(RootPage), findsOneWidget);
    expect(find.text('Back'), findsOneWidget);
    await app.tapText('Back');
    expect(find.byType(OccurrencesPage), findsOneWidget);

    await app.tap(find.textContaining('2:8\u2002').first);
    expect(find.byType(OccurrencesPage), findsNothing);
    expect(app.selectedWord!.ayahLabel, '2:8');
    expect(app.lineOf(app.selectedWord!).hitTestable(), findsWidgets);
    expect(find.byType(WordPanel), findsOneWidget);
    await app.finish();
  });

  testWidgets('dictionary to root to places to reader; the list keeps its place', (tester) async {
    final app = await AppDriver.start(tester, ShotSize.phone);
    await app.tapText('Dictionary');
    await tester.drag(find.byType(ListView), const Offset(0, -900));
    await settle(tester);
    double offset() => tester
        .state<ScrollableState>(
          find
              .descendant(of: find.byType(ListView), matching: find.byType(Scrollable))
              .hitTestable()
              .first,
        )
        .position
        .pixels;
    final before = offset();
    await app.tap(find.byType(RootListRow).at(4));
    expect(find.byType(RootPage), findsOneWidget);
    await app.tap(find.descendant(of: find.byType(RootPage), matching: find.text('Dictionary')));
    expect(offset(), before);

    await tester.enterText(find.byType(TextField), 'believ');
    await settle(tester);
    await app.tap(find.byType(RootListRow).first);
    await app.tapText(rowTitle(app, amana));
    await tester.ensureVisible(find.text('537× in the Quran'));
    await settle(tester);
    await app.tap(label('^Show all 537'));
    await app.tap(find.textContaining('2:3\u2002').first);
    expect(find.byType(ReaderScreen), findsOneWidget);
    expect(app.selectedWord, amana);

    // The tab waits where it was left: on the places page.
    await app.back(); // the sheet
    await app.tapText('Dictionary');
    expect(find.byType(OccurrencesPage), findsOneWidget);
    await app.tapText('Dictionary'); // again: to its first page
    expect(find.byType(DictionaryScreen), findsOneWidget);
    expect(find.text('5 roots'), findsOneWidget);
    await app.finish();
  });

  testWidgets('library: the way back carries the name of the view', (tester) async {
    final app = await AppDriver.start(tester, ShotSize.phone);
    await app.tapText('Library');
    await app.tapText(rowTitle(app, yunfiqun));
    await app.tap(label('Open root page'));
    expect(find.text('Roots'), findsNothing);
    await app.tap(find.descendant(of: find.byType(RootPage), matching: find.text('Library')));
    expect(find.byType(WordPanel), findsOneWidget);
    await app.back();
    await app.tapText('Roots');
    await app.tapText('safety, security, being free from fear');
    expect(
      find.descendant(of: find.byType(RootPage), matching: find.text('Roots')),
      findsOneWidget,
    );
    await app.finish();
  });

  testWidgets('a session hides the bottom bar; its card opens the root page', (tester) async {
    final app = await AppDriver.start(tester, ShotSize.phone);
    await app.tapText('Revise');
    expect(bottomBar, findsOneWidget);
    await app.tapText('Start');
    expect(bottomBar, findsNothing);
    await app.tapText('Reveal');
    await tester.ensureVisible(find.bySemanticsLabel(RegExp('Open root page')));
    await settle(tester);
    await app.tap(label('Open root page'));
    expect(find.byType(RootPage), findsOneWidget);
    expect(bottomBar, findsOneWidget);
    await app.back();
    expect(bottomBar, findsNothing);
    expect(find.text('What did you get?'), findsOneWidget, reason: 'the card is as it was');
    await app.back();
    expect(find.byType(ReviseScreen), findsOneWidget);
    expect(find.text('Start'), findsOneWidget);
    expect(bottomBar, findsOneWidget);
    await app.finish();
  });

  group('the undo bar', () {
    for (final (size, rect) in [
      // Above the sheet's action bar.
      (const Size(390, 844), null),
      (const Size(700, 1000), null),
      (const Size(834, 1194), const Rect.fromLTWH(96, 1122, 370, 48)),
      (const Size(1194, 834), const Rect.fromLTWH(108, 762, 420, 48)),
      (const Size(1440, 900), const Rect.fromLTWH(384, 828, 420, 48)),
    ]) {
      testWidgets('in the reader at ${size.width.round()}', (tester) async {
        final app = await AppDriver.start(
          tester,
          ShotSize.tablet,
          prepare: (env) => env.store.updateSettings((s) => s.copyWith(lastAyah: 4)),
        );
        await app.resize(size);
        await app.tapWord(yuqin);
        final bar = undoBar(tester, 'Collected ');
        if (rect != null) {
          expect(bar, rect);
        } else {
          final action = tester.getRect(find.widgetWithText(AppButton, 'Mark remembered'));
          expect(bar.bottom, lessThanOrEqualTo(action.top - 12));
          expect(bar.bottom, greaterThan(action.top - 40));
        }
        await app.finish();
      });

      testWidgets('over a flashcard at ${size.width.round()}', (tester) async {
        final app = await AppDriver.start(tester, ShotSize.tablet);
        await app.resize(size);
        await app.tapText('Revise');
        await app.tapText('Start');
        await app.tapText('Reveal');
        await app.tapText('Mark remembered');
        final reveal = tester.getRect(find.widgetWithText(AppButton, 'Reveal'));
        expect(undoBar(tester, 'Marked').overlaps(reveal), isFalse);
        await app.tapText('Reveal');
        expect(find.text('What did you get?'), findsOneWidget);
        expect(find.text('Undo'), findsNothing, reason: 'the bar must not lie on the answers');
        await app.finish();
      });
    }

    testWidgets('on a root page, above the bottom bar or on its gutter', (tester) async {
      final app = await AppDriver.start(tester, ShotSize.phone);
      await app.tapText('Library');
      await app.tapText('Roots');
      await app.tapText('safety, security, being free from fear');
      await app.tap(label('^Collect ').first);
      expect(undoBar(tester, 'Collected ').bottom, tester.getTopLeft(bottomBar).dy - 12);
      await app.resize(const Size(1440, 900));
      // 760 wide, centred beside the rail; this window keeps the phone's inset.
      expect(undoBar(tester, 'Collected ').topLeft, const Offset(72 + (1368 - 760) / 2, 808));
      await app.finish();
    });
  });

  testWidgets('a phone on its side: everything is clear of the camera and the buttons', (
    tester,
  ) async {
    final app = await AppDriver.start(tester, ShotSize.phone);
    final ratio = tester.view.devicePixelRatio;
    await app.resize(const Size(844, 390));
    await app.tapWord(const WordLoc(2, 2, 7));
    for (final (left, right) in const [(0.0, 48.0), (48.0, 0.0)]) {
      tester.view.padding = tester.view.viewPadding = FakeViewPadding(
        left: left * ratio,
        top: 24 * ratio,
        right: right * ratio,
      );
      await settle(tester);
      expect(tester.takeException(), isNull);
      final clear = Rect.fromLTRB(left, 0, 844 - right, 390);
      for (final control in [
        find.byType(WordPanel),
        find.descendant(of: rail, matching: find.text('Dictionary')),
        find.text('Reveal all'),
        find.text('Translation'),
      ]) {
        expect(control, findsAtLeast(1));
        final box = tester.getRect(control.first);
        expect(box.left, greaterThanOrEqualTo(clear.left), reason: '$control');
        expect(box.right, lessThanOrEqualTo(clear.right), reason: '$control');
      }
    }
  });

  testWidgets('the marks key opens from the rail and from Settings', (tester) async {
    // The empty word panel explains the marks too.
    final key = find.descendant(of: find.byType(AppDialog), matching: find.byType(MarksKey));
    final app = await AppDriver.start(tester, ShotSize.tablet);
    await app.tap(find.descendant(of: rail, matching: find.byType(FlagMark)));
    expect(key, findsOneWidget);
    await app.tapText('OK');
    expect(key, findsNothing);
    await app.tapText('Settings');
    await app.tapText('The marks');
    expect(key, findsOneWidget);
    await app.back();
    expect(key, findsNothing);
  });

  testWidgets('the theme changes at once, in every tab', (tester) async {
    final app = await AppDriver.start(tester, ShotSize.phone);
    await app.tapText('Settings');
    await tester.tap(find.text('Dark').hitTestable());
    await tester.pump();
    expect(AppColors.of(tester.element(find.text('Theme'))).bg, AppColors.dark.bg);
    expect(AppColors.of(tester.element(bottomBar)).bg, AppColors.dark.bg);
    await app.tapText('Read');
    expect(AppColors.of(tester.element(find.byType(ReaderScreen))).bg, AppColors.dark.bg);
  });

  group('resizing keeps the word and what is revealed', () {
    const sizes = [
      Size(700, 1000),
      Size(834, 1194),
      Size(1194, 834),
      Size(1440, 900),
      Size(1100, 800),
      Size(800, 1000),
      Size(610, 900),
      Size(390, 844),
    ];

    testWidgets('in Read', (tester) async {
      final app = await AppDriver.start(tester, ShotSize.phone);
      await app.tapWord(amana);
      await app.tapText('Tap to reveal');
      for (final size in sizes) {
        await app.resize(size);
        expect(app.selectedWord, amana);
        expect(find.byType(WordPanel), findsOneWidget);
        expect(find.text('Tap to reveal', skipOffstage: false), findsNWidgets(2));
      }
      expect(bottomBar, findsNothing, reason: 'the sheet covers it');
      await app.back();
      expect(find.byType(WordPanel), findsNothing);
      expect(bottomBar, findsOneWidget);
      await app.finish();
    });

    testWidgets('in the Library and on the root page', (tester) async {
      final app = await AppDriver.start(tester, ShotSize.phone);
      final heading = find.descendant(
        of: find.byType(WordPanel),
        matching: find.textContaining('Verb · '),
      );
      Future<void> check() async {
        final word = tester.widget<Text>(heading).data;
        for (final size in sizes) {
          await app.resize(size);
          expect(tester.widget<Text>(heading).data, word, reason: '$size');
          expect(find.text('Tap to reveal'), findsNothing);
        }
        await app.back();
        expect(heading, findsNothing);
        expect(bottomBar, findsOneWidget);
      }

      await app.tapText('Library');
      await app.tapText(rowTitle(app, yunfiqun));
      await check();
      await app.tapText('Roots');
      await app.tapText('safety, security, being free from fear');
      await app.tapText(rowTitle(app, amana));
      await check();
      expect(find.byType(RootPage), findsOneWidget);
      await app.finish();
    });
  });

  testWidgets('a note in the sheet: clear of the keyboard; back saves, then closes', (
    tester,
  ) async {
    final app = await AppDriver.start(tester, ShotSize.phone);
    await app.tapWord(amana);
    await app.tapText('Reveal all');
    final top = tester.getTopLeft(find.byType(WordPanel)).dy;
    await app.tap(label('^Root note'));
    await app.keyboard(320);
    expect(tester.getTopLeft(find.byType(WordPanel)).dy, lessThan(top - 200));
    expect(tester.getRect(find.byType(EditableText)).bottom, lessThanOrEqualTo(844 - 320 - 15));
    expect(find.text('Mark remembered').hitTestable(), findsNothing);
    await tester.enterText(find.byType(EditableText), 'to be safe');
    await app.back();
    await app.keyboard(0);
    expect(find.byType(EditableText), findsNothing);
    expect(app.env.store.rootNote(app.env.repo.rootByLetters('أمن')!), 'to be safe');
    expect(tester.getTopLeft(find.byType(WordPanel)).dy, closeTo(top, 1));
    expect(bottomBar, findsNothing);
    await app.back();
    expect(find.byType(WordPanel), findsNothing);
    expect(bottomBar, findsOneWidget);
    await app.finish();
  });
}
