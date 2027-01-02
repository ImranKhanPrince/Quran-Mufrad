import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/ui/shell/shell.dart';
import 'package:mufradat/ui/theme/theme.dart';
import 'package:mufradat/ui/widgets/svg_path.dart';
import 'package:mufradat/ui/widgets/widgets.dart';

import 'support/shots.dart';

void main() {
  group('mark geometry', () {
    const learning = WordMark(
      status: WordStatus.learning,
      root: true,
      rootApplicable: true,
      familyApplicable: true,
    );

    test('bars and dashes keep their slots', () {
      expect(MarkSize.sm.size, const Size(42, 4));
      expect(MarkSize.lg.size, const Size(56, 5));
      expect(wordMarkShapes(learning), const [
        MarkShape(0, Rect.fromLTWH(0, 0, 12, 4), MarkInk.root, radius: 2),
        MarkShape(1, Rect.fromLTWH(18, 1, 6, 2), MarkInk.neutral),
        MarkShape(2, Rect.fromLTWH(33, 1, 6, 2), MarkInk.neutral),
      ]);
    });

    test('a flag that does not apply leaves its slot empty', () {
      const particle = WordMark(status: WordStatus.learning, meaning: true);
      expect(wordMarkShapes(particle), const [
        MarkShape(2, Rect.fromLTWH(30, 0, 12, 4), MarkInk.meaning, radius: 2),
      ]);
    });

    test('remembered is one line, thicker in list rows, in whole pixels', () {
      const mark = WordMark(status: WordStatus.remembered, root: true, rootApplicable: true);
      for (final ratio in [1.0, 1.5, 2.0, 2.625, 3.0]) {
        final line = wordMarkShapes(mark, devicePixelRatio: ratio).single;
        final row = wordMarkShapes(mark, devicePixelRatio: ratio, listRow: true).single;
        for (final s in [line, row]) {
          expect(s.rect.width, 42);
          expect(s.radius, 0);
          final top = s.rect.top * ratio;
          final height = s.rect.height * ratio;
          expect(top, moreOrLessEquals(top.roundToDouble()));
          expect(height, moreOrLessEquals(height.roundToDouble()));
        }
        expect(row.rect.height, greaterThan(line.rect.height));
        expect(row.rect.height, greaterThanOrEqualTo(1.5));
      }
      expect(wordMarkShapes(mark).single.rect.height, 1);
      expect(wordMarkShapes(mark, listRow: true).single.rect.height, 2);
    });

    test('uncollected words show nothing, or a hollow pill for a met root', () {
      const met = WordMark(rootApplicable: true, familyApplicable: true, familiarRoot: true);
      expect(wordMarkShapes(met), const [
        MarkShape(0, Rect.fromLTWH(0, 0, 12, 4), MarkInk.root, radius: 2, hollow: true),
      ]);
      expect(wordMarkShapes(const WordMark(rootApplicable: true)), isEmpty);
    });

    test('learning wins over the met root, remembered over both', () {
      const l = WordMark(status: WordStatus.learning, rootApplicable: true, familiarRoot: true);
      expect(wordMarkShapes(l).any((s) => s.hollow), isFalse);
      const r = WordMark(status: WordStatus.remembered, rootApplicable: true, familiarRoot: true);
      expect(wordMarkShapes(r).single.slot, 3);
    });

    test('single shows the current state of one flag', () {
      expect(singleMarkShapes(learning, Flag.root).single.ink, MarkInk.root);
      expect(singleMarkShapes(learning, Flag.family).single.rect, const Rect.fromLTWH(3, 1, 6, 2));
      expect(singleMarkShapes(const WordMark(), Flag.root), isEmpty);
      const met = WordMark(rootApplicable: true, familiarRoot: true);
      expect(singleMarkShapes(met, Flag.root).single.hollow, isTrue);
      expect(singleMarkShapes(met, Flag.meaning).single.ink, MarkInk.neutral);
    });

    test('foot is a full bar or a short dash on the left', () {
      expect(
        footMarkShapes(Flag.family, on: true, width: 90).single.rect,
        const Rect.fromLTWH(0, 0, 90, 4),
      );
      expect(
        footMarkShapes(Flag.family, on: false, width: 90).single.rect,
        const Rect.fromLTWH(0, 1, 14, 2),
      );
    });

    test('screen readers hear the state', () {
      expect(describeMark(learning), 'Learning. Root known, family not yet, meaning not yet.');
      expect(
        describeMark(const WordMark(status: WordStatus.learning)),
        'Learning. Meaning not yet.',
      );
      expect(
        describeMark(const WordMark(rootApplicable: true, familiarRoot: true)),
        'Not collected. You have met its root.',
      );
    });

    test('each change has its own time', () {
      const none = WordMark();
      const remembered = WordMark(status: WordStatus.remembered);
      expect(markMotion(none, learning), AppMotion.collect);
      expect(markMotion(learning, remembered), AppMotion.remember);
      expect(markMotion(const WordMark(status: WordStatus.learning), learning), AppMotion.flag);
    });
  });

  test('every icon parses and stays on its grid', () {
    for (final icon in AppIcons.values) {
      final bounds = parseSvgPath(icon.path).getBounds();
      expect(bounds.isEmpty, isFalse);
      expect(Rect.fromLTWH(0, 0, icon.grid, icon.grid).contains(bounds.topLeft), isTrue);
      expect(Rect.fromLTWH(0, 0, icon.grid, icon.grid).contains(bounds.bottomRight), isTrue);
    }
  });

  test('window classes change at the widths of the spec', () {
    final at = {
      320.0: WindowClass.compact,
      599.9: WindowClass.compact,
      600.0: WindowClass.mediumNarrow,
      759.0: WindowClass.mediumNarrow,
      760.0: WindowClass.medium,
      999.0: WindowClass.medium,
      1000.0: WindowClass.mediumWide,
      1279.0: WindowClass.mediumWide,
      1280.0: WindowClass.expanded,
      3000.0: WindowClass.expanded,
    };
    at.forEach((width, expected) => expect(WindowClass.forWidth(width), expected));
  });

  test('the reader has its list of surahs only where the text keeps 600', () {
    final at = {1279.0: false, 1280.0: false, 1347.0: false, 1348.0: true, 1440.0: true};
    at.forEach((width, expected) => expect(WindowClass.readerHasListPane(width), expected));
  });

  test('the page before the app has the colours of the app', () {
    final page = File('web/index.html').readAsStringSync();
    String hex(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
    final css = RegExp(
      r'--(bg|root|family|meaning): (#[0-9A-F]{6});',
    ).allMatches(page).map((m) => (m.group(1), m.group(2)!.toLowerCase()));
    expect(css, [
      for (final c in [AppColors.light, AppColors.dark]) ...[
        ('bg', hex(c.bg)),
        ('root', hex(c.root)),
        ('family', hex(c.family)),
        ('meaning', hex(c.meaning)),
      ],
    ]);
    final size = MarkSize.lg.size;
    expect(page, contains('viewBox="0 0 ${size.width.round()} ${size.height.round()}"'));
    expect(page, contains("addEventListener('flutter-first-frame'"));
    // What it asks for early must be there.
    for (final file in RegExp('href="assets/(assets/[^"]+)"').allMatches(page)) {
      expect(File(file.group(1)!).existsSync(), isTrue, reason: file.group(1));
    }
  });

  test('segments share the room but never cut a label', () {
    expect(SegmentedControl.shareWidth([74, 50, 50], 192), [74, 59, 59]);
    expect(SegmentedControl.shareWidth([60, 50], 214), [107, 107]);
    expect(SegmentedControl.shareWidth([60, 50], 110), [60, 50]);
  });

  group('controls', () {
    testWidgets('have labelled targets of at least 44', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        _themed(
          Column(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              AppButton.primary('Start', onTap: () {}),
              TextLink('Show', onTap: () {}),
              AppChip('All', count: 14, onTap: () {}),
              AppSwitch(value: true, semanticLabel: 'Translation', onChanged: (_) {}),
              SegmentedControl<int>(
                segments: const {0: 'Words', 1: 'Roots'},
                value: 0,
                onChanged: (_) {},
              ),
              Veil(onTap: () {}),
            ],
          ),
        ),
      );
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      semantics.dispose();
    });

    testWidgets('can be touched outside their drawing', (tester) async {
      var taps = 0;
      await tester.pumpWidget(_themed(TextLink('Show', onTap: () => taps++)));
      final box = tester.getRect(find.text('Show'));
      await tester.tapAt(box.topCenter - const Offset(0, 10));
      await tester.tapAt(box.bottomCenter + const Offset(0, 10));
      expect(taps, 2);
      await tester.tapAt(box.bottomCenter + const Offset(0, 14));
      expect(taps, 2);
    });

    testWidgets('segments can be touched up to the edge of their track', (tester) async {
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      for (final scale in [1.0, 1.3]) {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        var value = 0;
        await tester.pumpWidget(
          _themed(
            StatefulBuilder(
              builder: (context, setState) => SegmentedControl<int>(
                segments: const {0: 'Words', 1: 'Roots'},
                value: value,
                onChanged: (v) => setState(() => value = v),
              ),
            ),
          ),
        );
        final track = tester.getRect(find.byType(SegmentedControl<int>));
        expect(track.height, moreOrLessEquals(38 * scale + 6));
        for (final (label, y) in [
          ('Roots', track.top + 1),
          ('Words', track.top + 1),
          ('Roots', track.bottom - 1),
          ('Words', track.bottom - 1),
        ]) {
          await tester.tapAt(Offset(tester.getCenter(find.text(label)).dx, y));
          await tester.pump();
          expect(value, label == 'Words' ? 0 : 1, reason: '$label at $y, $scale');
        }
      }
    });

    testWidgets('slider moves in steps by tap, drag and key', (tester) async {
      var value = 1.0;
      await tester.pumpWidget(
        _themed(
          SizedBox(
            width: 320,
            child: StatefulBuilder(
              builder: (context, setState) => AppSlider(
                value: value,
                min: 0.8,
                max: 1.6,
                step: 0.05,
                semanticLabel: 'Arabic size',
                format: (v) => '${(v * 100).round()}%',
                onChanged: (v) => setState(() => value = v),
              ),
            ),
          ),
        ),
      );
      final box = tester.getRect(find.byType(AppSlider));
      await tester.tapAt(box.center);
      await tester.pump();
      expect(value, 1.2);
      await tester.dragFrom(box.center, const Offset(400, 0));
      await tester.pump();
      expect(value, 1.6);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(value, 1.55);
    });

    testWidgets('a mark animates, and not when animations are off', (tester) async {
      const before = WordMark(status: WordStatus.learning);
      const after = WordMark(status: WordStatus.learning, meaning: true);
      Widget app(WordMark mark, {bool still = false}) => MediaQuery(
        data: MediaQueryData(disableAnimations: still),
        child: _themed(FlagMark(mark)),
      );
      await tester.pumpWidget(app(before));
      await tester.pumpWidget(app(after));
      await tester.pump();
      expect(tester.hasRunningAnimations, isTrue);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpWidget(app(before, still: true));
      await tester.pump();
      expect(tester.hasRunningAnimations, isFalse);
    });
  });

  group('dialog', () {
    testWidgets('answers', (tester) async {
      await tester.pumpWidget(_themed(const SizedBox()));
      final context = tester.element(find.byType(SizedBox).last);
      Future<DialogAnswer> ask() =>
          showAppDialog(context, title: 'Sure?', confirm: 'Yes', cancel: 'No', link: 'Other');
      for (final (label, answer) in const [
        ('Yes', DialogAnswer.confirmed),
        ('No', DialogAnswer.cancelled),
        ('Other', DialogAnswer.link),
      ]) {
        final result = ask();
        await tester.pumpAndSettle();
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
        expect(await result, answer);
      }
      final result = ask();
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(await result, DialogAnswer.cancelled);
    });
  });

  group('shell', () {
    testWidgets('switching tabs keeps each one as it was', (tester) async {
      final shell = await _pumpShell(tester, const Size(390, 844));
      await tester.tap(find.text('read 0'));
      await tester.pump();
      expect(find.text('read 1'), findsOneWidget);
      expect(find.text('library 0'), findsNothing);

      await tester.tap(find.text('Library'));
      await tester.pump();
      expect(shell.tab.value, AppTab.library);
      expect(find.text('library 0'), findsOneWidget);
      expect(find.text('read 1'), findsNothing); // offstage

      await tester.tap(find.text('Read'));
      await tester.pump();
      expect(find.text('read 1'), findsOneWidget);
    });

    testWidgets('state survives a change from bottom bar to rail', (tester) async {
      await _pumpShell(tester, const Size(390, 844));
      expect(find.byType(FlagMark), findsNothing);
      await tester.tap(find.text('read 0'));
      tester.view.physicalSize = const Size(834, 1194);
      await tester.pump();
      expect(find.byType(FlagMark), findsOneWidget); // the rail's mark
      expect(find.text('read 1'), findsOneWidget);
      expect(tester.getTopLeft(find.byType(_Screen)).dx, WindowClass.railWidth);
    });

    testWidgets('a root page opens inside the content area and goes back', (tester) async {
      final shell = await _pumpShell(tester, const Size(1194, 834));
      await tester.tap(find.text('read 0'));
      shell.openRoot(_root);
      await tester.pumpAndSettle();
      expect(find.text('root أمن'), findsOneWidget);
      expect(find.text('Settings'), findsOneWidget); // the rail stays

      shell.openRoot(_root); // already there
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('root أمن'), findsNothing);
      expect(find.text('read 1'), findsOneWidget);
    });

    testWidgets('five tabs in order, in the bar and in the rail', (tester) async {
      const labels = ['Read', 'Revise', 'Library', 'Dictionary', 'Settings'];
      final shell = await _pumpShell(tester, const Size(390, 844));
      for (final (i, label) in labels.indexed) {
        expect(tester.getCenter(find.text(label)).dx, closeTo(78 * i + 39, 0.5));
        await tester.tap(find.text(label));
        await tester.pump();
        expect(shell.tab.value, AppTab.values[i]);
        expect(find.text('${AppTab.values[i].name} 0'), findsOneWidget);
      }
      tester.view.physicalSize = const Size(834, 1194);
      await tester.pump();
      final tops = [for (final label in labels) tester.getTopLeft(find.text(label)).dy];
      expect([for (var i = 1; i < 4; i++) tops[i] - tops[i - 1]], [64, 64, 64]);
      expect(tester.getBottomLeft(find.text('Settings')).dy, greaterThan(1194 - 10 - 64));
      expect(tops.last, greaterThan(tops[3] + 64));
    });

    testWidgets('all labels fit at one size, on narrow phones and with large text', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await _pumpShell(tester, const Size(320, 700));
      for (final (size, room) in const [(Size(320, 700), 64.0), (Size(834, 1194), 71.0)]) {
        tester.view.physicalSize = size;
        await tester.pump();
        final heights = <double>{};
        for (final label in ['Read', 'Revise', 'Library', 'Dictionary', 'Settings']) {
          final text = tester.renderObject<RenderParagraph>(find.text(label));
          expect(text.getMaxIntrinsicWidth(double.infinity), lessThanOrEqualTo(room));
          heights.add(text.size.height);
        }
        expect(heights, hasLength(1));
      }
    });

    testWidgets('the places of a word open like a root page', (tester) async {
      final shell = await _pumpShell(tester, const Size(1194, 834));
      shell.go(AppTab.dictionary);
      await tester.pump();
      await tester.tap(find.text('dictionary 0'));
      shell.openRoot(_root);
      await tester.pumpAndSettle();
      final nav = AppNav.of(tester.element(find.text('root أمن')));
      nav.openOccurrences(_lemma);
      await tester.pumpAndSettle();
      expect(find.text('places of آمَنَ'), findsOneWidget);
      expect(find.text('Settings'), findsOneWidget); // the rail stays

      shell.openOccurrences(_lemma); // already there
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('places of آمَنَ'), findsNothing);
      expect(find.text('root أمن'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('dictionary 1'), findsOneWidget);
    });

    testWidgets('tapping the current tab returns to its first page', (tester) async {
      final shell = await _pumpShell(tester, const Size(390, 844));
      shell.openRoot(_root);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Read'));
      await tester.pumpAndSettle();
      expect(find.text('read 0'), findsOneWidget);
    });

    testWidgets('openInReader switches to Read and leaves the target', (tester) async {
      final shell = await _pumpShell(tester, const Size(390, 844));
      shell.openRoot(_root);
      await tester.pumpAndSettle();
      shell.go(AppTab.library);
      await tester.pumpAndSettle();
      shell.openInReader(const WordLoc(2, 3, 2));
      await tester.pumpAndSettle();
      expect(find.text('read 0'), findsOneWidget);
      expect(shell.readerTarget.value, const WordLoc(2, 3, 2));
    });

    testWidgets('a visit covers what was there; staying drops it', (tester) async {
      final shell = await _pumpShell(tester, const Size(390, 844));
      await tester.tap(find.text('read 0'));
      shell.openOccurrences(_lemma);
      await tester.pumpAndSettle();
      shell.openInReader(const WordLoc(57, 7, 1));
      await tester.pumpAndSettle();
      final nav = AppNav.of(tester.element(find.text('read 0')));
      expect(nav.isVisit.value, isTrue);
      expect(nav.readerTarget.value, const WordLoc(57, 7, 1));
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('places of آمَنَ'), findsOneWidget);

      shell.openInReader(const WordLoc(57, 7, 1));
      await tester.pumpAndSettle();
      final again = AppNav.of(tester.element(find.text('read 0')));
      again.stay();
      await tester.pumpAndSettle();
      expect(again.isVisit.value, isFalse);
      expect(shell.isPageOpen, isFalse);
      expect(find.text('read 0'), findsOneWidget);
      expect(find.byType(_Screen, skipOffstage: false), findsOneWidget);
    });

    testWidgets('a hidden tab is not built or laid out until it is back', (tester) async {
      final shell = await _pumpShell(tester, const Size(390, 844));
      shell.go(AppTab.library);
      await tester.pump();
      await tester.tap(find.text('library 0'));
      await tester.pump();
      shell.go(AppTab.read);
      await tester.pump();
      _Screen.log.clear();
      final nav = AppNav.of(tester.element(find.text('read 0')));

      nav.setChromeHidden(true); // as the word sheet does
      await tester.pumpAndSettle();
      expect(_Screen.log, ['read layout 390 x 844']);
      nav.setChromeHidden(false);
      await tester.pumpAndSettle();
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      tester.view.physicalSize = const Size(834, 1194);
      await tester.pumpAndSettle();
      expect(_Screen.log.where((line) => line.startsWith('library')), isEmpty);

      tester.view.viewInsets = FakeViewPadding.zero;
      shell.go(AppTab.library);
      await tester.pumpAndSettle();
      expect(_Screen.log.last, 'library layout 762 x 1194');
      expect(find.text('library 1'), findsOneWidget);
    });

    testWidgets('content keeps clear of the system areas at the sides', (tester) async {
      final shell = await _pumpShell(tester, const Size(844, 390));
      for (final (left, right) in const [(0.0, 48.0), (48.0, 0.0), (32.0, 48.0)]) {
        tester.view.padding = tester.view.viewPadding = FakeViewPadding(
          left: left,
          top: 24,
          right: right,
        );
        for (final tab in AppTab.values) {
          shell.go(tab);
          await tester.pumpAndSettle();
          final screen = find.byType(_Screen);
          expect(tester.getRect(screen), Rect.fromLTRB(left + 72, 0, 844 - right, 390));
          expect(MediaQuery.paddingOf(tester.element(screen)), const EdgeInsets.only(top: 24));
        }
        shell.go(AppTab.read);
        await tester.pumpAndSettle();
        UndoBar.show(tester.element(find.byType(_Screen)), 'Collected', onUndo: () {});
        await tester.pumpAndSettle(const Duration(milliseconds: 50));
        final bar = tester.getRect(
          find.ancestor(of: find.text('Undo'), matching: find.byType(Container)).first,
        );
        expect(bar.left, left + 72 + 24);
        expect(bar.right, lessThanOrEqualTo(844 - right - 344 - 24));
        await tester.pump(const Duration(seconds: 7));
        await tester.pumpAndSettle();
      }
      // A small phone on its side has no rail.
      tester.view.physicalSize = const Size(568, 320);
      await tester.pumpAndSettle();
      expect(tester.getRect(find.byType(_Screen)).left, 32);
      expect(tester.getRect(find.byType(_Screen)).right, 568 - 48);
    });

    testWidgets('back goes to Read from another tab, then leaves the app', (tester) async {
      final shell = await _pumpShell(tester, const Size(390, 844));
      shell.go(AppTab.settings);
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(shell.tab.value, AppTab.read);
      final scope = tester.widget<PopScope>(
        find.descendant(of: find.byType(AppShell), matching: find.bySubtype<PopScope>()).first,
      );
      expect(scope.canPop, isTrue);
    });

    testWidgets('back asks the page first, such as an open sheet', (tester) async {
      final shell = await _pumpShell(tester, const Size(390, 844));
      shell.go(AppTab.library);
      await tester.pumpAndSettle();
      final state = tester.state<_ScreenState>(find.byType(_Screen));
      state.openSheet();
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(state.sheetOpen, isFalse);
      expect(shell.tab.value, AppTab.library);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(shell.tab.value, AppTab.read);
    });

    testWidgets('a hidden bar belongs to the page that hid it', (tester) async {
      final shell = await _pumpShell(tester, const Size(390, 844));
      final nav = AppNav.of(tester.element(find.text('read 0')));
      expect(tester.getSize(find.byType(_Screen)).height, 844 - 61);
      nav.setChromeHidden(true);
      await tester.pumpAndSettle();
      expect(find.text('Library'), findsNothing);
      expect(tester.getSize(find.byType(_Screen)).height, 844);

      shell.openRoot(_root);
      await tester.pumpAndSettle();
      expect(find.text('Library'), findsOneWidget);
      final rootNav = AppNav.of(tester.element(find.text('root أمن')));
      await tester.binding.handlePopRoute();
      rootNav.setChromeHidden(false); // a page tidying up after itself
      await tester.pumpAndSettle();
      expect(find.text('Library'), findsNothing);

      nav.setChromeHidden(false);
      await tester.pumpAndSettle();
      expect(find.text('Library'), findsOneWidget);
    });

    testWidgets('the marks key opens from the rail', (tester) async {
      await _pumpShell(tester, const Size(834, 1194));
      await tester.tap(find.byType(FlagMark));
      await tester.pumpAndSettle();
      expect(find.byType(MarksKey), findsOneWidget);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.byType(MarksKey), findsNothing);
    });
  });

  group('while visible', () {
    late ValueNotifier<int> source;
    late List<String> calls;

    Widget app({required bool active}) => Directionality(
      textDirection: TextDirection.ltr,
      child: TickerMode(
        enabled: active,
        child: Column(
          children: [
            VisibleBuilder(
              listenable: source,
              builder: (context, child) {
                calls.add('build ${source.value}');
                return Text('${source.value}');
              },
            ),
            _Follower(source, calls),
          ],
        ),
      ),
    );

    testWidgets('a hidden page catches up once, and only if it has to', (tester) async {
      source = ValueNotifier(0);
      addTearDown(source.dispose);
      calls = [];
      await tester.pumpWidget(app(active: true));
      expect(calls, ['build 0']);
      source.value = 1;
      await tester.pump();
      expect(calls, ['build 0', 'called 1', 'build 1']);

      await tester.pumpWidget(app(active: false));
      calls.clear();
      for (var i = 2; i < 6; i++) {
        source.value = i;
        await tester.pump();
      }
      expect(calls, isEmpty);
      await tester.pumpWidget(app(active: true));
      expect(calls..sort(), ['build 5', 'called 5']);
      expect(find.text('5'), findsOneWidget);

      await tester.pump();
      expect(calls, hasLength(2));
    });

    testWidgets('a page under another one is hidden, too', (tester) async {
      source = ValueNotifier(0);
      addTearDown(source.dispose);
      calls = [];
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppThemes.light,
          navigatorKey: navigator,
          home: _Follower(source, calls),
        ),
      );
      navigator.currentState!.push(instantRoute<void>((_) => const SizedBox()));
      await tester.pumpAndSettle();
      source.value = 1;
      source.value = 2;
      expect(calls, isEmpty);
      navigator.currentState!.pop();
      await tester.pumpAndSettle();
      expect(calls, ['called 2']);
      source.value = 3;
      expect(calls, ['called 2', 'called 3']);
      await tester.pumpWidget(const SizedBox());
      source.value = 4; // gone: nobody listens
      expect(calls, hasLength(2));
    });
  });

  group('undo bar', () {
    Rect bar(WidgetTester tester) => tester.getRect(
      find.ancestor(of: find.text('Undo'), matching: find.byType(Container)).first,
    );

    testWidgets('undoes once and goes away', (tester) async {
      await _pumpShell(tester, const Size(390, 844));
      var undone = 0;
      UndoBar.show(
        tester.element(find.text('read 0')),
        'Marked remembered',
        onUndo: () => undone++,
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 50));
      expect(bar(tester), const Rect.fromLTWH(20, 844 - 61 - 12 - 48, 350, 48));
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(undone, 1);
      expect(find.text('Undo'), findsNothing);
    });

    testWidgets('leaves by itself after six seconds', (tester) async {
      await _pumpShell(tester, const Size(390, 844));
      UndoBar.show(tester.element(find.text('read 0')), 'Imported 214 words');
      await tester.pump(const Duration(seconds: 5));
      expect(find.text('Imported 214 words'), findsOneWidget);
      expect(find.text('Undo'), findsNothing);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.text('Imported 214 words'), findsNothing);
    });

    testWidgets('stands on the content gutter from 600', (tester) async {
      await _pumpShell(tester, const Size(834, 1194));
      UndoBar.show(tester.element(find.text('read 0')), 'Collected', onUndo: () {});
      await tester.pumpAndSettle(const Duration(milliseconds: 50));
      expect(bar(tester), const Rect.fromLTWH(96, 1194 - 24 - 48, 370, 48));
      tester.view.physicalSize = const Size(1440, 900);
      await tester.pumpAndSettle(const Duration(milliseconds: 50));
      expect(bar(tester), const Rect.fromLTWH(72 + 272 + 40, 900 - 24 - 48, 420, 48));
      await tester.pump(const Duration(seconds: 7));
      await tester.pumpAndSettle();
    });

    testWidgets('leaves room around the highest and lowest signs', (tester) async {
      await ShotEnv.load(tester); // the fonts
      const ratio = 4.0;
      tester.view.devicePixelRatio = ratio;
      addTearDown(tester.view.reset);
      final key = GlobalKey();
      for (final word in ['عَظِيمٌۭ', 'أُجَاجٌۭ', 'أُمِرُوٓا۟', 'يُوقِنُونَ']) {
        tester.view.physicalSize = const Size(390, 844) * ratio;
        await tester.pumpWidget(
          MaterialApp(
            theme: AppThemes.light,
            home: RepaintBoundary(
              key: key,
              child: UndoBarHost(
                child: ColoredBox(color: AppColors.light.bg, child: const Text('body')),
              ),
            ),
          ),
        );
        UndoBar.show(tester.element(find.text('body')), 'Collected $word', onUndo: () {});
        await tester.pumpAndSettle(const Duration(milliseconds: 50));
        final box = bar(tester);
        // The signs inside the bar, between "Collected" and "Undo".
        final inside = Rect.fromLTRB(box.left + 78, box.top, box.left + 200, box.bottom);
        late final (double, double) ink;
        await tester.runAsync(() async {
          final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await boundary.toImage(pixelRatio: ratio);
          final bytes = (await image.toByteData())!;
          double? top, bottom;
          for (var y = inside.top * ratio; y < inside.bottom * ratio; y++) {
            for (var x = inside.left * ratio; x < inside.right * ratio; x++) {
              if (bytes.getUint8((y.toInt() * image.width + x.toInt()) * 4) < 130) continue;
              top ??= y / ratio;
              bottom = (y + 1) / ratio;
              break;
            }
          }
          ink = (top! - inside.top, inside.bottom - bottom!);
        });
        expect(ink.$1, greaterThanOrEqualTo(3.75), reason: '$word $ink');
        expect(ink.$2, greaterThanOrEqualTo(3.75), reason: '$word $ink');
        UndoBar.hide(tester.element(find.text('body')));
        await tester.pumpAndSettle();
      }
    });

    testWidgets('at the top of a region that asks for it, at every width', (tester) async {
      Widget page({required bool atTop}) => MaterialApp(
        theme: AppThemes.light,
        home: UndoBarHost(
          child: Padding(
            padding: const EdgeInsets.only(top: 60),
            child: UndoBarRegion(
              gutter: 48,
              atTop: atTop,
              child: const Center(child: Text('card')),
            ),
          ),
        ),
      );
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      for (final (size, left, width) in [
        (const Size(390, 844), 20.0, 350.0),
        (const Size(834, 1194), 48.0, 420.0),
      ]) {
        tester.view.physicalSize = size;
        await tester.pumpWidget(page(atTop: false));
        UndoBar.show(tester.element(find.text('card')), 'Marked', onUndo: () {});
        await tester.pumpAndSettle(const Duration(milliseconds: 50));
        expect(bar(tester).bottom, greaterThan(size.height - 30));
        await tester.pumpWidget(page(atTop: true)); // the card is revealed
        await tester.pumpAndSettle(const Duration(milliseconds: 50));
        expect(bar(tester), Rect.fromLTWH(left, 72, width, 48));
        await tester.pumpWidget(page(atTop: false));
        await tester.pumpAndSettle(const Duration(milliseconds: 50));
        expect(bar(tester).bottom, greaterThan(size.height - 30));
        UndoBar.hide(tester.element(find.text('card')));
        await tester.pumpAndSettle();
      }
    });

    testWidgets('a bar of two lines stands where it belongs from its first frame', (tester) async {
      Widget page({required bool atTop}) => MaterialApp(
        theme: AppThemes.light,
        home: UndoBarHost(
          child: Padding(
            padding: const EdgeInsets.only(top: 60),
            child: UndoBarRegion(
              gutter: 48,
              atTop: atTop,
              child: const Center(child: Text('card')),
            ),
          ),
        ),
      );
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 568);
      addTearDown(tester.view.reset);
      const long = 'Collected, and a message long enough to take two lines';
      for (final atTop in [true, false]) {
        await tester.pumpWidget(page(atTop: atTop));
        UndoBar.show(tester.element(find.text('card')), long, onUndo: () {});
        await tester.pump();
        final first = bar(tester);
        expect(first.height, greaterThan(48), reason: 'two lines');
        if (atTop) {
          expect(first.top, 72);
        } else {
          expect(first.bottom, 568 - 12);
        }
        await tester.pumpAndSettle(const Duration(milliseconds: 50));
        expect(bar(tester), first, reason: 'it does not move');
        UndoBar.hide(tester.element(find.text('card')));
        await tester.pumpAndSettle();
      }
    });

    testWidgets('clears an obstacle at the bottom, and follows a region', (tester) async {
      Future<void> pump(Size size, {bool beside = false}) async {
        tester.view.physicalSize = size;
        await tester.pumpWidget(
          MaterialApp(
            theme: AppThemes.light,
            home: UndoBarHost(
              child: Row(
                children: [
                  const SizedBox(width: 100),
                  Expanded(
                    child: UndoBarRegion(
                      gutter: 48,
                      child: Column(
                        children: [
                          const Expanded(child: Text('body')),
                          if (!beside)
                            const UndoBarObstacle(child: SizedBox(width: 600, height: 85)),
                        ],
                      ),
                    ),
                  ),
                  if (beside)
                    const Align(
                      alignment: Alignment.bottomCenter,
                      child: UndoBarObstacle(child: SizedBox(width: 200, height: 85)),
                    ),
                ],
              ),
            ),
          ),
        );
      }

      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pump(const Size(390, 844));
      UndoBar.show(tester.element(find.text('body')), 'Collected', onUndo: () {});
      await tester.pumpAndSettle(const Duration(milliseconds: 50));
      expect(bar(tester).bottom, 844 - 85 - 12);
      await pump(const Size(834, 1194));
      await tester.pumpAndSettle(const Duration(milliseconds: 50));
      expect(bar(tester).left, 148);
      expect(bar(tester).bottom, 1194 - 85 - 12, reason: 'it would cover the buttons');
      await pump(const Size(834, 1194), beside: true);
      await tester.pumpAndSettle(const Duration(milliseconds: 50));
      expect(bar(tester).bottom, 1194 - 24, reason: 'the buttons are in a side pane');
      await tester.pump(const Duration(seconds: 7));
      await tester.pumpAndSettle();
    });
  });

  test('the recording navigation writes down calls', () {
    final nav = RecordingAppNav()
      ..go(AppTab.library)
      ..openRoot(_root)
      ..openOccurrences(_lemma)
      ..openInReader(const WordLoc(2, 3, 2));
    expect(nav.calls, [
      'go library',
      'openRoot أمن',
      'openOccurrences آمَنَ',
      'openInReader 2:3:2',
    ]);
    expect(nav.readerTarget.value, const WordLoc(2, 3, 2));
  });
}

