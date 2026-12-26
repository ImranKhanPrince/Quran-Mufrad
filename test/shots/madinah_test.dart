import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/ui/ayah/ayah.dart';
import 'package:mufradat/ui/shell/shell.dart';
import 'package:mufradat/ui/theme/theme.dart';
import 'package:mufradat/ui/widgets/widgets.dart';

import '../support/shots.dart';

List<(int, int)> _ayahs(int surah, int first, int last) => [
  for (var ayah = first; ayah <= last; ayah++) (surah, ayah),
];

/// Passages with every kind of sign the Madinah text has.
final _passages = {
  // Where Amiri needs a taller line: a deep word, and pause signs.
  'high-and-deep': [(2, 142), (2, 61)],
  'fatiha-baqarah': [..._ayahs(1, 1, 7), ..._ayahs(2, 2, 5)],
  'kursi-hud-yusuf': [(2, 255), (11, 41), (12, 4), (12, 11)],
  'nur': [(24, 35)],
  'yasin': _ayahs(36, 1, 12),
  'rahman': _ayahs(55, 1, 13),
  'alaq-ikhlas': [..._ayahs(96, 1, 5), (96, 19), ..._ayahs(112, 1, 4)],
  // The line over the words of a sajdah, its sign, and the quarter of a hizb.
  'sajdah': [(22, 18), (13, 15), (7, 206), (22, 77), (41, 37), (2, 26)],
  'rare-signs': [
    ...[(2, 72), (2, 245), (7, 69), (18, 1), (21, 88), (36, 52), (37, 130), (41, 44)],
    ...[(52, 37), (69, 28), (75, 27), (76, 4), (83, 14), (10, 15), (28, 30)],
  ],
  // One, two and three digits in the ring.
  'ayah-marks': [(112, 4), (74, 21), (2, 100), (2, 147), (26, 208), (2, 286)],
};

/// The line engine and the interface words in the Madinah font.
void main() {
  for (final (width, ratio) in [(360.0, 3.0), (448.0, 3.0), (1440.0, 2.0)]) {
    for (final brightness in Brightness.values) {
      for (final MapEntry(key: passage, value: ayahs) in _passages.entries) {
        final name = 'madinah-$passage-${width.round()}-${brightness.name}';
        shotTest(name, (tester) async {
          // Marks and glosses in some of them, so that all kinds of lines occur.
          final gloss = passage == 'nur' || passage == 'yasin';
          final env = await ShotEnv.load(tester, font: ArabicFont.madinah);
          env.store.updateSettings((s) => s.copyWith(showGloss: gloss));
          await tester.runAsync(() async {
            for (final (surah, _) in ayahs) {
              await env.repo.surah(surah);
            }
          });
          _collectMost(env, ayahs);
          await _pump(tester, env, _Passage(ayahs), width, ratio, brightness);
          expect(tester.takeException(), isNull);
          await snap(tester, name);
        });
      }
    }
  }

  for (final brightness in Brightness.values) {
    final name = 'madinah-interface-${brightness.name}';
    shotTest(name, (tester) async {
      final env = await ShotEnv.load(tester, font: ArabicFont.madinah);
      await _pump(tester, env, const _Interface(), 448, 3, brightness);
      UndoBar.show(
        tester.element(find.byType(_Interface)),
        'Collected',
        word: env.repo.scriptIfLoaded(ArabicFont.madinah)!.spell('يُوقِنُونَ'),
        onUndo: () {},
      );
      await settle(tester);
      await snap(tester, name);
      await tester.pump(const Duration(seconds: 7));
      await settle(tester);
    });
  }
}

/// All kinds of marks, under all shapes of words.
void _collectMost(ShotEnv env, List<(int, int)> ayahs) {
  for (final (surah, ayah) in ayahs) {
    for (final word in env.repo.surahIfLoaded(surah)!.ayah(ayah).words) {
      final lemma = env.repo.lemmaOf(word);
      if (lemma == null || env.store.entryOf(lemma) != null || lemma.id % 7 == 0) continue;
      env.store
        ..collect(lemma)
        ..setFlag(lemma, Flag.root, lemma.id.isEven)
        ..setFlag(lemma, Flag.family, lemma.id % 3 == 0)
        ..setFlag(lemma, Flag.meaning, lemma.id % 5 < 3);
    }
  }
}

