import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/ui/ayah/ayah.dart';
import 'package:mufradat/ui/shell/shell.dart';
import 'package:mufradat/ui/theme/theme.dart';

import '../support/shots.dart';

/// Quran lines at every size, laid out where the reader mockups have them.
void main() {
  final scenes = <String, _Scene>{
    'ayah-phone': const _Scene(selected: WordLoc(2, 3, 2)),
    'ayah-phone-dark': const _Scene(brightness: Brightness.dark, gloss: true),
    'ayah-phone-gloss-selected': const _Scene(
      gloss: true,
      selected: WordLoc(2, 3, 2),
      guessing: true,
    ),
    'ayah-phone-gloss-selected-two-lines': const _Scene(gloss: true, selected: WordLoc(2, 2, 7)),
    'ayah-phone-dense': const _Scene(dense: true),
    'ayah-phone-dense-dark': const _Scene(dense: true, brightness: Brightness.dark),
    'ayah-phone-smallest': const _Scene(scale: 0.8, dense: true),
    'ayah-phone-smallest-gloss': const _Scene(scale: 0.8, gloss: true, dense: true),
    'ayah-phone-largest': const _Scene(scale: 1.6, gloss: true),
    'ayah-phone-largest-2-7': const _Scene(scale: 1.6, gloss: true, ayahs: [7], dense: true),
    'ayah-phone-pause': const _Scene(selected: WordLoc(2, 2, 4)),
    'ayah-phone-2-7': const _Scene(ayahs: [7, 282], dense: true),
    'ayah-phone-2-7-selected': const _Scene(ayahs: [7, 282], selected: WordLoc(2, 7, 12)),
    'ayah-phone-2-7-gloss-dark': const _Scene(
      ayahs: [7],
      gloss: true,
      dense: true,
      selected: WordLoc(2, 7, 12),
      brightness: Brightness.dark,
    ),
    'ayah-phone-2-61': const _Scene(ayahs: [61], selected: WordLoc(2, 61, 30), dense: true),
    'ayah-phone-2-61-dark': const _Scene(
      ayahs: [61],
      selected: WordLoc(2, 61, 32),
      brightness: Brightness.dark,
    ),
    'ayah-phone-2-282': const _Scene(ayahs: [282], dense: true),
    'ayah-phone-text-130': const _Scene(gloss: true, textScale: 1.3),
    'ayah-tablet': const _Scene(size: ShotSize.tablet, selected: WordLoc(2, 4, 12)),
    'ayah-tablet-gloss': const _Scene(size: ShotSize.tablet, gloss: true, ayahs: [2, 3, 4, 7]),
    'ayah-landscape': const _Scene(size: ShotSize.tabletLandscape, selected: WordLoc(2, 2, 7)),
    'ayah-landscape-2-61': const _Scene(
      size: ShotSize.tabletLandscape,
      ayahs: [61],
      gloss: true,
      dense: true,
    ),
    'ayah-desktop': const _Scene(size: ShotSize.desktop, selected: WordLoc(2, 3, 2)),
    'ayah-desktop-dark': const _Scene(
      size: ShotSize.desktop,
      selected: WordLoc(2, 3, 2),
      brightness: Brightness.dark,
    ),
    'ayah-desktop-2-282': const _Scene(size: ShotSize.desktop, ayahs: [282], dense: true),
  };
  for (final MapEntry(key: name, value: scene) in scenes.entries) {
    shotTest(name, (tester) async {
      final env = await ShotEnv.load(tester);
      if (scene.dense) _makeDense(env);
      env.store.updateSettings((s) => s.copyWith(arabicScale: scene.scale, showGloss: scene.gloss));
      await _pump(tester, env, scene, _Reader(scene));
      await snap(tester, name);
    });
  }

  for (final (name, size, brightness, ayah, word, whole) in [
    ('ayah-flashcard-phone', ShotSize.phone, Brightness.light, 3, 2, true),
    ('ayah-flashcard-phone-dark', ShotSize.phone, Brightness.dark, 3, 2, true),
    ('ayah-flashcard-tablet', ShotSize.tablet, Brightness.light, 3, 2, true),
    ('ayah-flashcard-desktop', ShotSize.desktop, Brightness.light, 61, 32, true),
    ('ayah-flashcard-deep', ShotSize.phone, Brightness.light, 7, 12, true),
    ('ayah-flashcard-long', ShotSize.phone, Brightness.light, 282, 10, false),
  ]) {
    shotTest(name, (tester) async {
      final env = await ShotEnv.load(tester);
      final scene = _Scene(size: size, brightness: brightness);
      await _pump(tester, env, scene, _Card(ayah, word, whole: whole));
      await snap(tester, name);
    });
  }

  shotTest('ayah-states: focus, hover, pressed', (tester) async {
    final env = await ShotEnv.load(tester);
    const scene = _Scene(selected: WordLoc(2, 3, 3), focused: WordLoc(2, 3, 2));
    await _pump(tester, env, scene, const _Reader(scene));
    Offset at(int word) {
      final line = tester.widget<AyahLineView>(_lineWith(WordLoc(2, 3, word))).line;
      final cell = line.cellOf(WordLoc(2, 3, word))!;
      return tester.getTopLeft(_lineWith(WordLoc(2, 3, word))) +
          Offset(cell.centre, line.height / 2);
    }

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: at(4));
    final finger = await tester.startGesture(at(7));
    await tester.pump(const Duration(milliseconds: 150));
    await snap(tester, 'ayah-states');
    await finger.cancel();
    await mouse.removePointer();
  });

  shotTest('ayah-motion: a mark halfway', (tester) async {
    final env = await ShotEnv.load(tester);
    const scene = _Scene();
    await _pump(tester, env, scene, const _Reader(scene));
    Lemma at(int ayah, int word) =>
        env.repo.lemmaOf(env.repo.surahIfLoaded(2)!.ayah(ayah).words[word - 1])!;
    env.store
      ..collect(at(3, 1))
      ..setFlag(at(3, 2), Flag.meaning, true)
      ..setRemembered(at(3, 8), true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    await snap(tester, 'ayah-motion');
  });

  for (final brightness in Brightness.values) {
    final name = 'ayah-gloss-fade${brightness == Brightness.dark ? '-dark' : ''}';
    shotTest('$name: glosses on their way out', (tester) async {
      final env = await ShotEnv.load(tester);
      env.store.updateSettings((s) => s.copyWith(showGloss: true));
      final guessing = ValueNotifier(false);
      addTearDown(guessing.dispose);
      await _pump(
        tester,
        env,
        _Scene(gloss: true, brightness: brightness),
        ValueListenableBuilder(
          valueListenable: guessing,
          builder: (context, guessing, _) => Padding(
            padding: const EdgeInsets.fromLTRB(20, 60, 20, 0),
            child: AyahBlock(
              ayah: env.repo.surahIfLoaded(2)!.ayah(3),
              metrics: AyahMetrics.readerOf(context, env.store.settings.value),
              selected: const WordLoc(2, 3, 2),
              hidesGloss: (word) => guessing && word.loc.word == 2,
            ),
          ),
        ),
      );
      guessing.value = true;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      await snap(tester, name);
    });
  }
}

