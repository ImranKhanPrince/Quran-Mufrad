import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/features/library/library_screen.dart';
import 'package:mufradat/features/library/root_page.dart';
import 'package:mufradat/features/library/word_host.dart';
import 'package:mufradat/ui/shell/shell.dart';
import 'package:mufradat/ui/widgets/widgets.dart';

import '../support/shots.dart';

/// The fourteen words of the mockups, newest first: dictionary key, root,
/// family, meaning, remembered.
const _mockWords = [
  ('آمَنَ|أمن', true, true, false, false, WordLoc(2, 3, 2)),
  ('أَنفَقَ|نفق', false, false, true, false, WordLoc(2, 3, 8)),
  ('مُتَّقي|وقي', true, false, false, false, null),
  ('كِتاب|كتب', true, false, true, true, null),
  ('يَقِين|يقن', true, false, true, false, null),
  ('إِيمان|أمن', true, false, true, false, null),
  ('أَنْعَمَ|نعم', true, false, true, false, null),
  ('مَغْضُوب|غضب', true, true, true, false, null),
  ('ضالّ|ضلل', false, true, true, false, null),
  ('أَمِين|أمن', true, false, true, false, null),
  ('صِراط|صرط', true, false, true, true, null),
  ('مُؤْمِن|أمن', true, true, true, true, null),
  ('عَبَدَ|عبد', true, true, true, true, null),
  ('رَبّ|ربب', true, false, true, true, null),
];

/// A store in the state the mockups show.
Future<UserStore> _mockStore(WidgetTester tester, QuranRepo repo) async {
  late UserStore store;
  var now = shotNow.subtract(const Duration(days: 1));
  await tester.runAsync(() async {
    store = await UserStore.open(
      repo: repo,
      storage: MemoryStorage(),
      clock: () => now,
      autosave: false,
    );
  });
  for (final (key, root, family, meaning, remembered, at) in _mockWords.reversed) {
    final lemma = repo.lemmaByKey(key)!;
    now = now.add(const Duration(minutes: 1));
    store
      ..collect(lemma, at: at)
      ..setFlag(lemma, Flag.root, root)
      ..setFlag(lemma, Flag.family, family)
      ..setFlag(lemma, Flag.meaning, meaning);
    if (remembered) store.setRemembered(lemma, true);
  }
  store
    ..setNote(repo.lemmaByKey('آمَنَ|أمن')!, 'safety → to give trust → to believe')
    ..setRootNote(repo.rootByLetters('أمن')!, 'safety, security, being free from fear');
  return store;
}

/// [window] takes the place of the size of [size]; [words] collects that many
/// more.
void _shot(
  String name,
  ShotSize size,
  Widget Function(QuranRepo repo) page, {
  bool dark = false,
  bool empty = false,
  double textScale = 1,
  Size? window,
  int words = 0,
  ArabicFont font = ArabicFont.amiri,
  Future<void> Function(WidgetTester tester)? act,
}) {
  shotTest(name, (tester) async {
    final env = await ShotEnv.load(tester, empty: true, font: font);
    final store = empty ? env.store : await _mockStore(tester, env.repo);
    store.updateSettings((s) => s.copyWith(arabicFont: font));
    // More words, for counts of two and three digits.
    for (final lemma in env.repo.lemmas.where((l) => l.hasFamily).take(words)) {
      store.collect(lemma);
    }
    final phone = size == ShotSize.phone;
    if (phone) {
      // The status bar of the mockups.
      tester.view.padding = FakeViewPadding(top: 32 * size.pixelRatio);
    }
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpShot(
      tester,
      AppFrame(
        repo: env.repo,
        store: store,
        nav: RecordingAppNav(tab: AppTab.library),
        brightness: dark ? Brightness.dark : Brightness.light,
        // The rail's place, so that the shots line up with the mockups.
        child: Padding(
          padding: EdgeInsets.only(left: phone ? 0 : WindowClass.railWidth),
          child: page(env.repo),
        ),
      ),
      size,
    );
    if (window != null) {
      tester.view.physicalSize = window * size.pixelRatio;
      await settle(tester);
    }
    await act?.call(tester);
    await settle(tester);
    await snap(tester, name);
    expect(tester.takeException(), isNull);
    // Lets an undo bar run out.
    await tester.pump(const Duration(seconds: 7));
    await tester.pump(const Duration(seconds: 1));
  });
}

Future<void> Function(WidgetTester) _tap(Finder Function() finder) => (tester) async {
  await tester.tap(finder());
  await settle(tester);
};

