import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';

/// Every text inside [within] that is on screen has the room it needs: none is
/// cut by an ellipsis or a line limit, and none is wider than its box. An
/// overflow of a row or column fails a test by itself.
void expectNothingCut(WidgetTester tester, {required Finder within}) {
  final texts = find.descendant(of: within, matching: find.byType(RichText));
  expect(texts, findsWidgets);
  for (final element in texts.evaluate()) {
    final box = element.renderObject! as RenderParagraph;
    final text = box.text.toPlainText();
    expect(box.didExceedMaxLines, isFalse, reason: 'cut: "$text"');
    expect(
      box.size.width,
      greaterThanOrEqualTo(
        box.softWrap ? box.getMinIntrinsicWidth(double.infinity) - 1 : box.textSize.width - 1,
      ),
      reason: 'too wide: "$text"',
    );
  }
}

/// The texts on screen that are not in Bangla although they should be: those
/// with a Latin letter in them. Leave out what is the same in both languages
/// with [except].
List<String> latinTexts(
  WidgetTester tester, {
  required Finder within,
  Set<String> except = const {},
}) {
  final latin = RegExp('[A-Za-z]');
  return [
    for (final element in find.descendant(of: within, matching: find.byType(RichText)).evaluate())
      if ((element.widget as RichText).text.toPlainText() case final text
          when latin.hasMatch(text) && !except.contains(text))
        text,
  ];
}

/// Waits until the Quran data of [repo] is in [language], and builds the
/// screens that show it again. The app's own text follows the setting in the
/// next frame; the meanings, the translation and the surah names are read from
/// files first, which a test has to wait for here, after it has changed the
/// setting.
Future<void> dataIn(WidgetTester tester, QuranRepo repo, AppLanguage language) async {
  await tester.runAsync(() => repo.setLanguage(language));
  await tester.pump();
}