Finder _lineWith(WordLoc loc) =>
    find.byWidgetPredicate((w) => w is AyahLineView && w.line.contains(loc));

@immutable
class _Scene {
  const _Scene({
    this.size = ShotSize.phone,
    this.brightness = Brightness.light,
    this.ayahs = const [2, 3, 4, 5],
    this.selected,
    this.focused,
    this.gloss = false,
    this.guessing = false,
    this.dense = false,
    this.scale = 1,
    this.textScale = 1,
  });

  final ShotSize size;
  final Brightness brightness;
  final List<int> ayahs;
  final WordLoc? selected;
  final WordLoc? focused;
  final bool gloss;
  final bool guessing;
  final bool dense;
  final double scale;
  final double textScale;
}

Future<void> _pump(WidgetTester tester, ShotEnv env, _Scene scene, Widget child) => pumpShot(
  tester,
  MediaQuery(
    data: MediaQueryData(
      size: scene.size.size,
      devicePixelRatio: scene.size.pixelRatio,
      textScaler: TextScaler.linear(scene.textScale),
    ),
    child: AppFrame(repo: env.repo, store: env.store, brightness: scene.brightness, child: child),
  ),
  scene.size,
);

/// Gives nearly every word a mark, so that all kinds stand under all shapes.
void _makeDense(ShotEnv env) {
  final repo = env.repo;
  for (final number in [2, 3, 4, 5, 7, 61, 282]) {
    for (final word in repo.surahIfLoaded(2)!.ayah(number).words) {
      final lemma = repo.lemmaOf(word);
      if (lemma == null || env.store.entryOf(lemma) != null || lemma.id % 7 == 0) continue;
      env.store.collect(lemma);
      env.store.setFlag(lemma, Flag.root, lemma.id.isEven);
      env.store.setFlag(lemma, Flag.family, lemma.id % 3 == 0);
      env.store.setFlag(lemma, Flag.meaning, lemma.id % 5 < 3);
      if (lemma.id % 4 == 0) env.store.setRemembered(lemma, true);
    }
  }
}

