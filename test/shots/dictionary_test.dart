import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/app.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/features/dictionary/dictionary_screen.dart';
import 'package:mufradat/features/dictionary/letters.dart';
import 'package:mufradat/features/dictionary/occurrences_page.dart';
import 'package:mufradat/ui/shell/shell.dart';

import '../support/shots.dart';

Widget _frame(ShotEnv env, Widget child, [Brightness brightness = Brightness.light]) =>
    AppFrame(repo: env.repo, store: env.store, brightness: brightness, child: child);

Finder _letter(String letter) =>
    find.descendant(of: find.byType(LetterStrip), matching: find.text(letter));

void main() {
  for (final (name, size, brightness) in [
    ('dictionary-phone', ShotSize.phone, Brightness.light),
    ('dictionary-phone-dark', ShotSize.phone, Brightness.dark),
    ('dictionary-tablet', ShotSize.tablet, Brightness.light),
    ('dictionary-tablet-dark', ShotSize.tablet, Brightness.dark),
    ('dictionary-tablet-landscape', ShotSize.tabletLandscape, Brightness.light),
    ('dictionary-desktop', ShotSize.desktop, Brightness.light),
    ('dictionary-desktop-dark', ShotSize.desktop, Brightness.dark),
  ]) {
    shotTest(name, (tester) async {
      final env = await ShotEnv.load(tester);
      await pumpShot(tester, _frame(env, const DictionaryScreen(), brightness), size);
      await snap(tester, name);
    });
  }

  shotTest('scrolled into kaf', (tester) async {
    final env = await ShotEnv.load(tester);
    await pumpShot(tester, _frame(env, const DictionaryScreen()), ShotSize.phone);
    await tester.ensureVisible(_letter('ك'));
    await tester.pump();
    await tester.tap(_letter('ك'));
    await settle(tester);
    await tester.drag(find.byType(ListView), const Offset(0, -300));
    await settle(tester);
    await snap(tester, 'dictionary-phone-kaf');
  });

  shotTest('heading with a deep letter', (tester) async {
    final env = await ShotEnv.load(tester);
    await pumpShot(tester, _frame(env, const DictionaryScreen()), ShotSize.phone);
    await tester.tap(_letter('ج'));
    await settle(tester);
    await snap(tester, 'dictionary-phone-jim');
  });

  for (final (name, query) in [
    ('root', 'أمن'),
    ('meaning', 'believ'),
    ('none', 'xyz'),
    ('form', 'يؤمنون'),
    ('book-arabic', 'الكتاب'),
    ('no-root', 'جهنم'),
    ('said', 'said'),
    ('book', 'book'),
    ('letter', 'ق'),
    ('letter-latin', 'b'),
    ('spend', 'spend'),
    ('particle', 'from'),
  ]) {
    for (final (suffix, size, brightness) in [
      ('', ShotSize.phone, Brightness.light),
      ('-dark', ShotSize.phone, Brightness.dark),
      ('-desktop', ShotSize.desktop, Brightness.light),
    ]) {
      shotTest('search $name$suffix', (tester) async {
        final env = await ShotEnv.load(tester);
        await pumpShot(tester, _frame(env, const DictionaryScreen(), brightness), size);
        await settle(tester, frames: 30); // the search index
        await tester.enterText(find.byType(TextField), query);
        await settle(tester);
        await snap(tester, 'dictionary-search-$name$suffix');
      });
    }
  }

  shotTest('most used', (tester) async {
    final env = await ShotEnv.load(tester);
    await pumpShot(tester, _frame(env, const DictionaryScreen()), ShotSize.phone);
    await tester.tap(find.text('Most used'));
    await settle(tester);
    await snap(tester, 'dictionary-most-used');
  });

  shotTest('large text', (tester) async {
    final env = await ShotEnv.load(tester);
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpShot(tester, _frame(env, const DictionaryScreen()), ShotSize.phone);
    await snap(tester, 'dictionary-phone-large-text');
  });

  shotTest('large text, results and places', (tester) async {
    final env = await ShotEnv.load(tester);
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpShot(tester, _frame(env, const DictionaryScreen()), ShotSize.phone);
    await settle(tester, frames: 30);
    await tester.enterText(find.byType(TextField), 'أمن');
    await settle(tester);
    await snap(tester, 'dictionary-search-large-text');
    final lemma = env.repo.lemmasOfRoot(env.repo.rootByLetters('أمن')!).first;
    for (final (name, size) in [('phone', ShotSize.phone), ('tablet', ShotSize.tablet)]) {
      await pumpShot(tester, _frame(env, OccurrencesPage(lemma: lemma)), size);
      await settle(tester, frames: 40);
      await snap(tester, 'occurrences-$name-large-text');
    }
  });

  shotTest('places of a word with tall and deep neighbours', (tester) async {
    final env = await ShotEnv.load(tester);
    final word = (await tester.runAsync(() => env.repo.wordAt(const WordLoc(2, 7, 6))))!;
    await pumpShot(
      tester,
      _frame(env, OccurrencesPage(lemma: env.repo.lemmaOf(word)!)),
      ShotSize.phone,
    );
    await settle(tester, frames: 40);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -200));
    await settle(tester);
    await snap(tester, 'occurrences-phone-deep');
  });

  shotTest('keyboard', (tester) async {
    final env = await ShotEnv.load(tester);
    await pumpShot(tester, _frame(env, const DictionaryScreen()), ShotSize.desktop);
    for (var i = 0; i < 3; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    }
    await settle(tester);
    await snap(tester, 'dictionary-desktop-keyboard');
  });

  for (final (name, size) in [
    ('dictionary-shell-phone', ShotSize.phone),
    ('dictionary-shell-tablet', ShotSize.tablet),
  ]) {
    shotTest(name, (tester) async {
      final env = await ShotEnv.load(tester);
      if (size == ShotSize.phone) {
        tester.view.padding = const FakeViewPadding(top: 64, bottom: 40);
        tester.view.viewPadding = const FakeViewPadding(top: 64, bottom: 40);
      }
      await pumpShot(tester, MufradatApp(repo: env.repo, store: env.store), size);
      await tester.tap(find.text('Dictionary'));
      await settle(tester);
      await snap(tester, name);
    });
  }

  for (final (name, size, brightness, scroll) in [
    ('occurrences-phone-top', ShotSize.phone, Brightness.light, 0.0),
    ('occurrences-phone', ShotSize.phone, Brightness.light, 120.0),
    ('occurrences-phone-dark', ShotSize.phone, Brightness.dark, 120.0),
    ('occurrences-tablet', ShotSize.tablet, Brightness.light, 0.0),
    ('occurrences-desktop', ShotSize.desktop, Brightness.light, 120.0),
    ('occurrences-desktop-dark', ShotSize.desktop, Brightness.dark, 0.0),
  ]) {
    shotTest(name, (tester) async {
      final env = await ShotEnv.load(tester);
      final lemma =
          env.repo.lemmaByKey('آمَنَ|أمن') ??
          env.repo.lemmasOfRoot(env.repo.rootByLetters('أمن')!).first;
      expect(lemma.count, 537);
      await pumpShot(tester, _frame(env, OccurrencesPage(lemma: lemma), brightness), size);
      await settle(tester, frames: 40);
      if (scroll > 0) await tester.drag(find.byType(CustomScrollView), Offset(0, -scroll));
      await settle(tester);
      await snap(tester, name);
    });
  }
}
