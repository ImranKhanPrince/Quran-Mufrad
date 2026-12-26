import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';

import '../app_driver.dart';
import '../support/shots.dart';

/// The main mockups of docs/design, and the dictionary, in the real app: each
/// state is reached by taps from the start of the app. The PNGs have the
/// names of the mockups.
void main() {
  const amana = WordLoc(2, 3, 2); // يُؤْمِنُونَ
  const yuqin = WordLoc(2, 4, 12); // يُوقِنُونَ

  void dark(ShotEnv env) =>
      env.store.updateSettings((s) => s.copyWith(theme: AppTheme.dark, showGloss: true));

  _shot('reader-phone', ShotSize.phone, (app) async {
    await app.tapWord(amana);
    await app.tapText('Tap to reveal');
    await app.tapText('Tap to reveal');
  });
  _shot('reader-phone-dark', ShotSize.phone, (_) async {}, prepare: dark);
  _shot('reader-tablet', ShotSize.tablet, (app) => app.tapWord(yuqin));
  _shot('reader-tablet-landscape', ShotSize.tabletLandscape, (app) async {
    await app.tapWord(const WordLoc(2, 2, 7));
    await app.tapText('Reveal all');
  });
  _shot('reader-desktop', ShotSize.desktop, (app) async {
    await app.tapWord(amana);
    await app.tapText('Reveal all');
  });

  Future<void> card(AppDriver app) async {
    await app.tapText('Revise');
    await app.tapText('Start');
    await app.tapText('Reveal');
    await app.tap(find.bySemanticsLabel(RegExp('^Root, ')).last);
    await app.tap(find.bySemanticsLabel(RegExp('^Family, ')).last);
  }

  _shot('revise-phone', ShotSize.phone, card);
  _shot('revise-desktop', ShotSize.desktop, card);
  _shot('revise-start-phone', ShotSize.phone, (app) => app.tapText('Revise'));

  _shot('library-phone', ShotSize.phone, (app) => app.tapText('Library'));
  _shot('library-desktop', ShotSize.desktop, (app) async {
    await app.tapText('Library');
    // The first of the words, يُنفِقُونَ.
    final word = app.env.repo.surahIfLoaded(2)!.ayah(3).words[7];
    await app.tapText(app.env.repo.lemmaOf(word)!.gloss.trim());
  });
  Future<void> root(AppDriver app) async {
    await app.tapText('Library');
    await app.tapText('Roots');
    await app.tapText('safety, security, being free from fear');
  }

  _shot('root-tablet', ShotSize.tablet, root);
  _shot('root-phone', ShotSize.phone, root);
  _shot('settings-phone', ShotSize.phone, (app) => app.tapText('Settings'));

  for (final (name, size) in [
    ('phone', ShotSize.phone),
    ('tablet', ShotSize.tablet),
    ('desktop', ShotSize.desktop),
  ]) {
    _shot('dictionary-$name', size, (app) => app.tapText('Dictionary'));
  }
  _shot('occurrences-phone', ShotSize.phone, (app) async {
    await app.tapWord(amana);
    await app.tapText('Reveal all');
    await app.tester.ensureVisible(find.text('537× in the Quran'));
    await settle(app.tester);
    await app.tapText('537× in the Quran');
    await settle(app.tester, frames: 40);
  });
}

void _shot(
  String name,
  ShotSize size,
  Future<void> Function(AppDriver app) act, {
  void Function(ShotEnv env)? prepare,
}) {
  shotTest(name, (tester) async {
    final app = await AppDriver.start(tester, size, prepare: prepare);
    await act(app);
    await snap(tester, 'app/$name');
    await app.finish();
  });
}