/// The reader's column, with the paddings of spec 7.1.
class _Reader extends StatelessWidget {
  const _Reader(this.scene);

  final _Scene scene;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final scope = AppScope.of(context);
    final window = WindowClass.of(context);
    final gutter = window.readerGutter;
    final hanging = window.index >= WindowClass.mediumWide.index;
    final numberWidth = hanging ? 48.0 : 0.0;
    final left = window.hasRail ? 72.0 + (window.hasListPane ? 272 : 0) : 0.0;
    final column = scene.size.size.width - left - window.wordPaneWidth;
    final (first, top, bottom) = switch (window) {
      WindowClass.compact => (84.0, 16.0, 22.0),
      WindowClass.expanded => (62.0, 20.0, 28.0),
      WindowClass.mediumWide => (60.0, 18.0, 26.0),
      _ => (60.0, 18.0, 26.0),
    };
    final layouts = AyahLayouts(
      metrics: AyahMetrics.readerOf(context, scope.store.settings.value),
      width: column - 2 * gutter - numberWidth,
      deepWords: scope.repo.deepWords,
    );
    final surah = scope.repo.surahIfLoaded(2)!;
    final wide = scene.size.size.width >= 1000;
    return Align(
      alignment: Alignment.topLeft,
      child: Padding(
        padding: EdgeInsets.only(left: left),
        child: SizedBox(
          width: column,
          child: ListView(
            padding: EdgeInsets.fromLTRB(gutter, first, gutter, 40),
            children: [
              for (final (i, number) in scene.ayahs.indexed) ...[
                if (i > 0) Container(height: 1, color: c.divider),
                SizedBox(height: top),
                if (!hanging)
                  SizedBox(
                    height: 18,
                    child: Text('2:$number', style: AppType.gloss.weight(500).on(c.t3)),
                  ),
                for (final line in layouts.of(surah.ayah(number)).lines)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (hanging)
                        SizedBox(
                          width: numberWidth,
                          child: line.index > 0
                              ? null
                              : Padding(
                                  padding: EdgeInsets.only(top: line.baseline - 14),
                                  child: Text(
                                    '2:$number',
                                    style: AppType.action.on(c.t3).copyWith(height: 16 / 14),
                                  ),
                                ),
                        ),
                      AyahLineView(
                        line,
                        selected: scene.selected,
                        focused: scene.focused,
                        hidesGloss: (word) =>
                            scene.guessing &&
                            word.lemmaId ==
                                surah
                                    .ayah(scene.selected!.ayah)
                                    .words[scene.selected!.word - 1]
                                    .lemmaId,
                        onTap: (_) {},
                        onLongPress: (_) {},
                      ),
                    ],
                  ),
                Padding(
                  padding: EdgeInsets.only(top: 6, bottom: bottom, left: numberWidth),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 560),
                      child: Text(
                        surah.ayah(number).translation,
                        style: (wide ? AppType.translationWide : AppType.translation).on(c.t2),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// The question side of a flashcard, placed as in the mockups.
class _Card extends StatelessWidget {
  const _Card(this.ayah, this.word, {required this.whole});

  final int ayah;
  final int word;
  final bool whole;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final scope = AppScope.of(context);
    final phone = WindowClass.of(context).isCompact;
    final block = AyahBlock(
      ayah: scope.repo.surahIfLoaded(2)!.ayah(ayah),
      metrics: AyahMetrics.flashcardOf(context, scope.store.settings.value),
      selected: WordLoc(2, ayah, word),
      maxLines: whole ? null : 3,
    );
    return Padding(
      padding: phone
          ? const EdgeInsets.fromLTRB(20, 92, 20, 0)
          : const EdgeInsets.fromLTRB(72 + 48, 200, 48, 0),
      child: Column(
        crossAxisAlignment: phone ? CrossAxisAlignment.start : CrossAxisAlignment.center,
        children: [
          Text('Al-Baqarah 2:$ayah', style: AppType.gloss.weight(500).on(c.t3)),
          SizedBox(height: phone ? 0 : 2),
          ConstrainedBox(constraints: const BoxConstraints(maxWidth: 880), child: block),
        ],
      ),
    );
  }
}
