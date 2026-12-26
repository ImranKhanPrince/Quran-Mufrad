import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/features/word/word_controller.dart';
import 'package:mufradat/features/word/word_panel.dart';
import 'package:mufradat/features/word/word_sheet.dart';
import 'package:mufradat/ui/shell/shell.dart';
import 'package:mufradat/ui/theme/theme.dart';

import '../support/shots.dart';

/// The word panel in every state: in the sheet on a phone, and as the side
/// pane of each larger window.
void main() {
  const amana = WordLoc(2, 3, 2); // يُؤْمِنُونَ: root and family known
  const yuqin = WordLoc(2, 4, 12); // يُوقِنُونَ: not collected, root met before
  const alladhina = WordLoc(2, 3, 1); // no root, no family
  const razaqna = WordLoc(2, 3, 7); // three pieces
  const muttaqin = WordLoc(2, 2, 7); // three pieces, no root note
  const min = WordLoc(2, 4, 8);
  const kitab = WordLoc(2, 2, 2); // remembered
  const letters = WordLoc(2, 1, 1);

  for (final dark in [false, true]) {
    final brightness = dark ? Brightness.dark : Brightness.light;
    final suffix = dark ? '-dark' : '';

    _shot('phone-guess$suffix', ShotSize.phone, amana, brightness: brightness, act: _rootAndFamily);
    _shot('phone-hidden$suffix', ShotSize.phone, yuqin, brightness: brightness);
    _shot(
      'phone-full$suffix',
      ShotSize.phone,
      amana,
      brightness: brightness,
      act: (t, w) => w.revealAll(),
      after: _dragUp,
    );
    _shot('tablet-hidden$suffix', ShotSize.tablet, yuqin, brightness: brightness, fewWords: true);
    _shot('desktop-revealed$suffix', ShotSize.desktop, amana, brightness: brightness, act: _all);
    _shot(
      'landscape-guess$suffix',
      ShotSize.tabletLandscape,
      amana,
      brightness: brightness,
      act: _rootAndFamily,
    );
    _shot(
      'desktop-editing$suffix',
      ShotSize.desktop,
      amana,
      brightness: brightness,
      act: _all,
      after: (t) => _tap(t, find.bySemanticsLabel(RegExp('^Root note'))),
    );
  }

  _shot(
    'phone-end',
    ShotSize.phone,
    amana,
    act: _all,
    after: (t) async {
      await _dragUp(t);
      await t.drag(find.byType(WordPanel), const Offset(0, -900));
      await settle(t);
    },
  );
  _shot('phone-particle', ShotSize.phone, min, act: _all);
  _shot('phone-no-root', ShotSize.phone, alladhina, act: _all);
  _shot('phone-three', ShotSize.phone, razaqna, act: _all, after: _dragUp);
  _shot('phone-remembered', ShotSize.phone, kitab);
  _shot('phone-letters', ShotSize.phone, letters);
  _shot(
    'phone-large-text',
    ShotSize.phone,
    amana,
    act: _rootAndFamily,
    textScale: 1.3,
    after: _dragUp,
  );
  _shot(
    'phone-large-text-end',
    ShotSize.phone,
    amana,
    act: _all,
    textScale: 1.3,
    after: (t) async {
      await _dragUp(t);
      await t.drag(find.byType(WordPanel), const Offset(0, -900));
      await settle(t);
    },
  );
  _shot(
    'phone-editing',
    ShotSize.phone,
    amana,
    act: _all,
    after: (t) async {
      await _tap(t, find.bySemanticsLabel(RegExp('^Root note')));
      t.view.viewInsets = FakeViewPadding(bottom: 320 * t.view.devicePixelRatio);
      await settle(t);
    },
  );
  _shot(
    'phone-short-window',
    ShotSize.phone,
    amana,
    act: _rootAndFamily,
    window: const Size(390, 420),
  );

  _shot('phone-five', ShotSize.phone, const WordLoc(15, 22, 8), act: _all, after: _dragUp);
  _shot('phone-undo', ShotSize.phone, yuqin, after: (t) => _tap(t, find.text('Collect word')));
  _shot('phone-remove', ShotSize.phone, amana, after: (t) => _tap(t, find.text('Collected')));
  _shot('narrow-tablet', ShotSize.phone, amana, act: _rootAndFamily, window: const Size(700, 844));

  _shot('tablet-revealed', ShotSize.tablet, amana, act: _all);
  _shot('tablet-three', ShotSize.tablet, razaqna, act: _all);
  _shot('tablet-three-root', ShotSize.tablet, muttaqin, act: _all);
  _shot('tablet-uncollected', ShotSize.tablet, yuqin, act: _all);
  _shot('tablet-remembered', ShotSize.tablet, kitab);
  _shot(
    'tablet-family-open',
    ShotSize.tablet,
    amana,
    act: _all,
    after: (t) => _tap(t, find.textContaining('to cause')),
  );
  _shot('tablet-large-text', ShotSize.tablet, amana, act: _rootAndFamily, textScale: 1.3);
  _shot('tablet-empty', ShotSize.tablet, null);
  _shot('landscape-three', ShotSize.tabletLandscape, muttaqin, act: _all);
  _shot('landscape-particle', ShotSize.tabletLandscape, min, act: _all);
  _shot('desktop-three', ShotSize.desktop, razaqna, act: _all);
  _shot('desktop-letters', ShotSize.desktop, letters);

  // Verbs without a dictionary form, next to an ordinary verb and a noun, as
  // they open from the Library.
  const byForm = {
    'yadharu': WordLoc(2, 234, 4), // يَذَرُونَ: the perfect is not in use
    'hati': WordLoc(2, 111, 14), // هَاتُوا۟: only a command
    'taala': WordLoc(3, 61, 11), // تَعَالَوْا۟: only a command
    'nusiba': WordLoc(88, 19, 4), // نُصِبَتْ: passive perfect and a command
    'verb': WordLoc(2, 3, 8), // يُنفِقُونَ
    'noun': WordLoc(2, 7, 11), // عَذَابٌ
    'once': WordLoc(2, 19, 2),
    'pause': WordLoc(59, 2, 12), // ٱلْحَشْرِ ۚ
    'small-seen': WordLoc(2, 245, 14), // وَيَبْصُۜطُ
    'long': WordLoc(15, 22, 8), // فَأَسْقَيْنَـٰكُمُوهُ
  };
  for (final MapEntry(key: name, value: loc) in byForm.entries) {
    _shot('form-$name-phone', ShotSize.phone, loc, origin: WordOrigin.library, after: _dragUp);
    _shot('form-$name-phone-end', ShotSize.phone, loc, origin: WordOrigin.library, after: _toEnd);
    _shot('form-$name-desktop', ShotSize.desktop, loc, origin: WordOrigin.library);
  }
  _shot(
    'form-once-dark',
    ShotSize.phone,
    byForm['once'],
    brightness: Brightness.dark,
    origin: WordOrigin.library,
    after: _dragUp,
  );
  _shot(
    'form-long-large-text',
    ShotSize.phone,
    byForm['long'],
    textScale: 1.3,
    origin: WordOrigin.library,
    after: _dragUp,
  );
  _shot('form-yadharu-landscape', ShotSize.tabletLandscape, byForm['yadharu'], origin: WordOrigin.library);

  // The same panel in the Madinah font, the app's default. The windows of a
  // phone are so high that the whole panel shows.
  const inMadinah = {
    'noun': WordLoc(2, 7, 11), // عَذَابٌ
    'six-forms': WordLoc(2, 257, 5), // يُخْرِجُهُم
    'long': WordLoc(2, 137, 15), // فَسَيَكْفِيكَهُمُ
    'three': razaqna,
    'outside': WordLoc(2, 260, 15), // لِّيَطْمَئِنَّ, of the verbs outside the ten families
    'five-forms': amana,
    'letters': letters,
  };
  for (final MapEntry(key: word, value: loc) in inMadinah.entries) {
    for (final brightness in Brightness.values) {
      for (final (at, size, window, textScale) in [
        ('360', ShotSize.phone, const Size(360, 1240), 1.0),
        ('360-large', ShotSize.phone, const Size(360, 1500), 1.3),
        ('448', ShotSize.phone, const Size(448, 1240), 1.0),
        ('tablet', ShotSize.tablet, null, 1.0),
        ('landscape', ShotSize.tabletLandscape, null, 1.0),
        ('desktop', ShotSize.desktop, const Size(1440, 1100), 1.0),
        ('desktop-large', ShotSize.desktop, const Size(1440, 1400), 1.3),
      ]) {
        _shot(
          'madinah-$word-$at-${brightness.name}',
          size,
          loc,
          font: ArabicFont.madinah,
          brightness: brightness,
          window: window,
          textScale: textScale,
          act: _all,
          after: size == ShotSize.phone ? (t) => _grow(t, window!) : null,
        );
      }
    }
  }
  _shot('madinah-phone', ShotSize.phone, amana, font: ArabicFont.madinah, act: _all);
  _shot(
    'madinah-undo',
    ShotSize.phone,
    yuqin,
    font: ArabicFont.madinah,
    after: (t) => _tap(t, find.text('Collect word')),
  );

  _shot(
    'forgotten-flag',
    ShotSize.phone,
    const WordLoc(2, 6, 3),
    after: (t) => _tap(t, find.bySemanticsLabel('Root known')),
  );
}

