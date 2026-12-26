/// Which Arabic is on screen, and in which font: for the tests that a screen
/// draws every word in the font that belongs to its text.
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/ui/widgets/widgets.dart' show hasArabic;

/// The pieces of Arabic text that are drawn now, by font family. What stands in
/// a text field is not among them.
Map<String, Set<String>> drawnArabic(WidgetTester tester) {
  final found = <String, Set<String>>{};
  void walk(InlineSpan span, TextStyle outer) {
    if (span is! TextSpan) return;
    final style = outer.merge(span.style);
    final text = span.text?.trim() ?? '';
    if (hasArabic(text)) (found[style.fontFamily ?? ''] ??= {}).add(text);
    for (final child in span.children ?? const <InlineSpan>[]) {
      walk(child, style);
    }
  }

  for (final text in tester.widgetList<RichText>(find.byType(RichText))) {
    walk(text.text, const TextStyle());
  }
  return found;
}

/// Checks that exactly [words] are in the font of [script], and that nothing
/// with a vowel mark is in another font.
void expectDrawnIn(QuranScript script, WidgetTester tester, Iterable<QuranText> words) {
  final drawn = drawnArabic(tester);
  expect(drawn.remove(script.font.family) ?? const <String>{}, {
    for (final word in words) word.text,
  });
  expect([
    for (final text in drawn.values.expand((texts) => texts))
      if (stripMarks(text) != text) text,
  ], isEmpty);
}
