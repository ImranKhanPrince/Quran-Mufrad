/// Screenshot harness: renders real app widgets with real fonts and data at
/// phone, tablet and desktop sizes and writes PNGs to `test/shots/out/`.
///
/// ```dart
/// shotTest('reader on a phone', (tester) async {
///   final env = await ShotEnv.load(tester);
///   await pumpShot(tester, MufradatApp(repo: env.repo, store: env.store), ShotSize.phone);
///   await snap(tester, 'reader-phone');
/// });
/// ```
/// Run with `flutter test test/shots/` and open the PNGs.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';

/// The three sizes the app is designed for (logical pixels), plus tablet
/// landscape.
enum ShotSize {
  phone(Size(390, 844), 2.0),
  tablet(Size(834, 1194), 2.0),
  tabletLandscape(Size(1194, 834), 2.0),
  desktop(Size(1440, 900), 1.5);

  const ShotSize(this.size, this.pixelRatio);
  final Size size;
  final double pixelRatio;
}

/// The fixed "now" of every screenshot, so due counts and dates are stable.
final DateTime shotNow = DateTime(2026, 12, 26, 21, 30);

bool _fontsLoaded = false;
QuranRepo? _repo;

/// Loads every font the app declares (including Material icons) so text is
/// drawn with real glyphs instead of test boxes.
Future<void> loadAppFonts() async {
  if (_fontsLoaded) return;
  final manifest =
      jsonDecode(await rootBundle.loadString('FontManifest.json')) as List<dynamic>;
  for (final entry in manifest) {
    final family = (entry as Map<String, dynamic>)['family'] as String;
    final loader = FontLoader(family);
    for (final font in entry['fonts'] as List<dynamic>) {
      loader.addFont(rootBundle.load((font as Map<String, dynamic>)['asset'] as String));
    }
    await loader.load();
  }
  _fontsLoaded = true;
}

/// Real data and a store filled with a believable study history.
class ShotEnv {
  ShotEnv._(this.repo, this.store);

  final QuranRepo repo;
  final UserStore store;

  /// Loads fonts and data (once per test run) and builds a seeded store.
  /// Pass [empty] for a first-run store with nothing collected. The words of the
  /// Quran are in Amiri unless [font] says otherwise, whatever the app's
  /// default is; a font named here is loaded, so it is there in the first frame.
  ///
  /// The Quran data and the settings are in [language], English unless a test
  /// is about Bangla. The data is shared by the tests of a file, so this puts
  /// it back into English after a test that left it in Bangla. A test that
  /// changes the language while it runs waits for the data with `dataIn` of
  /// bangla.dart.
  static Future<ShotEnv> load(
    WidgetTester tester, {
    bool empty = false,
    ArabicFont font = ArabicFont.amiri,
    AppLanguage language = AppLanguage.en,
  }) async {
    late ShotEnv env;
    await tester.runAsync(() async {
      await loadAppFonts();
      final repo = _repo ??= await QuranRepo.load();
      await repo.setLanguage(language);
      // Surahs the screenshots open, loaded now so screens build at once.
      await repo.surah(1);
      await repo.surah(2);
      final store = await UserStore.open(
        repo: repo,
        storage: MemoryStorage(),
        clock: () => shotNow,
        autosave: false,
      );
      if (!empty) await _seed(repo, store);
      await repo.script(font);
      store.updateSettings((s) => s.copyWith(arabicFont: font, language: language));
      env = ShotEnv._(repo, store);
    });
    return env;
  }

