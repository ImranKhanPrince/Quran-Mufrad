import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/features/reader/reader_screen.dart';
import 'package:mufradat/ui/ayah/ayah.dart';
import 'package:mufradat/ui/shell/shell.dart';
import 'package:mufradat/ui/theme/theme.dart';

import '../support/shots.dart';

/// The Read tab in every state of the mockups, reached by taps, with the
/// app's navigation around it so that the pictures can be laid over the
/// mockups in docs/design one to one.
void main() {
  const amana = WordLoc(2, 3, 2); // يُؤْمِنُونَ
  const yuqin = WordLoc(2, 4, 12); // يُوقِنُونَ
  const muttaqin = WordLoc(2, 2, 7); // لِّلْمُتَّقِينَ
  const min = WordLoc(2, 4, 8); // مِن
  const rayb = WordLoc(2, 2, 4); // رَيْبَ, with a pause sign

  // Amiri: open tanween at 2:19 (words 2, 6, 7 and 8), and the small meem of
  // tanween that turns into m, before a ba (word 18).
  for (final size in [ShotSize.phone, ShotSize.desktop]) {
    for (final dark in [false, true]) {
      for (final gloss in [false, true]) {
        _shot(
          'reader-tanween-${size.name}${gloss ? '-gloss' : ''}${dark ? '-dark' : ''}',
          size,
          dark: dark,
          at: (2, 19),
          prepare: (env) async => env.store.updateSettings((s) => s.copyWith(showGloss: gloss)),
          act: (t, env) async {
            if (size == ShotSize.phone && !gloss) return;
            await _tapWord(t, const WordLoc(2, 19, 6));
            await _tapText(t, 'Reveal all');
          },
        );
      }
    }
  }

  // ------------------------------------------------------------------- phone

  for (final dark in [false, true]) {
    final suffix = dark ? '-dark' : '';
    _shot(
      'reader-phone${dark ? '-sheet-dark' : ''}',
      ShotSize.phone,
      dark: dark,
      act: (t, env) async {
        await _tapWord(t, amana);
        await _tapText(t, 'Tap to reveal');
        await _tapText(t, 'Tap to reveal');
      },
    );
    _shot('reader-phone-dense$suffix', ShotSize.phone, dark: dark, prepare: _dense);
    _shot(
      'reader-tablet$suffix',
      ShotSize.tablet,
      dark: dark,
      prepare: _few,
      act: (t, env) async {
        if (dark) env.store.updateSettings((s) => s.copyWith(collectOnTap: false));
        await _tapWord(t, yuqin);
      },
    );
    _shot(
      'reader-desktop$suffix',
      ShotSize.desktop,
      dark: dark,
      act: (t, env) async {
        await _tapWord(t, amana);
        await _tapText(t, 'Reveal all');
      },
    );
    _shot(
      'reader-surahs-tablet$suffix',
      ShotSize.tablet,
      dark: dark,
      act: (t, env) async {
        await _tapText(t, 'Al-Baqarah');
      },
    );
    _shot('reader-basmala$suffix', ShotSize.phone, dark: dark, at: (2, 1));
  }
  _shot('reader-phone-dark', ShotSize.phone, dark: true, prepare: _gloss);
  _shot(
    'reader-phone-collect',
    ShotSize.phone,
    prepare: _few,
    at: (2, 3),
    act: (t, env) async {
      await _tapWord(t, yuqin);
    },
  );
  _shot(
    'reader-phone-particle',
    ShotSize.phone,
    at: (2, 3),
    act: (t, env) async {
      await _tapWord(t, min);
      UndoBar.hide(t.element(find.byType(ReaderScreen)));
      await _tapText(t, 'Reveal all');
    },
  );
  _shot(
    'reader-phone-sheet-full',
    ShotSize.phone,
    act: (t, env) async {
      await _tapWord(t, amana);
      await _tapText(t, 'Reveal all');
      await t.dragFrom(const Offset(195, 384), const Offset(0, -600));
      await settle(t);
    },
  );
  _shot(
    'reader-phone-pause',
    ShotSize.phone,
    act: (t, env) async {
      await _tapWord(t, rayb);
      UndoBar.hide(t.element(find.byType(ReaderScreen)));
      await settle(t);
    },
  );
  _shot(
    'reader-phone-2-7',
    ShotSize.phone,
    at: (2, 7),
    act: (t, env) async {
      await _holdWord(t, const WordLoc(2, 7, 12));
    },
  );
  _shot(
    'reader-phone-largest',
    ShotSize.phone,
    prepare: (env) async {
      env.store.updateSettings((s) => s.copyWith(arabicScale: 1.6, showGloss: true));
    },
  );
  _shot(
    'reader-phone-smallest',
    ShotSize.phone,
    prepare: (env) async {
      await _dense(env);
      env.store.updateSettings((s) => s.copyWith(arabicScale: 0.8));
    },
  );
  _shot('surahs-phone', ShotSize.phone, at: (2, 3), act: (t, env) => _tapText(t, 'Al-Baqarah'));
  _shot(
    'reader-surahs-search',
    ShotSize.phone,
    at: (2, 3),
    act: (t, env) async {
      await _tapText(t, 'Al-Baqarah');
      await t.enterText(find.byType(TextField), '2:255');
      await settle(t);
    },
  );
  _shot(
    'reader-surahs-none',
    ShotSize.phone,
    at: (2, 3),
    act: (t, env) async {
      await _tapText(t, 'Al-Baqarah');
      await t.enterText(find.byType(TextField), 'zebra');
      await settle(t);
    },
  );
  _shot(
    'reader-scrolled',
    ShotSize.phone,
    act: (t, env) async {
      await t.drag(find.byType(ReaderScreen), const Offset(0, -150));
      await settle(t);
    },
  );
  _shot('reader-end', ShotSize.phone, at: (2, 286));
  _shot(
    'reader-large-text',
    ShotSize.phone,
    textScale: 1.3,
    prepare: _gloss,
    act: (t, env) async {
      await _tapWord(t, amana);
    },
  );

  // ------------------------------------------------------------------ larger

  _shot(
    'reader-tablet-landscape',
    ShotSize.tabletLandscape,
    act: (t, env) async {
      await _tapWord(t, muttaqin);
      await _tapText(t, 'Reveal all');
    },
  );
  _shot(
    'reader-tablet-landscape-dark',
    ShotSize.tabletLandscape,
    dark: true,
    act: (t, env) async {
      await _tapWord(t, amana);
    },
  );
  _shot('reader-tablet-empty', ShotSize.tablet, prepare: _few);
  _shot(
    'reader-desktop-gloss',
    ShotSize.desktop,
    prepare: _gloss,
    act: (t, env) async {
      await _tapWord(t, amana);
    },
  );
  _shot(
    'reader-narrow-tablet',
    ShotSize.tablet,
    window: const Size(700, 1000),
    act: (t, env) async {
      await _tapWord(t, amana);
    },
  );

  // From 1280 the list of surahs is a pane only where the text keeps 600;
  // on wide monitors the text stays one block.
  for (final (width, height) in [
    (1280.0, 800.0),
    (1347.0, 800.0),
    (1348.0, 800.0),
    (1920.0, 1080.0),
  ]) {
    _shot(
      'reader-${width.round()}',
      ShotSize.desktop,
      window: Size(width, height),
      act: (t, env) async {
        await _tapWord(t, yuqin);
      },
    );
  }
  _shot(
    'reader-1920-dark',
    ShotSize.desktop,
    window: const Size(1920, 1080),
    dark: true,
    prepare: _gloss,
  );
  _shot(
    'reader-1280-surahs',
    ShotSize.desktop,
    window: const Size(1280, 800),
    act: (t, env) => _tapText(t, 'Al-Baqarah'),
  );

  // A phone on its side, turned either way: the system buttons or the camera
  // are at the right or at the left.
  for (final dark in [false, true]) {
    for (final (name, insets) in const [
      ('right', EdgeInsets.fromLTRB(0, 24, 48, 0)),
      ('left', EdgeInsets.fromLTRB(48, 24, 0, 0)),
    ]) {
      _shot(
        'reader-sideways-$name${dark ? '-dark' : ''}',
        ShotSize.tabletLandscape,
        window: const Size(844, 390),
        insets: insets,
        dark: dark,
        act: (t, env) => _tapWord(t, muttaqin),
      );
    }
  }

  // A visit from a list of places: the way back is in the bar.
  for (final (name, size, dark, window) in const [
    ('phone', ShotSize.phone, false, null),
    ('phone-dark', ShotSize.phone, true, null),
    ('360', ShotSize.phone, false, Size(360, 740)),
    ('320', ShotSize.phone, false, Size(320, 640)),
    ('tablet', ShotSize.tablet, false, null),
    ('desktop', ShotSize.desktop, false, null),
  ]) {
    _shot(
      'reader-visit-$name',
      size,
      dark: dark,
      window: window,
      prepare: (env) async {
        await env.repo.surah(63);
      },
      act: (t, env) async {
        AppNav.of(t.element(find.byType(ReaderScreen))).openInReader(const WordLoc(63, 3, 3));
        await settle(t);
      },
    );
  }

  // The same reader in the Madinah font.
  for (final dark in [false, true]) {
    final suffix = dark ? '-dark' : '';
    for (final (width, height) in [(360.0, 740.0), (448.0, 997.0)]) {
      final window = Size(width, height);
      final name = 'reader-madinah-${width.round()}';
      _shot(
        '$name$suffix',
        ShotSize.phone,
        font: ArabicFont.madinah,
        window: window,
        dark: dark,
        prepare: _dense,
      );
      _shot(
        '$name-collect$suffix',
        ShotSize.phone,
        font: ArabicFont.madinah,
        window: window,
        dark: dark,
        at: (2, 3),
        prepare: _few,
        // Collected without opening: the bar is over the text.
        act: (t, env) => _holdWord(t, const WordLoc(2, 3, 4)),
      );
      _shot(
        '$name-gloss$suffix',
        ShotSize.phone,
        font: ArabicFont.madinah,
        window: window,
        dark: dark,
        prepare: _gloss,
      );
      _shot(
        '$name-basmala$suffix',
        ShotSize.phone,
        font: ArabicFont.madinah,
        window: window,
        dark: dark,
        at: (2, 1),
      );
      _shot(
        '$name-largest$suffix',
        ShotSize.phone,
        font: ArabicFont.madinah,
        window: window,
        dark: dark,
        prepare: (env) async {
          await _dense(env);
          env.store.updateSettings((s) => s.copyWith(arabicScale: 1.6, showGloss: true));
        },
      );
    }
    for (final size in [ShotSize.tablet, ShotSize.desktop]) {
      _shot(
        'reader-madinah-${size.name}$suffix',
        size,
        font: ArabicFont.madinah,
        dark: dark,
        act: (t, env) async {
          await _tapWord(t, amana);
          await _tapText(t, 'Reveal all');
        },
      );
    }
  }
}

