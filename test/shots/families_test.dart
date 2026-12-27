import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/features/dictionary/dictionary_screen.dart';
import 'package:mufradat/features/dictionary/occurrences_page.dart';
import 'package:mufradat/features/library/library_screen.dart';
import 'package:mufradat/features/library/root_page.dart';
import 'package:mufradat/features/revise/revise_screen.dart';
import 'package:mufradat/features/word/word_controller.dart';
import 'package:mufradat/features/word/word_panel.dart';
import 'package:mufradat/ui/shell/shell.dart';

import '../support/shots.dart';

/// Every screen that names a verb family, with verbs that are none of the ten
/// and with verbs that have places in two; and names among search results.
void main() {
  const sizes = {
    'phone-360': (ShotSize.phone, Size(360, 780)),
    'phone-448': (ShotSize.phone, Size(448, 900)),
    'tablet': (ShotSize.tablet, Size(834, 1194)),
    'desktop': (ShotSize.desktop, Size(1440, 900)),
  };

  for (final MapEntry(key: name, value: (size, window)) in sizes.entries) {
    for (final dark in [false, true]) {
      final suffix = '$name${dark ? '-dark' : ''}';

      Future<void> show(
        WidgetTester tester,
        ShotEnv env,
        String shot,
        Widget page, {
        Future<void> Function()? act,
      }) async {
        await pumpShot(
          tester,
          AppFrame(
            repo: env.repo,
            store: env.store,
            nav: RecordingAppNav(tab: AppTab.dictionary),
            brightness: dark ? Brightness.dark : Brightness.light,
            child: page,
          ),
          size,
        );
        tester.view.physicalSize = window * size.pixelRatio;
        await settle(tester, frames: 30);
        await act?.call();
        await settle(tester);
        await snap(tester, 'families-$shot-$suffix');
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      }

      shotTest('families $suffix', (tester) async {
        final env = await ShotEnv.load(tester, empty: true);
        RootInfo root(String letters) => env.repo.rootByLetters(letters)!;
        for (final (shot, letters) in [
          ('root-waswasa', 'وسوس'),
          ('root-itmaanna', 'طمأن'),
          ('root-aghna', 'غني'),
          ('root-dana', 'دنو'),
        ]) {
          await show(tester, env, shot, RootPage(root: root(letters)));
        }
        for (final (shot, key) in [
          ('places-aghna', 'أَغْنَتْ|غني'),
          ('places-tamara', 'تَمارَ|مري'),
          ('places-waswasa', 'وَسْوَسَ|وسوس'),
          ('places-ahsa', 'أَحْصَى|حصي'),
        ]) {
          await show(tester, env, shot, OccurrencesPage(lemma: env.repo.lemmaByKey(key)!));
        }
        for (final query in ['moses', 'said', 'lord', 'torah']) {
          await show(
            tester,
            env,
            'search-$query',
            const DictionaryScreen(),
            act: () => tester.enterText(find.byType(TextField), query),
          );
        }
        for (final (shot, loc) in [
          ('word-waswasa', const WordLoc(7, 20, 1)),
          ('word-ishmaazza', const WordLoc(39, 45, 5)),
          ('word-aghna-iv', const WordLoc(7, 48, 9)),
          ('word-aghna-i', const WordLoc(7, 92, 6)),
          ('word-awfa-noun', const WordLoc(9, 111, 25)),
        ]) {
          final words = WordController(repo: env.repo, store: env.store);
          final word = await tester.runAsync(() => env.repo.wordAt(loc));
          words
            ..open(word!)
            ..revealAll();
          await show(
            tester,
            env,
            shot,
            Align(
              alignment: Alignment.topRight,
              child: SizedBox(
                width: name.startsWith('phone') ? window.width : 384,
                child: WordPanel(controller: words),
              ),
            ),
          );
          words.dispose();
        }
        for (final (at, loc) in [
          const WordLoc(7, 20, 1),
          const WordLoc(39, 45, 5),
        ].indexed) {
          final word = await tester.runAsync(() => env.repo.wordAt(loc));
          env.store.collect(env.repo.lemmaOf(word!)!, at: loc);
          if (at == 0) {
            await show(tester, env, 'revise', const ReviseScreen(), act: () async {
              await settle(tester, frames: 30);
              await tester.tap(find.textContaining('Start').last);
              await settle(tester, frames: 30);
              await tester.tap(find.text('Reveal'));
            });
          }
        }
        await show(tester, env, 'library', const LibraryScreen());
      });
    }
  }
}
