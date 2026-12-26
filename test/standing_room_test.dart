import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/app.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/features/dictionary/dictionary_screen.dart';
import 'package:mufradat/features/dictionary/occurrences_page.dart';
import 'package:mufradat/features/library/library_screen.dart';
import 'package:mufradat/features/library/root_page.dart';
import 'package:mufradat/features/reader/reader_screen.dart';
import 'package:mufradat/features/reader/surah_list.dart';
import 'package:mufradat/features/revise/start_view.dart';
import 'package:mufradat/ui/ayah/ayah.dart';
import 'package:mufradat/ui/shell/shell.dart';
import 'package:mufradat/ui/widgets/widgets.dart';

import 'support/shots.dart';

const _restored = 'Your words were restored from a backup copy.';

/// Around the row that the arrow keys chose.
bool _isOutline(Decoration decoration) => switch (decoration) {
  BoxDecoration(border: Border(top: BorderSide(width: 2, color: Color(a: 1.0)))) => true,
  _ => false,
};

/// Where the letters of [text] are: an Arabic line box is higher than them.
Rect _letters(RenderParagraph text) {
  final box = text.localToGlobal(Offset.zero) & text.size;
  return Rect.fromCenter(center: box.center, width: box.width, height: box.height * 0.8);
}

/// A standing message stays for as long as it is true, so at the end of every
/// page nothing may be left under it. In the real app.
void main() {
  late UserStore store;

  Future<void> start(WidgetTester tester, {bool message = true}) async {
    final env = await ShotEnv.load(tester);
    final good = env.store.exportJson();
    final storage = MemoryStorage()
      ..data = message ? good.substring(0, 60) : good
      ..previous = good;
    await tester.runAsync(() async {
      store = await UserStore.open(
        repo: env.repo,
        storage: storage,
        clock: () => shotNow,
        autosave: false,
      );
    });
    await pumpShot(tester, MufradatApp(repo: env.repo, store: store), ShotSize.phone);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }

  Future<void> resize(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size * tester.view.devicePixelRatio;
    await settle(tester);
  }

  AppNav navOf(WidgetTester tester, Type page) =>
      AppNav.of(tester.element(find.byType(page).hitTestable().last));

  Finder barWith(String text) =>
      find.ancestor(of: find.text(text), matching: find.byType(Container)).first;

  Future<void> toEnd(WidgetTester tester, Type page) async {
    // The end of a lazy list is an estimate until it is there.
    for (var i = 0; i < 6; i++) {
      final all = find.descendant(
        of: find.byType(page),
        matching: find.byWidgetPredicate((w) => w is Scrollable && w.axis == Axis.vertical),
      );
      for (final state in tester.stateList<ScrollableState>(all)) {
        if (!TickerMode.valuesOf(state.context).enabled) continue;
        state.position.jumpTo(state.position.maxScrollExtent);
      }
      await settle(tester, frames: 4);
    }
  }

  /// The text on screen in [page] that lies under the bar with the message.
  List<String> under(WidgetTester tester, Type page) {
    final bar = tester.getRect(barWith(_restored));
    return [
      for (final element
          in find.descendant(of: find.byType(page), matching: find.byType(RichText)).evaluate())
        if (TickerMode.valuesOf(element).enabled)
          if (element.renderObject case final RenderParagraph text)
            if (_letters(text).overlaps(bar)) text.text.toPlainText(),
    ];
  }

  const sizes = [
    Size(320, 640),
    Size(448, 998),
    Size(700, 1000),
    Size(834, 1194),
    Size(1194, 834),
    Size(1440, 900),
  ];

  testWidgets('the end of every page comes clear of a standing message', (tester) async {
    await start(tester);
    Future<void> check(Type page) async {
      for (final size in sizes) {
        await resize(tester, size);
        expect(find.text(_restored), findsOneWidget, reason: '$page at $size');
        await toEnd(tester, page);
        expect(under(tester, page), isEmpty, reason: '$page at $size');
        expect(tester.takeException(), isNull, reason: '$page at $size');
      }
    }

    final repo = store.repo;
    await check(ReaderScreen);
    final nav = navOf(tester, ReaderScreen)..go(AppTab.library);
    await settle(tester);
    await check(LibraryScreen);
    navOf(tester, LibraryScreen).openRoot(repo.rootByLetters('قول')!);
    await settle(tester);
    await check(RootPage);
    navOf(tester, RootPage).openOccurrences(repo.lemmaByKey('آمَنَ|أمن')!);
    await settle(tester);
    await check(OccurrencesPage);
    nav.go(AppTab.dictionary);
    await settle(tester);
    await check(DictionaryScreen);
    nav.go(AppTab.revise);
    await settle(tester);
    await check(StartView);
  });

  testWidgets('so does the list of surahs where it covers the reader', (tester) async {
    await start(tester);
    await tester.tap(find.text('Al-Baqarah').hitTestable());
    await settle(tester);
    for (final size in const [Size(320, 640), Size(448, 998), Size(700, 1000)]) {
      await resize(tester, size);
      await toEnd(tester, SurahList);
      expect(find.text('An-Nas').hitTestable(), findsOneWidget, reason: '$size');
      expect(under(tester, SurahList), isEmpty, reason: '$size');
    }
  });

  testWidgets('Start is clear of the message, in a low window too', (tester) async {
    await start(tester);
    navOf(tester, ReaderScreen).go(AppTab.revise);
    for (final size in [...sizes, const Size(800, 400), const Size(1280, 500)]) {
      for (final scale in [1.0, 1.3]) {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        await resize(tester, size);
        await toEnd(tester, StartView);
        final button = tester.getRect(
          find.descendant(of: find.byType(StartView), matching: find.byType(AppButton)),
        );
        final bar = tester.getRect(barWith(_restored));
        expect(button.overlaps(bar), isFalse, reason: '$size at $scale');
        expect(button.bottom, lessThanOrEqualTo(bar.top), reason: '$size at $scale');
        expect(tester.takeException(), isNull, reason: '$size at $scale');
      }
    }
  });

  testWidgets('a page has as much room as before without a message or with undo alone', (
    tester,
  ) async {
    await start(tester, message: false);
    final nav = navOf(tester, ReaderScreen);
    double end() => tester
        .state<ScrollableState>(
          find
              .descendant(
                of: find.byType(LibraryScreen),
                matching: find.byWidgetPredicate((w) => w is Scrollable && w.axis == Axis.vertical),
              )
              .first,
        )
        .position
        .maxScrollExtent;
    nav.go(AppTab.library);
    await resize(tester, const Size(834, 600));
    await toEnd(tester, LibraryScreen);
    final before = end();
    expect(StandingRoom.of(tester.element(find.byType(LibraryScreen))), 0);
    UndoBar.show(tester.element(find.byType(LibraryScreen)), 'Collected', onUndo: () {});
    await settle(tester);
    expect(find.text('Collected'), findsOneWidget);
    expect(end(), before);
  });

  testWidgets('the row chosen with the keyboard stays clear of the message', (tester) async {
    await start(tester);
    navOf(tester, ReaderScreen).go(AppTab.dictionary);
    await resize(tester, const Size(1440, 900));
    await tester.tap(find.byType(TextField).hitTestable());
    await settle(tester);
    for (var i = 0; i < 24; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      final chosen = find.descendant(
        of: find.byType(DictionaryScreen),
        matching: find.byWidgetPredicate((w) => w is DecoratedBox && _isOutline(w.decoration)),
      );
      expect(chosen, findsOneWidget, reason: 'row $i');
      expect(
        tester.getRect(chosen).bottom,
        lessThanOrEqualTo(tester.getRect(barWith(_restored)).top),
        reason: 'row $i',
      );
    }
  });

  testWidgets('so does a row reached with the Tab key', (tester) async {
    await start(tester);
    final repo = store.repo;
    navOf(tester, ReaderScreen).go(AppTab.library);
    await settle(tester);

    /// The focused rows whose lower edge the bar covers.
    Future<void> check(Type page, {int least = 10}) async {
      for (final size in const [Size(448, 998), Size(834, 600), Size(700, 700), Size(1440, 900)]) {
        await resize(tester, size);
        var rows = 0;
        for (var i = 0; i < 45; i++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
          await tester.pump();
          final focused = FocusManager.instance.primaryFocus?.context;
          final box = focused?.findRenderObject();
          if (focused == null || box is! RenderBox || Scrollable.maybeOf(focused) == null) continue;
          final row = box.localToGlobal(Offset.zero) & box.size;
          // The bar has a link of its own.
          final bar = tester.getRect(barWith(_restored));
          if (bar.expandToInclude(row) == bar) continue;
          rows++;
          expect(row.overlaps(bar), isFalse, reason: '$page at $size, step $i: $row, bar $bar');
        }
        expect(rows, greaterThan(least), reason: '$page at $size');
      }
    }

    await check(LibraryScreen);
    navOf(tester, LibraryScreen).openRoot(repo.rootByLetters('قول')!);
    await settle(tester);
    await check(RootPage);
    navOf(tester, RootPage).openOccurrences(repo.lemmaByKey('آمَنَ|أمن')!);
    await settle(tester);
    await check(OccurrencesPage);
  });

  testWidgets('so does the word chosen with the keyboard in the reader', (tester) async {
    await start(tester);
    await resize(tester, const Size(834, 1194));
    AyahLineView line(Element element) => element.widget as AyahLineView;
    Iterable<Element> chosen() => find
        .byType(AyahLineView)
        .evaluate()
        .where((e) => line(e).focused != null && line(e).line.contains(line(e).focused!));
    for (var i = 0; i < 12 && chosen().isEmpty; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
    }
    expect(chosen(), isNotEmpty);
    for (var i = 0; i < 25; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      final box = chosen().single.renderObject! as RenderBox;
      expect(
        box.localToGlobal(Offset(0, box.size.height)).dy,
        lessThanOrEqualTo(tester.getRect(barWith(_restored)).top),
        reason: 'line $i',
      );
    }
  });

  testWidgets('the room is as high as the message is drawn', (tester) async {
    await start(tester);
    navOf(tester, ReaderScreen).go(AppTab.library);
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    await resize(tester, const Size(320, 700));
    final bar = tester.getRect(barWith(_restored));
    expect(bar.height, greaterThan(48 * 1.6), reason: 'more than two lines');
    expect(StandingRoom.of(tester.element(find.byType(LibraryScreen))), 12 + bar.height + 12);
    await toEnd(tester, LibraryScreen);
    expect(under(tester, LibraryScreen), isEmpty);
  });
}