const _root = RootInfo(id: 7, letters: 'أمن', count: 879, lemmaIds: []);

const _lemma = Lemma(
  id: 3,
  text: 'آمَنَ',
  rootId: 7,
  form: 4,
  pos: 'V',
  kind: 'V',
  count: 537,
  gloss: 'believed',
  imperfect: '',
  imperfectTag: '',
  imperative: '',
  key: 'آمَنَ|أمن',
);

Widget _themed(Widget child) => MaterialApp(
  theme: AppThemes.light,
  home: Material(child: Center(child: child)),
);

Future<ShellController> _pumpShell(WidgetTester tester, Size size) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  final shell = ShellController(
    rootPage: (root, _, _, {required overPage}) => Text('root ${root.letters}'),
    occurrencesPage: (lemma) => Text('places of ${lemma.text}'),
  );
  addTearDown(shell.dispose);
  await tester.pumpWidget(
    AppNavScope(
      nav: shell,
      child: MaterialApp(
        theme: AppThemes.light,
        navigatorKey: shell.rootNavigatorKey,
        home: AppShell(controller: shell, screenOf: (tab) => _Screen(tab)),
      ),
    ),
  );
  await tester.pump();
  return shell;
}

/// Follows [source] with [WhileVisible].
class _Follower extends StatefulWidget {
  const _Follower(this.source, this.calls);