void main() {
  Widget library(QuranRepo _) => const LibraryScreen();
  Widget root(QuranRepo repo) => RootPage(root: repo.rootByLetters('أمن')!, back: 'Roots');
  final roots = _tap(() => find.text('Roots'));
  final spends = _tap(() => find.text('he spent'));
  final believed = _tap(() => find.text('believed'));

  // The cross of the pane, the empty Library and a search by another meaning.
  for (final dark in [false, true]) {
    final suffix = dark ? '-dark' : '';
    _shot('close-library-tablet$suffix', ShotSize.tablet, library, act: spends, dark: dark);
    _shot(
      'close-library-landscape$suffix',
      ShotSize.tabletLandscape,
      library,
      act: spends,
      dark: dark,
    );
    _shot('close-root-tablet$suffix', ShotSize.tablet, root, act: believed, dark: dark);
    _shot('close-root-desktop$suffix', ShotSize.desktop, root, act: believed, dark: dark);
    for (final width in [360.0, 448.0]) {
      _shot(
        'library-empty-${width.toInt()}$suffix',
        ShotSize.phone,
        library,
        window: Size(width, 800),
        empty: true,
        dark: dark,
      );
    }
    _shot('library-empty-tablet$suffix', ShotSize.tablet, library, empty: true, dark: dark);
    _shot('library-empty-desktop$suffix', ShotSize.desktop, library, empty: true, dark: dark);
    _shot(
      'library-search-spend$suffix',
      ShotSize.phone,
      library,
      window: const Size(448, 900),
      dark: dark,
      act: (tester) async {
        await tester.enterText(find.byType(TextField), 'spend');
        await settle(tester);
      },
    );
  }
  _shot(
    'library-empty-large-text',
    ShotSize.phone,
    library,
    window: const Size(360, 800),
    empty: true,
    textScale: 1.3,
  );
  _shot('close-root-large-text', ShotSize.tablet, root, act: believed, textScale: 1.3);
  _shot(
    'close-root-low',
    ShotSize.phone,
    root,
    window: const Size(800, 360),
    act: (tester) async {
      final row = find.byType(LemmaColumn).first;
      await tester.ensureVisible(row);
      await settle(tester);
      await tester.tap(row);
      await settle(tester);
    },
  );
  _shot(
    'close-root-hover',
    ShotSize.tabletLandscape,
    root,
    act: (tester) async {
      await believed(tester);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(
        tester.getCenter(find.byWidgetPredicate((w) => w is AppIcon && w.icon == AppIcons.cross)),
      );
      await tester.pump(const Duration(seconds: 1));
    },
  );

  _shot('library-phone', ShotSize.phone, library);
  _shot('library-phone-dark', ShotSize.phone, library, dark: true);
  _shot('library-phone-sheet', ShotSize.phone, library, act: _tap(() => find.text('faith')));
  _shot('library-phone-large-text', ShotSize.phone, library, textScale: 1.3);
  _shot('library-phone-empty', ShotSize.phone, library, empty: true);
  _shot(
    'library-phone-no-match',
    ShotSize.phone,
    library,
    act: (tester) async {
      await tester.enterText(find.byType(TextField), 'zebra');
      await settle(tester);
    },
  );
  _shot('library-tablet', ShotSize.tablet, library);
  _shot('library-tablet-pane', ShotSize.tablet, library, act: spends);
  _shot('library-landscape-pane', ShotSize.tabletLandscape, library, act: spends);
  _shot('library-desktop', ShotSize.desktop, library, act: spends);
  _shot('library-desktop-dark', ShotSize.desktop, library, act: spends, dark: true);
  _shot('library-desktop-empty', ShotSize.desktop, library, empty: true);
  _shot(
    'library-desktop-filtered',
    ShotSize.desktop,
    library,
    act: (tester) async {
      await tester.tap(find.text('Learning'));
      await settle(tester);
      await tester.tap(find.text('Family'));
      await settle(tester);
    },
  );
  _shot('roots-phone', ShotSize.phone, library, act: roots);
  _shot('roots-phone-empty', ShotSize.phone, library, act: roots, empty: true);
  _shot('roots-desktop', ShotSize.desktop, library, act: roots);

  _shot('root-phone', ShotSize.phone, root);
  _shot('root-phone-dark', ShotSize.phone, root, dark: true);
  _shot('root-phone-sheet', ShotSize.phone, root, act: _tap(() => find.text('to be felt secure')));
  _shot('root-phone-large-text', ShotSize.phone, root, textScale: 1.3);
  _shot(
    'root-phone-collected',
    ShotSize.phone,
    root,
    act: _tap(() => find.bySemanticsLabel(RegExp('^Collect أَمِنَ'))),
  );
  _shot('root-phone-no-note', ShotSize.phone, (r) => RootPage(root: r.rootByLetters('غضب')!));
  _shot(
    'root-phone-unknown',
    ShotSize.phone,
    (r) => RootPage(root: r.rootByLetters('أمن')!, from: r.lemmaByKey('أَمِنَ|أمن')),
    empty: true,
  );
  _shot('root-phone-four-letters', ShotSize.phone, (r) => RootPage(root: r.rootByLetters('زلزل')!));
  _shot('root-tablet', ShotSize.tablet, root);
  _shot('root-tablet-dark', ShotSize.tablet, root, dark: true);
  _shot(
    'root-tablet-editing',
    ShotSize.tablet,
    root,
    act: _tap(() => find.bySemanticsLabel(RegExp('^Root note'))),
  );
  _shot('root-tablet-pane', ShotSize.tablet, root, act: _tap(() => find.text('believed')));
  _shot(
    'root-landscape-pane',
    ShotSize.tabletLandscape,
    root,
    act: _tap(() => find.text('believed')),
  );
  _shot('root-desktop', ShotSize.desktop, root);
  _shot('root-desktop-pane', ShotSize.desktop, root, act: _tap(() => find.text('believed')));

  // The same screens in Madinah.
  for (final dark in [false, true]) {
    for (final (window, size, width) in [
      ('360', ShotSize.phone, 360.0),
      ('448', ShotSize.phone, 448.0),
      ('tablet', ShotSize.tablet, null),
      ('desktop', ShotSize.desktop, null),
    ]) {
      for (final (name, page, act)
          in <(String, Widget Function(QuranRepo), Future<void> Function(WidgetTester)?)>[
            ('library', library, width == null ? spends : null),
            ('library-roots', library, roots),
            ('root', root, null),
            ('root-tall-and-deep', (r) => RootPage(root: r.rootByLetters('حيي')!), null),
            ('root-wide-words', (r) => RootPage(root: r.rootByLetters('ضعف')!), null),
            ('root-outside', (r) => RootPage(root: r.rootByLetters('وسوس')!), null),
            if (width == null)
              ('root-pane', root, believed)
            else ...[
              (
                'root-collected',
                root,
                _tap(() => find.bySemanticsLabel(RegExp('^Collect أَمِنَ'))),
              ),
            ],
          ]) {
        _shot(
          'madinah-$name-$window${dark ? '-dark' : ''}',
          size,
          page,
          window: width == null ? null : Size(width, 900),
          dark: dark,
          font: ArabicFont.madinah,
          act: act,
        );
      }
    }
  }
  _shot(
    'madinah-library-large-text',
    ShotSize.phone,
    library,
    window: const Size(360, 800),
    textScale: 1.3,
    font: ArabicFont.madinah,
  );
  // The title beside a wide pane and on the narrowest phone.
  for (final (window, act) in [(const Size(760, 900), spends), (const Size(320, 640), null)]) {
    _shot(
      'library-title-${window.width.toInt()}-large-text',
      window.width < 600 ? ShotSize.phone : ShotSize.tablet,
      library,
      window: window,
      textScale: 1.3,
      act: act,
    );
  }

  // Counts of two and three digits.
  for (final width in [360.0, 390.0]) {
    for (final words in [60, 200]) {
      _shot(
        'library-phone-${width.toInt()}-$words-words',
        ShotSize.phone,
        library,
        window: Size(width, 844),
        words: words,
        dark: words == 200,
      );
    }
  }
  _shot('library-landscape', ShotSize.tabletLandscape, library);
  _shot('library-desktop-1920', ShotSize.desktop, library, window: const Size(1920, 1000));
  _shot('roots-landscape', ShotSize.tabletLandscape, library, act: roots);

  RootPage page(QuranRepo repo, String letters) => RootPage(root: repo.rootByLetters(letters)!);
  // One verb in two entries: in two families (غني), and in one (صدد).
  for (final (name, letters) in [('two-families', 'غني'), ('twice', 'صدد')]) {
    _shot('root-phone-$name', ShotSize.phone, (r) => page(r, letters));
    _shot(
      'root-phone-360-$name-dark',
      ShotSize.phone,
      (r) => page(r, letters),
      window: const Size(360, 780),
      dark: true,
    );
    _shot('root-tablet-$name', ShotSize.tablet, (r) => page(r, letters));
  }
  for (final (name, letters) in [('amn', 'أمن'), ('four-letters', 'زلزل'), ('qwl', 'قول')]) {
    _shot(
      'root-phone-360-$name',
      ShotSize.phone,
      (r) => page(r, letters),
      window: const Size(360, 780),
      empty: true,
    );
  }
}