  static Future<void> _seed(QuranRepo repo, UserStore store) async {
    Future<Lemma> at(int s, int a, int w) async =>
        repo.lemmaOf(await repo.wordAt(WordLoc(s, a, w)))!;
    Future<void> add(
      int s,
      int a,
      int w, {
      bool root = false,
      bool family = false,
      bool meaning = false,
      bool remembered = false,
      String note = '',
    }) async {
      final lemma = await at(s, a, w);
      final loc = WordLoc(s, a, w);
      store.collect(lemma, at: loc);
      if (root) store.setFlag(lemma, Flag.root, true);
      if (family) store.setFlag(lemma, Flag.family, true);
      if (meaning) store.setFlag(lemma, Flag.meaning, true);
      if (note.isNotEmpty) store.setNote(lemma, note);
      if (remembered) store.setRemembered(lemma, true);
    }

    // The state described in the design brief (2:2 – 2:5).
    await add(2, 3, 2,
        root: true, family: true, note: 'safety → to give trust → to believe'); // يُؤْمِنُونَ
    await add(2, 2, 2, remembered: true); // ٱلْكِتَـٰبُ
    await add(2, 3, 8, meaning: true); // يُنفِقُونَ
    await add(2, 2, 7, root: true); // لِّلْمُتَّقِينَ
    // A familiar root for the uncollected يُوقِنُونَ (2:4): another word of يقن.
    final yuqinun = await at(2, 4, 12);
    final sibling = repo
        .lemmasOfRoot(repo.rootOf(yuqinun)!)
        .firstWhere((l) => l.id != yuqinun.id);
    store.collect(sibling);
    store.setFlag(sibling, Flag.root, true);
    store.setFlag(sibling, Flag.meaning, true);

    // More history so lists and counts look lived-in.
    await add(2, 3, 4, root: true, family: true, meaning: true,
        note: 'to stand → to make stand → to establish'); // وَيُقِيمُونَ
    await add(2, 3, 5, root: true, meaning: true); // ٱلصَّلَوٰةَ
    await add(2, 3, 7, root: true); // رَزَقْنَـٰهُمْ
    await add(2, 4, 4, family: true, meaning: true); // أُنزِلَ
    await add(2, 5, 8, root: true, family: true); // ٱلْمُفْلِحُونَ's lemma stays for the list
    store.remove(await at(2, 5, 8)); // …but the brief wants it uncollected
    await add(2, 6, 3, root: true, family: true, meaning: true, remembered: true); // كَفَرُوا۟
    await add(2, 7, 1, meaning: true); // خَتَمَ
    await add(2, 7, 4, root: true, meaning: true, remembered: true); // قُلُوبِهِمْ
    await add(2, 7, 11, root: true); // غِشَـٰوَةٌ
    await add(2, 10, 3, root: true, family: false, meaning: true); // مَّرَضٌ
    await add(1, 2, 1, root: true, meaning: true, remembered: true); // ٱلْحَمْدُ
    await add(1, 5, 4, root: true, family: true, note: 'help → to seek help'); // نَسْتَعِينُ
    await add(1, 6, 3, root: true, family: true, meaning: true); // ٱلْمُسْتَقِيمَ

    store.setRootNote(repo.rootByLetters('أمن')!, 'safety, security, being free from fear');
    store.setRootNote(repo.rootByLetters('قوم')!, 'to stand, to rise');
    store.setRootNote(repo.rootByLetters('نفق')!, 'a tunnel with two openings; to pass through');
    store.updateSettings((s) => s.copyWith(lastSurah: 2, lastAyah: 2));

    // Spread the schedule: some reviewed and waiting, the rest due now.
    store.grade(await at(2, 3, 4), root: true, family: true, meaning: true);
    store.grade(await at(1, 6, 3), root: true, family: true, meaning: true);
    store.grade(await at(2, 3, 5), root: true, family: true, meaning: true);
  }
}

const _shotKey = ValueKey('shot-boundary');

/// Like `testWidgets`, but paints real shadows (tests normally replace them
/// with flat placeholders). Use this for every screenshot test.
void shotTest(String description, Future<void> Function(WidgetTester tester) body) {
  testWidgets(description, (tester) async {
    debugDisableShadows = false;
    try {
      await body(tester);
    } finally {
      debugDisableShadows = true;
    }
  });
}

/// Sizes the test window to [size] and pumps [app] until it settles.
Future<void> pumpShot(WidgetTester tester, Widget app, ShotSize size) async {
  tester.view.devicePixelRatio = size.pixelRatio;
  tester.view.physicalSize = size.size * size.pixelRatio;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(RepaintBoundary(key: _shotKey, child: app));
  await settle(tester);
}

/// Lets animations and async loads finish. Unlike `pumpAndSettle` this never
/// times out on an endless animation.
Future<void> settle(WidgetTester tester, {int frames = 12}) async {
  for (var i = 0; i < frames; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
    await tester.pump(const Duration(milliseconds: 60));
  }
}

/// Writes what is on screen to `test/shots/out/<name>.png`.
Future<void> snap(WidgetTester tester, String name) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(_shotKey));
  final ratio = tester.view.devicePixelRatio;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: ratio);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('test/shots/out/$name.png');
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(data!.buffer.asUint8List());
    image.dispose();
  });
}