void _rootAndFamily(WidgetTester tester, WordController words) => words
  ..reveal(Flag.root)
  ..reveal(Flag.family);

void _all(WidgetTester tester, WordController words) => words.revealAll();

Future<void> _dragUp(WidgetTester tester) async {
  await tester.dragFrom(const Offset(195, 384), const Offset(0, -600));
  await settle(tester);
}

/// Pulls the sheet up in a window of [size].
Future<void> _grow(WidgetTester tester, Size size) async {
  await tester.dragFrom(Offset(size.width / 2, size.height * 0.5), Offset(0, -size.height));
  await settle(tester);
}

Future<void> _toEnd(WidgetTester tester) async {
  await _dragUp(tester);
  await tester.drag(find.byType(WordPanel), const Offset(0, -900));
  await settle(tester);
}

Future<void> _tap(WidgetTester tester, FinderBase<Element> finder) async {
  await tester.tap(finder.first);
  await settle(tester);
}

/// Opens [loc] in the panel as it sits in a window of [size], does [act] on
/// the controller, then [after] on the screen, and saves `word-[name].png`.
void _shot(
  String name,
  ShotSize size,
  WordLoc? loc, {
  Brightness brightness = Brightness.light,
  bool fewWords = false,
  double textScale = 1,
  Size? window,
  WordOrigin origin = WordOrigin.reader,
  ArabicFont font = ArabicFont.amiri,
  void Function(WidgetTester tester, WordController words)? act,
  Future<void> Function(WidgetTester tester)? after,
}) {
  shotTest(name, (tester) async {
    final env = await ShotEnv.load(tester, font: font);
    if (fewWords) {
      for (final entry in env.store.entries.skip(4).toList()) {
        env.store.remove(entry.lemma);
      }
    }
    final words = WordController(repo: env.repo, store: env.store);
    addTearDown(words.dispose);
    final phone = size == ShotSize.phone;
    if (phone) {
      final insets = FakeViewPadding(top: 32 * size.pixelRatio, bottom: 20 * size.pixelRatio);
      tester.view.padding = insets;
      tester.view.viewPadding = insets;
    }
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpShot(
      tester,
      AppFrame(
        repo: env.repo,
        store: env.store,
        brightness: brightness,
        child: phone
            ? WordSheet(controller: words)
            : _Pane(
                size: size,
                child: WordPanel(controller: words),
              ),
      ),
      size,
    );
    if (window != null) {
      tester.view.physicalSize = window * size.pixelRatio;
      await settle(tester);
    }
    if (loc != null) {
      late final Word word;
      await tester.runAsync(() async => word = await env.repo.wordAt(loc));
      words.open(word, origin: origin);
      await settle(tester);
      act?.call(tester, words);
      await settle(tester);
    }
    if (after != null) await after(tester);
    expect(tester.takeException(), isNull);
    await snap(tester, 'word-$name');
    words.close();
    await tester.pump(const Duration(seconds: 7)); // an undo bar runs a timer
    await settle(tester);
  });
}

/// The pane at the right edge of its window, with the line on its left.
class _Pane extends StatelessWidget {
  const _Pane({required this.size, required this.child});

  final ShotSize size;
  final Widget child;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerRight,
    child: Container(
      width: WindowClass.forWidth(size.size.width).wordPaneWidth,
      padding: const EdgeInsets.only(left: 1),
      color: AppColors.of(context).divider,
      child: child,
    ),
  );
}
