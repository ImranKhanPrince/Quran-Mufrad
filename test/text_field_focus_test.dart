import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/ui/theme/theme.dart';
import 'package:mufradat/ui/widgets/widgets.dart';

/// Found on a device: with a physical keyboard the first key turned the focus
/// ring on, the ring was a new parent above the TextField, the field got a new
/// state without a keyboard connection, and every later key was lost.
void main() {
  testWidgets('the search field keeps its state and its keyboard when the focus ring appears', (
    tester,
  ) async {
    final strategy = FocusManager.instance.highlightStrategy;
    addTearDown(() => FocusManager.instance.highlightStrategy = strategy);
    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.alwaysTouch;

    final query = TextEditingController();
    addTearDown(query.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppThemes.light,
        home: Material(
          child: Center(
            child: SizedBox(
              width: 320,
              child: SearchField(hint: 'Search', controller: query, onClear: query.clear),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byType(SearchField));
    await tester.pump();
    final before = tester.state<EditableTextState>(find.byType(EditableText));
    expect(tester.testTextInput.hasAnyClients, isTrue);

    // The first key of a physical keyboard switches the app to keyboard
    // highlighting, and the field draws its ring.
    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.alwaysTraditional;
    tester.testTextInput.enterText('b');
    await tester.pump();
    await tester.pump();

    expect(tester.state<EditableTextState>(find.byType(EditableText)), same(before));
    expect(tester.testTextInput.hasAnyClients, isTrue);
    tester.testTextInput.enterText('bo');
    await tester.pump();
    expect(query.text, 'bo');

    // And the ring going away again does not disturb it either.
    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.alwaysTouch;
    tester.testTextInput.enterText('boo');
    await tester.pump();
    await tester.pump();
    expect(tester.state<EditableTextState>(find.byType(EditableText)), same(before));
    expect(query.text, 'boo');

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
  });
}
