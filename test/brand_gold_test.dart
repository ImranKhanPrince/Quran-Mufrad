import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/features/dictionary/letters.dart';
import 'package:mufradat/features/reader/reader_bar.dart';
import 'package:mufradat/features/revise/session_view.dart';
import 'package:mufradat/ui/shell/navigation_bars.dart';
import 'package:mufradat/ui/theme/theme.dart';
import 'package:mufradat/ui/widgets/widgets.dart';

import 'app_driver.dart';
import 'support/shots.dart';

/// Where the gold of the logo is drawn (design spec, section 2), and the
/// controls in its green.
void main() {
  const c = AppColors.light;

  Finder line(Type within, Color color) => find.descendant(
    of: find.byType(within),
    matching: find.byWidgetPredicate((w) => w is ColoredBox && w.color == color),
  );

  void light(ShotEnv env) =>
      env.store.updateSettings((s) => s.copyWith(theme: AppTheme.light));

  testWidgets('the chosen tab, toggle and letter and the progress are marked in gold', (
    tester,
  ) async {
    final app = await AppDriver.start(tester, ShotSize.phone, prepare: light);
    expect(line(BottomBar, c.gold), findsOneWidget);
    expect(line(ReaderBar, c.gold), findsOneWidget);
    await app.tapText('Dictionary');
    expect(line(LetterStrip, c.gold), findsOneWidget);
    await app.tapText('Revise');
    await app.tapText('Start');
    expect(line(SessionView, c.gold), findsOneWidget);
    await app.finish();
  });

  testWidgets('the keyboard leaves a gold ring', (tester) async {
    final app = await AppDriver.start(tester, ShotSize.phone, prepare: light);
    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.alwaysTraditional;
    addTearDown(
      () => FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic,
    );
    final tab = find.descendant(of: find.byType(BottomBar), matching: find.text('Revise'));
    Focus.of(tester.element(tab)).requestFocus();
    await settle(tester);
    expect(
      find.ancestor(of: tab, matching: find.byType(CustomPaint)).first,
      paints..rrect(color: c.gold, style: PaintingStyle.stroke),
    );
    await app.finish();
  });

  testWidgets('a switch that is on is in the accent', (tester) async {
    final app = await AppDriver.start(tester, ShotSize.phone, prepare: light);
    await app.tapText('Settings');
    expect(
      find.descendant(of: find.byType(AppSwitch).first, matching: find.byType(CustomPaint)),
      paints
        ..rrect(color: c.accent)
        ..rrect()
        ..circle(color: c.onAccent),
    );
    await app.finish();
  });

  testWidgets('the slider is in the accent, its ring and that of a note in gold', (tester) async {
    final app = await AppDriver.start(tester, ShotSize.phone, prepare: light);
    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.alwaysTraditional;
    addTearDown(
      () => FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic,
    );
    Finder ringed(Color color) => find.byWidgetPredicate((w) {
      if (w is! Container) return false;
      final decoration = w.foregroundDecoration;
      return decoration is BoxDecoration && (decoration.border as Border?)?.top.color == color;
    });

    await app.tapWord(const WordLoc(2, 3, 2));
    await app.tapText('Reveal all');
    await app.tap(find.textContaining('to give trust', findRichText: true).last);
    expect(ringed(c.gold), findsOneWidget, reason: 'the note in the word panel');
    await app.back(); // ends the editing
    await app.back(); // closes the panel

    await app.tapText('Library');
    await app.tapText('Roots');
    await app.tapText('safety, security, being free from fear');
    await app.tap(find.textContaining('safety, security', findRichText: true).last);
    expect(ringed(c.gold), findsOneWidget, reason: 'the note on the root page');
    await app.back();
    await app.back();

    await app.tapText('Settings');
    final slider = find.descendant(of: find.byType(AppSlider), matching: find.byType(CustomPaint));
    Focus.of(tester.element(slider.first)).requestFocus();
    await settle(tester);
    expect(
      slider.first,
      paints
        ..rect()
        ..rect(color: c.accent)
        ..circle(color: c.accent)
        ..circle(color: c.gold),
    );
    await app.finish();
  });

  testWidgets('the ring inside the undo bar is in the colour of its text', (tester) async {
    final app = await AppDriver.start(tester, ShotSize.phone, prepare: light);
    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.alwaysTraditional;
    addTearDown(
      () => FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic,
    );
    await app.tapWord(const WordLoc(2, 2, 6));
    Focus.of(tester.element(find.text('Undo'))).requestFocus();
    await settle(tester);
    expect(
      // The ring is painted by the outermost painter of the link.
      find
          .descendant(
            of: find.ancestor(of: find.text('Undo'), matching: find.byType(Tappable)).first,
            matching: find.byType(CustomPaint),
          )
          .first,
      paints..rrect(color: c.onAccent, style: PaintingStyle.stroke),
    );
    await app.finish();
  });

  test('the window behind the first frame has the colour of the app', () {
    String hex(Color color) =>
        '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}'.toUpperCase();
    for (final (folder, colors) in [('values', AppColors.light), ('values-night', AppColors.dark)]) {
      final xml = File('android/app/src/main/res/$folder/colors.xml').readAsStringSync();
      expect(xml, contains('<color name="launch_bg">${hex(colors.bg)}</color>'), reason: folder);
    }
  });
}