// -------------------------------------------------------------------- states

Future<void> _gloss(ShotEnv env) async =>
    env.store.updateSettings((s) => s.copyWith(showGloss: true));

/// Fewer than five words, so that the panel still explains the marks.
Future<void> _few(ShotEnv env) async {
  const keep = ['آمَنَ', 'أَنفَقَ'];
  for (final entry in env.store.entries) {
    final metRoot = env.repo.rootOf(entry.lemma)?.letters == 'يقن';
    if (!metRoot && !keep.contains(entry.lemma.text)) env.store.remove(entry.lemma);
  }
}

/// Nearly every word marked, as in the mockup.
Future<void> _dense(ShotEnv env) async {
  final store = env.store;
  void set(int ayah, int word, String flags) {
    final lemma = env.repo.lemmaOf(env.repo.surahIfLoaded(2)!.ayah(ayah).words[word - 1])!;
    store.collect(lemma);
    if (flags == '-') {
      store.setRemembered(lemma, true);
      return;
    }
    if (store.markOf(lemma).remembered) store.setRemembered(lemma, false);
    store
      ..setFlag(lemma, Flag.root, flags.contains('r'))
      ..setFlag(lemma, Flag.family, flags.contains('f'))
      ..setFlag(lemma, Flag.meaning, flags.contains('m'));
  }

  set(2, 1, '-');
  set(2, 3, '-');
  set(2, 4, 'r');
  set(2, 5, '-');
  set(2, 6, 'rm');
  set(3, 3, '');
  set(3, 5, '-');
  set(3, 6, 'm');
  set(3, 7, 'rm');
  set(4, 3, '-');
  set(4, 4, '');
}