/// [child] on a page as high as it is.
Future<void> _pump(
  WidgetTester tester,
  ShotEnv env,
  Widget child,
  double width,
  double ratio,
  Brightness brightness,
) async {
  final page = GlobalKey();
  final app = AppFrame(
    repo: env.repo,
    store: env.store,
    brightness: brightness,
    child: SingleChildScrollView(
      child: KeyedSubtree(key: page, child: child),
    ),
  );
  await pumpShot(tester, app, ShotSize.phone);
  for (final height in [900.0, null]) {
    tester.view.devicePixelRatio = ratio;
    tester.view.physicalSize =
        Size(width, height ?? tester.getSize(find.byKey(page)).height) * ratio;
    await settle(tester, frames: 6);
  }
}

class _Passage extends StatelessWidget {
  const _Passage(this.ayahs);

  final List<(int, int)> ayahs;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final AppScope(:repo, :store, :script) = AppScope.of(context);
    final window = WindowClass.of(context);
    final gutter = window.readerGutter;
    final width = MediaQuery.sizeOf(context).width;
    final metrics = AyahMetrics.readerOf(context, store.settings.value);
    final layouts = AyahLayouts(
      metrics: metrics,
      width: (width > 1000 ? 760 : width) - 2 * gutter,
      script: script,
    );
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: gutter, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (surah, ayah) in ayahs) ...[
            if (ayah == 1 && surah != 1)
              SizedBox(
                width: layouts.width,
                child: Center(child: ArabicText.quran(script.basmala, size: metrics.q)),
              ),
            Text('$surah:$ayah', style: AppType.gloss.weight(500).on(c.t3)),
            for (final line in layouts.of(repo.surahIfLoaded(surah)!.ayah(ayah)).lines)
              AyahLineView(
                line,
                selected: WordLoc(surah, ayah, surah == 2 && ayah == 7 ? 6 : 2),
                onTap: (_) {},
                onLongPress: (_) {},
              ),
            Container(height: 1, width: layouts.width, color: c.divider),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}

/// Dictionary words, pieces and patterns, each beside the same word in Amiri,
/// and what stays in Amiri.
class _Interface extends StatelessWidget {
  const _Interface();

  static const _words = [
    'آمَنَ',
    'يَقِين',
    'رَحْمَـٰن',
    'سَمَآء',
    'مُؤْمِن',
    'قُرْءَان',
    'شَىْء',
    'هُدًى',
    'مَلَـٰٓئِكَة',
    'ٱسْتَعِينُ',
    'أَوْلِيَآء',
  ];
  static const _pieces = ['ٱلْ', 'لِّلْ', 'وا۟', 'ونَ', 'هُۥ', 'تُم', 'كُمْ', 'بِ', 'مُتَّقِينَ'];

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final AppScope(:repo, :script) = AppScope.of(context);
    Widget row(String word, double size) => Row(
      children: [
        Expanded(
          child: ColoredBox(
            color: c.sunken,
            child: Center(child: ArabicWord(word, size: size)),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: ColoredBox(
            color: c.sunken,
            child: Center(child: ArabicText(word, size: size)),
          ),
        ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        spacing: 6,
        children: [
          ArabicText.quran(script.basmala, size: 30),
          for (final word in _words) row(word, 26),
          for (var form = 1; form <= 10; form++) row(familyInfo(form)!.perfect, 23),
          for (final piece in _pieces) row(piece, 25),
          ArabicText('أ م ن', size: 26, color: c.t2),
          ArabicText(repo.meta(3).nameAr, size: 21),
          const SizedBox(height: 60),
        ],
      ),
    );
  }
}
