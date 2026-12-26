import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/features/dictionary/occurrences_page.dart';
import 'package:mufradat/features/library/root_page.dart';
import 'package:mufradat/features/reader/reader_screen.dart';
import 'package:mufradat/features/word/word_panel.dart';
import 'package:mufradat/ui/ayah/ayah.dart';
import 'package:mufradat/ui/shell/shell.dart';

import 'app_driver.dart';
import 'support/shots.dart';

/// A place looked up from the list of a word's places, and the way back, in
/// the real app (`AppNav.openInReader`).
void main() {
  const yunfiqun = WordLoc(2, 3, 8); // collected
  Finder label(String pattern) => find.bySemanticsLabel(RegExp(pattern));

  /// What a list row says about the dictionary word at [loc].
  String rowTitle(AppDriver app, WordLoc loc) {
    final word = app.env.repo.surahIfLoaded(loc.surah)!.ayah(loc.ayah).words[loc.word - 1];
    return app.env.repo.lemmaOf(word)!.gloss.trim();
  }

  // The lists load many surahs. A file cached by one test never arrives in
  // the next, whose fake clock is another.
  setUp(rootBundle.clear);

  final list = find.byType(OccurrencesPage);
  double listOffset(WidgetTester tester) => tester
      .state<ScrollableState>(
        find.descendant(of: list, matching: find.byType(Scrollable)).hitTestable().first,
      )
      .position
      .pixels;
  (int, int) saved(AppDriver app) {
    final settings = app.env.store.settings.value;
    return (settings.lastSurah, settings.lastAyah);
  }

  /// Surahs load in real time, and longer on a busy machine.
  Future<void> waitFor(WidgetTester tester, bool Function() isReady) async {
    for (var i = 0; i < 100 && !isReady(); i++) {
      await settle(tester, frames: 4);
    }
    expect(isReady(), isTrue);
  }

  Future<void> scrollList(WidgetTester tester, double distance) async {
    final before = listOffset(tester);
    await tester.drag(list, Offset(0, -distance));
    await settle(tester);
    expect(listOffset(tester), greaterThan(before));
  }

  /// References of places on screen.
  Finder places() => find
      .descendant(of: list, matching: find.textContaining(RegExp(r'^\d+:\d+'), findRichText: true))
      .hitTestable();

  /// Scrolls the list on and opens a place in another surah.
  Future<WordLoc> openFarPlace(AppDriver app, {double scroll = 9000}) async {
    final tester = app.tester;
    if (scroll > 0) await scrollList(tester, scroll);
    await app.tap(places().at(2));
    expect(list, findsNothing);
    await waitFor(tester, () => find.byType(AyahLineView).evaluate().isNotEmpty);
    final word = app.selectedWord!;
    expect(word.surah, isNot(2));
    return word;
  }

  /// Reading 2:150 with [word] open, and the list of its places.
  Future<AppDriver> openList(WidgetTester tester, ShotSize size) async {
    final app = await AppDriver.start(
      tester,
      size,
      prepare: (env) => env.store.updateSettings((s) => s.copyWith(lastAyah: 150)),
    );
    await app.tapWord(const WordLoc(2, 150, 3));
    await app.tapText('Reveal all');
    await tester.ensureVisible(find.textContaining('× in the Quran'));
    await settle(tester);
    await app.tap(label('^Show all '));
    await waitFor(tester, () => places().evaluate().length > 2);
    return app;
  }

  double topOf150(WidgetTester tester) => tester.getTopLeft(find.text('2:150')).dy;

  for (final size in [ShotSize.phone, ShotSize.desktop]) {
    testWidgets('back leads to the list, then to the word, ${size.name}', (tester) async {
      final app = await openList(tester, size);
      expect(saved(app), (2, 150));

      // There and back twice, to compare two places.
      for (final scroll in [2500.0, 900.0]) {
        await scrollList(tester, scroll);
        final at = listOffset(tester);
        expect(at, greaterThan(1000));
        await openFarPlace(app, scroll: 0);
        expect(find.byType(WordPanel), findsOneWidget);
        expect(find.text('Back').hitTestable(), findsOneWidget);
        expect(saved(app), (2, 150), reason: 'he only looks');
        if (size == ShotSize.phone) await app.back(); // the sheet
        await app.back();
        expect(list, findsOneWidget);
        expect(listOffset(tester), at);
      }

      await app.back();
      expect(list, findsNothing);
      expect(topOf150(tester), size == ShotSize.phone ? 32 + 52 + 16 : isNotNull);
      expect(app.selectedWord, const WordLoc(2, 150, 3));
      expect(find.byType(WordPanel), findsOneWidget);
      expect(find.text('What you know'), findsOneWidget, reason: 'still revealed');
      expect(find.text('Back'), findsNothing);
      expect(saved(app), (2, 150));
      await app.finish();
    });
  }

  testWidgets('the link in the bar does the same, also with the sheet open', (tester) async {
    final app = await openList(tester, ShotSize.phone);
    final place = await openFarPlace(app);
    expect(find.byType(WordPanel), findsOneWidget);
    // He reads on there, and then goes back after all.
    await tester.dragFrom(const Offset(195, 330), const Offset(0, -240));
    await settle(tester);
    expect(saved(app).$1, place.surah);
    await app.tapText('Back');
    expect(list, findsOneWidget);
    expect(saved(app), (2, 150));
    await app.finish();
  });

  testWidgets('from another tab, back returns to that tab', (tester) async {
    final app = await AppDriver.start(tester, ShotSize.phone);
    await app.tapText('Library');
    await app.tapText(rowTitle(app, yunfiqun));
    await tester.ensureVisible(find.textContaining('× in the Quran'));
    await settle(tester);
    await app.tap(label('^Show all '));
    await waitFor(tester, () => places().evaluate().length > 2);
    await scrollList(tester, 2000);
    final at = listOffset(tester);
    await app.tap(places().at(2));
    expect(find.byType(ReaderScreen), findsOneWidget);
    expect(saved(app), (2, 2));
    await app.back(); // the sheet
    await app.back();
    expect(list, findsOneWidget);
    expect(listOffset(tester), at);
    await app.tapText('Read');
    expect(app.selectedWord, isNull);
    expect(find.text('2:2'), findsOneWidget);
    expect(find.text('Back'), findsNothing);
    await app.finish();
  });

  testWidgets('the place in the heading of a Library word leads there and back', (tester) async {
    final app = await AppDriver.start(tester, ShotSize.phone);
    await app.tapText('Library');
    await app.tapText(rowTitle(app, yunfiqun));
    await app.tap(label(r'Open 2:3, word 8 in the reader$'));
    expect(find.byType(ReaderScreen), findsOneWidget);
    expect(app.selectedWord, yunfiqun);
    expect(saved(app), (2, 2), reason: 'he only looks');
    await app.back(); // the sheet
    await app.back();
    expect(find.text('My words').hitTestable(), findsOneWidget);
    expect(find.byType(WordPanel), findsOneWidget, reason: 'the word is still open');
    await app.finish();
  });

  testWidgets('a word that occurs once leads from its root page to its ayah', (tester) async {
    final app = await AppDriver.start(tester, ShotSize.phone);
    const place = WordLoc(2, 19, 2);
    final words = app.env.repo.surahIfLoaded(2)!.ayah(19).words;
    final once = app.env.repo.lemmaOf(words[place.word - 1])!;
    expect(once.count, 1);
    await app.tapText('Dictionary');
    await tester.enterText(find.byType(TextField).hitTestable(), 'صوب');
    await settle(tester);
    await app.tap(find.textContaining('77×', findRichText: true).hitTestable().first);
    await tester.ensureVisible(find.text(once.gloss.trim()));
    await settle(tester);
    await app.tapText(once.gloss.trim());
    await waitFor(tester, () => find.text('1× in the Quran').evaluate().isNotEmpty);
    await tester.ensureVisible(find.text('1× in the Quran'));
    await settle(tester);
    await app.tapText('1× in the Quran');
    expect(app.selectedWord, place);
    await app.tapText('Back');
    expect(find.byType(ReaderScreen), findsNothing);
    expect(find.byType(RootPage).hitTestable(), findsOneWidget);
    expect(find.text('1× in the Quran'), findsOneWidget, reason: 'the word is still open');
    await app.finish();
  });

  testWidgets('changing tab makes it the place where he reads', (tester) async {
    final app = await openList(tester, ShotSize.phone);
    final place = await openFarPlace(app);
    await app.back(); // the sheet
    await app.tapText('Settings');
    expect(saved(app), (place.surah, place.ayah));
    await app.tapText('Read');
    expect(find.text(place.ayahLabel), findsOneWidget);
    expect(find.text('Back'), findsNothing);
    expect(find.byType(ReaderScreen, skipOffstage: false), findsOneWidget);
    expect(list, findsNothing);
    final scope = tester.widget<PopScope>(
      find.descendant(of: find.byType(AppShell), matching: find.bySubtype<PopScope>()).first,
    );
    expect(scope.canPop, isTrue, reason: 'the next back leaves the app');
    await app.finish();
  });

  testWidgets('picking a surah makes it the reader, too', (tester) async {
    final app = await openList(tester, ShotSize.desktop);
    await openFarPlace(app);
    await tester.enterText(find.byType(TextField).hitTestable(), 'fatihah');
    await settle(tester);
    await app.tapText('Al-Fatihah');
    expect(find.text('1:1'), findsOneWidget);
    expect(find.text('Back'), findsNothing);
    expect(find.byType(ReaderScreen, skipOffstage: false), findsOneWidget);
    expect(saved(app), (1, 1));
    await app.finish();
  });

  testWidgets('visits on top of each other unwind one by one', (tester) async {
    final app = await openList(tester, ShotSize.desktop);
    final first = await openFarPlace(app);
    await app.tapText('Reveal all');
    await tester.ensureVisible(find.textContaining('× in the Quran'));
    await settle(tester);
    await app.tap(label('^Show all '));
    await waitFor(tester, () => places().evaluate().length > 2);
    final second = await openFarPlace(app, scroll: 3000);
    expect(second, isNot(first));
    await app.back();
    await app.back();
    expect(app.selectedWord, first);
    await app.back();
    await app.back();
    expect(app.selectedWord, const WordLoc(2, 150, 3));
    expect(saved(app), (2, 150));
    // Again two deep, and home by the tab.
    await app.tap(label('^Show all '));
    await waitFor(tester, () => places().evaluate().length > 2);
    await openFarPlace(app);
    await app.tapText('Read');
    expect(app.selectedWord, const WordLoc(2, 150, 3));
    expect(saved(app), (2, 150));
    await app.finish();
  });
}
