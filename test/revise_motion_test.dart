import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/ui/theme/theme.dart';
import 'package:mufradat/ui/widgets/grow_line.dart';
import 'package:mufradat/ui/widgets/step_line.dart';
import 'package:mufradat/ui/widgets/widgets.dart';

/// The shared pieces of the revision touch-up, each by itself: the haptics,
/// the step line and the growing line (revise spec, 2.0).
void main() {
  testWidgets('haptics: three kinds, one call each', (tester) async {
    final felt = <Object?>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') felt.add(call.arguments);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));

    Haptics.tick();
    Haptics.touch();
    Haptics.done();
    await tester.pump();
    expect(felt, [
      'HapticFeedbackType.selectionClick',
      'HapticFeedbackType.lightImpact',
      'HapticFeedbackType.mediumImpact',
    ]);
  });

  group('step line', () {
    StepLinePainter painter(WidgetTester tester) =>
        tester
                .widget<CustomPaint>(
                  find.descendant(of: find.byType(StepLine), matching: find.byType(CustomPaint)),
                )
                .painter!
            as StepLinePainter;

    testWidgets('takes one of height, and says nothing', (tester) async {
      await tester.pumpWidget(_host(const StepLine(step: 3)));
      expect(tester.getSize(find.byType(StepLine)), const Size(300, 1));
      expect(painter(tester).filled, 3);
      expect(
        find.descendant(of: find.byType(StepLine), matching: find.byType(ExcludeSemantics)),
        findsOneWidget,
      );
    });

    testWidgets('the next step fills and empties in its time', (tester) async {
      await tester.pumpWidget(_host(const StepLine(step: 3)));
      await tester.pumpWidget(_host(const StepLine(step: 3, fills: true)));
      await tester.pump(const Duration(milliseconds: 120));
      expect(painter(tester).filled, inExclusiveRange(3, 4));
      await tester.pump(const Duration(milliseconds: 140));
      expect(painter(tester).filled, 4);
      expect(tester.hasRunningAnimations, isFalse);

      await tester.pumpWidget(_host(const StepLine(step: 3)));
      await tester.pump(const Duration(milliseconds: 120));
      expect(painter(tester).filled, inExclusiveRange(3, 4));
      await tester.pump(const Duration(milliseconds: 140));
      expect(painter(tester).filled, 3);
    });

    testWidgets('built full, on another step at once, and never past the top', (tester) async {
      await tester.pumpWidget(_host(const StepLine(step: 2, fills: true)));
      expect(painter(tester).filled, 3);
      // The next card: another step, drawn as it is.
      await tester.pumpWidget(_host(const StepLine(step: 5)));
      expect(painter(tester).filled, 5);
      expect(tester.hasRunningAnimations, isFalse);
      await tester.pumpWidget(_host(const StepLine(step: 8, fills: true)));
      await tester.pump(const Duration(milliseconds: 300));
      expect(painter(tester).filled, 8);
    });

    testWidgets('with animations off one pump shows the end', (tester) async {
      await tester.pumpWidget(_host(const StepLine(step: 0), still: true));
      await tester.pumpWidget(_host(const StepLine(step: 0, fills: true), still: true));
      expect(painter(tester).filled, 1);
      expect(tester.hasRunningAnimations, isFalse);
      await tester.pumpWidget(_host(const StepLine(step: 0), still: true));
      expect(painter(tester).filled, 0);
    });
  });

  group('grow line', () {
    GrowLinePainter painter(WidgetTester tester, [int index = 0]) =>
        tester
                .widget<CustomPaint>(
                  find
                      .descendant(of: find.byType(GrowLine), matching: find.byType(CustomPaint))
                      .at(index),
                )
                .painter!
            as GrowLinePainter;

    testWidgets('grows from nothing, the later lines later', (tester) async {
      await tester.pumpWidget(
        _host(
          const Column(
            children: [
              GrowLine(share: 0.5, color: Color(0xFF000000)),
              GrowLine(share: 1, color: Color(0xFF000000), index: 2, height: 4),
            ],
          ),
        ),
      );
      expect(tester.getSize(find.byType(GrowLine).first), const Size(300, 2));
      expect(tester.getSize(find.byType(GrowLine).last), const Size(300, 4));
      expect(painter(tester).shown, 0);
      await tester.pump(const Duration(milliseconds: 100));
      expect(painter(tester).shown, inExclusiveRange(0, 0.5));
      expect(painter(tester, 1).shown, 0, reason: 'the third line waits 120 ms');
      await tester.pump(const Duration(milliseconds: 350));
      expect(painter(tester).shown, closeTo(0.5, 1e-9));
      expect(painter(tester, 1).shown, inExclusiveRange(0, 1));
      await tester.pump(const Duration(milliseconds: 120));
      expect(painter(tester, 1).shown, closeTo(1, 1e-9));
    });

    testWidgets('moves to a later share in the same time', (tester) async {
      Widget line(double share) => _host(GrowLine(share: share, color: const Color(0xFF000000)));
      await tester.pumpWidget(line(0.2));
      await tester.pump(const Duration(milliseconds: 450));
      await tester.pumpWidget(line(0.8));
      await tester.pump(const Duration(milliseconds: 200));
      expect(painter(tester).shown, inExclusiveRange(0.2, 0.8));
      await tester.pump(const Duration(milliseconds: 250));
      expect(painter(tester).shown, closeTo(0.8, 1e-9));
    });

    testWidgets('keeps to 0 to 1, also for 0/0', (tester) async {
      for (final (share, shown) in [(0 / 0, 0.0), (-1.0, 0.0), (2.0, 1.0), (1 / 0, 0.0)]) {
        await tester.pumpWidget(
          _host(GrowLine(key: UniqueKey(), share: share, color: const Color(0xFF000000))),
        );
        await tester.pump(const Duration(milliseconds: 500));
        expect(painter(tester).shown, closeTo(shown, 1e-9), reason: '$share');
      }
    });

    testWidgets('with animations off one pump shows the end', (tester) async {
      Widget lines(double share) => _host(
        Column(
          children: [
            for (var i = 0; i < 3; i++)
              GrowLine(share: share, color: const Color(0xFF000000), index: i),
          ],
        ),
        still: true,
      );
      await tester.pumpWidget(lines(0.6));
      for (var i = 0; i < 3; i++) {
        expect(painter(tester, i).shown, closeTo(0.6, 1e-9));
      }
      expect(tester.hasRunningAnimations, isFalse);
      await tester.pumpWidget(lines(0.3));
      expect(painter(tester, 2).shown, closeTo(0.3, 1e-9));
      expect(tester.hasRunningAnimations, isFalse);
    });
  });
}

Widget _host(Widget child, {bool still = false}) => MaterialApp(
  theme: AppThemes.light,
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: still),
    child: Material(
      child: Center(child: SizedBox(width: 300, child: child)),
    ),
  ),
);