// ------------------------------------------------------------------- driving

/// The middle of a word on screen.
Offset _centreOf(WidgetTester tester, WordLoc loc) {
  final view = find.byWidgetPredicate((w) => w is AyahLineView && w.line.contains(loc));
  final line = tester.widget<AyahLineView>(view).line;
  return tester.getTopLeft(view) + Offset(line.cellOf(loc)!.centre, line.baseline - 8);
}

Future<void> _tapWord(WidgetTester tester, WordLoc loc) async {
  await tester.tapAt(_centreOf(tester, loc));
  await settle(tester);
}

Future<void> _holdWord(WidgetTester tester, WordLoc loc) async {
  await tester.longPressAt(_centreOf(tester, loc));
  await settle(tester);
}

Future<void> _tapText(WidgetTester tester, String text) async {
  await tester.tap(find.text(text).first);
  await settle(tester);
}

/// Opens the reader in a window of [size] at [at], does [act] on it, and
/// saves `[name].png`.
void _shot(
  String name,
  ShotSize size, {
  bool dark = false,
  (int, int) at = (2, 2),
  double textScale = 1,
  ArabicFont font = ArabicFont.amiri,
  Size? window,
  EdgeInsets? insets,
  Future<void> Function(ShotEnv env)? prepare,
  Future<void> Function(WidgetTester tester, ShotEnv env)? act,
}) {
  shotTest(name, (tester) async {
    final env = await ShotEnv.load(tester, font: font);
    await tester.runAsync(() async => prepare?.call(env));
    env.store.updateSettings((s) => s.copyWith(lastSurah: at.$1, lastAyah: at.$2));
    if (size == ShotSize.phone) {
      final insets = FakeViewPadding(top: 32 * size.pixelRatio, bottom: 20 * size.pixelRatio);
      tester.view.padding = insets;
      tester.view.viewPadding = insets;
    }
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    if (insets != null) {
      tester.view.padding = tester.view.viewPadding = FakeViewPadding(
        left: insets.left * size.pixelRatio,
        top: insets.top * size.pixelRatio,
        right: insets.right * size.pixelRatio,
        bottom: insets.bottom * size.pixelRatio,
      );
    }
    await pumpShot(tester, _App(env: env, dark: dark), size);
    if (window != null) {
      tester.view.physicalSize = window * size.pixelRatio;
      await settle(tester);
    }
    await act?.call(tester, env);
    await snap(tester, name);
    await tester.pump(const Duration(seconds: 7)); // an undo bar runs a timer
    await settle(tester);
  });
}

/// The app's shell with the real reader and empty other tabs.
class _App extends StatefulWidget {
  const _App({required this.env, required this.dark});

  final ShotEnv env;
  final bool dark;

  @override
  State<_App> createState() => _AppState();
}

class _AppState extends State<_App> {
  final ShellController _shell = ShellController(
    rootPage: (_, _, _, {required overPage}) => const SizedBox(),
    occurrencesPage: (_) => const SizedBox(),
  );

  @override
  void dispose() {
    _shell.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppData(
    repo: widget.env.repo,
    store: widget.env.store,
    child: AppNavScope(
      nav: _shell,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        navigatorKey: _shell.rootNavigatorKey,
        theme: AppThemes.of(widget.dark ? Brightness.dark : Brightness.light),
        builder: (context, child) => clampTextScale(child!),
        home: AppShell(
          controller: _shell,
          screenOf: (tab) => tab == AppTab.read ? const ReaderScreen() : const SizedBox(),
        ),
      ),
    ),
  );
}