  final ValueNotifier<int> source;
  final List<String> calls;

  @override
  State<_Follower> createState() => _FollowerState();
}

class _FollowerState extends State<_Follower> with WhileVisible {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    followWhileVisible(widget.source, () => widget.calls.add('called ${widget.source.value}'));
  }

  @override
  Widget build(BuildContext context) => const SizedBox();
}

/// A screen with something to forget: a count of taps.
class _Screen extends StatefulWidget {
  const _Screen(this.tab);

  final AppTab tab;

  /// Every time one is built for a new size.
  static final List<String> log = [];

  @override
  State<_Screen> createState() => _ScreenState();
}

class _ScreenState extends State<_Screen> {
  int _taps = 0;
  bool sheetOpen = false;

  void openSheet() => setState(() => sheetOpen = true);

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !sheetOpen,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) setState(() => sheetOpen = false);
    },
    child: LayoutBuilder(
      builder: (context, constraints) {
        WindowClass.of(context); // as every real screen does
        final (width, height) = (constraints.maxWidth.round(), constraints.maxHeight.round());
        _Screen.log.add('${widget.tab.name} layout $width x $height');
        return Center(
          child: GestureDetector(
            onTap: () => setState(() => _taps++),
            child: Text('${widget.tab.name} $_taps'),
          ),
        );
      },
    ),
  );
}
