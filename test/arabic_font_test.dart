import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/app.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/features/reader/reader_text.dart';
import 'package:mufradat/ui/ayah/ayah.dart';
import 'package:mufradat/ui/shell/shell.dart';
import 'package:mufradat/ui/theme/theme.dart';
import 'package:mufradat/ui/widgets/widgets.dart';

import 'support/shots.dart';

/// The setting "Arabic font": switching it while the app runs, and the widgets
/// that follow it.
void main() {
  group('switching', () {
    late _SlowBundle bundle;
    late QuranRepo repo;
    late UserStore store;

    /// The app at 2:60, in [font]; the files of the other font are held back
    /// until [_SlowBundle.release].
    Future<void> open(WidgetTester tester, ArabicFont font) async {
      await tester.runAsync(() async {
        await loadAppFonts();
        bundle = _SlowBundle();
        repo = await QuranRepo.load(bundle: bundle, firstSurah: 2);
        store = await UserStore.open(repo: repo, storage: MemoryStorage(), autosave: false);
        if (font == ArabicFont.madinah) {
          bundle.release();
          await repo.script(font);
        }
      });
      store.updateSettings((s) => s.copyWith(arabicFont: font, lastSurah: 2, lastAyah: 60));
      await pumpShot(tester, MufradatApp(repo: repo, store: store), ShotSize.phone);
    }

    void choose(ArabicFont font) => store.updateSettings((s) => s.copyWith(arabicFont: font));

    Set<ArabicFont> shown(WidgetTester tester) => {
      for (final view in tester.widgetList<AyahLineView>(find.byType(AyahLineView))) ...[
        for (final cell in view.line.cells) cell.text.font,
        ?view.line.ayahMark?.text.font,
      ],
    };

    /// The first line that can be seen, and where it stands.
    (WordLoc, double) firstLine(WidgetTester tester) {
      final top = tester.getTopLeft(find.byType(ReaderText)).dy;
      final lines = [
        for (final e in find.byType(AyahLineView).evaluate())
          (
            (e.widget as AyahLineView).line.cells.first.word.loc,
            tester.getTopLeft(find.byWidget(e.widget)).dy,
          ),
      ]..sort((a, b) => a.$2.compareTo(b.$2));
      return lines.firstWhere((line) => line.$2 >= top);
    }

    testWidgets('the old font stays until the new one is there; the place is kept', (tester) async {
      await open(tester, ArabicFont.amiri);
      await tester.drag(find.byType(ReaderText), const Offset(0, -330));
      await settle(tester);
      final before = firstLine(tester);
      expect(before.$1.ayah, greaterThanOrEqualTo(60));

      choose(ArabicFont.madinah);
      await settle(tester);
      expect(bundle.asked, isNotEmpty);
      expect(shown(tester), {ArabicFont.amiri});
      expect(firstLine(tester), before);

      bundle.release();
      for (var i = 0; i < 100 && repo.scriptIfLoaded(ArabicFont.madinah) == null; i++) {
        await settle(tester, frames: 1);
        // Never a frame with both.
        expect(shown(tester), hasLength(1));
      }
      await settle(tester);
      expect(shown(tester), {ArabicFont.madinah});
      expect(firstLine(tester).$1.ayah, before.$1.ayah);
      expect(store.settings.value.lastAyah, before.$1.ayah);

      // Back: the text for Amiri is always there.
      choose(ArabicFont.amiri);
      await tester.pump();
      expect(shown(tester), {ArabicFont.amiri});
      await settle(tester);
      expect(firstLine(tester).$1.ayah, before.$1.ayah);
      await tester.pumpWidget(const SizedBox());
      store.dispose();
    });

    testWidgets('a quick double switch ends on the last choice', (tester) async {
      await open(tester, ArabicFont.amiri);
      choose(ArabicFont.madinah);
      await tester.pump();
      choose(ArabicFont.amiri);
      await tester.pump();
      bundle.release();
      await settle(tester, frames: 30);
      expect(repo.scriptIfLoaded(ArabicFont.madinah), isNotNull);
      expect(shown(tester), {ArabicFont.amiri});
      expect(store.settings.value.arabicFont, ArabicFont.amiri);

      choose(ArabicFont.madinah);
      choose(ArabicFont.amiri);
      choose(ArabicFont.madinah);
      await tester.pump();
      expect(shown(tester), {ArabicFont.madinah});
      await tester.pumpWidget(const SizedBox());
      store.dispose();
    });

    testWidgets('a font that cannot be read is not chosen, and can be tried again', (tester) async {
      await open(tester, ArabicFont.amiri);
      choose(ArabicFont.madinah);
      bundle.release(broken: true);
      await settle(tester);
      expect(shown(tester), {ArabicFont.amiri});
      expect(store.settings.value.arabicFont, ArabicFont.amiri);

      bundle.release();
      choose(ArabicFont.madinah);
      await settle(tester, frames: 40);
      expect(shown(tester), {ArabicFont.madinah});
      expect(store.settings.value.arabicFont, ArabicFont.madinah);
      await tester.pumpWidget(const SizedBox());
      store.dispose();
    });

    testWidgets('the basmala changes with the lines below it', (tester) async {
      await open(tester, ArabicFont.madinah);
      store.updateSettings((s) => s.copyWith(lastAyah: 1));
      await pumpShot(tester, const SizedBox(), ShotSize.phone);
      await pumpShot(tester, MufradatApp(repo: repo, store: store), ShotSize.phone);
      final madinah = repo.scriptIfLoaded(ArabicFont.madinah)!;
      final box = tester.getRect(find.text(madinah.basmala.text));
      choose(ArabicFont.amiri);
      await tester.pump();
      expect(find.text(madinah.basmala.text), findsNothing);
      expect(tester.getRect(find.text(repo.uthmani.basmala.text)).height, box.height);
      await tester.pumpWidget(const SizedBox());
      store.dispose();
    });
  });

  group('interface Arabic', () {
    late ShotEnv env;
    late QuranScript madinah;

    Future<void> show(
      WidgetTester tester,
      Widget child, {
      ArabicFont font = ArabicFont.madinah,
    }) async {
      env = await ShotEnv.load(tester, font: font);
      await tester.runAsync(() async => madinah = await env.repo.script(ArabicFont.madinah));
      await pumpShot(
        tester,
        AppFrame(
          repo: env.repo,
          store: env.store,
          child: Center(child: child),
        ),
        ShotSize.phone,
      );
    }

    TextStyle styleOf(WidgetTester tester, Finder text) => tester.widget<Text>(text).style!;

    testWidgets('a dictionary word is spelled for the font and takes its size', (tester) async {
      await show(tester, const ArabicWord('آمَنَ', size: 32));
      final text = find.descendant(of: find.byType(ArabicWord), matching: find.byType(Text));
      expect(tester.widget<Text>(text).data, madinah.spell('آمَنَ').text);
      expect(styleOf(tester, text).fontFamily, 'KFGQPC Hafs');
      expect(styleOf(tester, text).fontSize, closeTo(32 * 1.12, 0.001));
      final box = tester.getSize(text);

      env.store.updateSettings((s) => s.copyWith(arabicFont: ArabicFont.amiri));
      await tester.pump();
      expect(tester.widget<Text>(text).data, 'آمَنَ');
      expect(styleOf(tester, text).fontFamily, 'Amiri Quran');
      expect(styleOf(tester, text).fontSize, 32);
      expect(tester.getSize(text).height, box.height);
      expect(box.height, 64);
    });

    testWidgets('box and baseline are the same in both fonts', (tester) async {
      await show(tester, const SizedBox());
      for (final script in [env.repo.uthmani, madinah]) {
        final text = script.spell('يُؤْمِنُونَ');
        final painter = TextPainter(
          text: text.span(100),
          strutStyle: text.strut(100),
          textDirection: TextDirection.rtl,
        )..layout();
        expect(painter.height, closeTo(200, 0.6), reason: script.font.name);
        expect(
          painter.computeDistanceToActualBaseline(TextBaseline.alphabetic),
          closeTo(ArabicText.baselineOf(100), 0.6),
          reason: script.font.name,
        );
        expect(text.width(100), painter.width);
        painter.dispose();
      }
    });

    testWidgets('roots and letters stay in Amiri', (tester) async {
      await show(tester, const ArabicText('أ م ن', size: 25));
      final text = find.text('أ م ن');
      expect(styleOf(tester, text).fontFamily, 'Amiri Quran');
      expect(styleOf(tester, text).fontSize, 25);
    });

    testWidgets('screen readers hear the usual spelling', (tester) async {
      final handle = tester.ensureSemantics();
      await show(tester, const ArabicWord('يَقِين', size: 32));
      expect(find.bySemanticsLabel('يَقِين'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('a word in a line of English keeps the line as high as it was', (tester) async {
      late BuildContext context;
      await show(
        tester,
        Builder(
          builder: (c) {
            context = c;
            return const SizedBox();
          },
        ),
      );
      final style = AppType.barAction;
      double height(TextSpan span) {
        final painter = TextPainter(text: span, textDirection: TextDirection.ltr)..layout();
        final height = painter.height;
        painter.dispose();
        return height;
      }

      final plain = height(TextSpan(text: 'Collected', style: style));
      for (final script in [env.repo.uthmani, madinah]) {
        final span = mixedSpan(
          context,
          'Collected',
          style,
          arabicSize: 17,
          word: script.spell('يُوقِنُونَ'),
        );
        expect(height(span), plain, reason: script.font.name);
        expect(
          span.children!.last,
          isA<TextSpan>()
              .having((s) => s.text, 'text', script.spell('يُوقِنُونَ').text)
              .having((s) => s.style!.fontFamily, 'family', script.font.family),
        );
      }
      // What the user typed is Amiri, whatever the font.
      final typed = mixedSpan(context, 'from أمن, safety', style, arabicSize: 17);
      expect((typed.children![1] as TextSpan).style!.fontFamily, 'Amiri Quran');
    });

    testWidgets('the undo bar shows a word in its own font', (tester) async {
      await show(tester, const Text('page'));
      UndoBar.show(
        tester.element(find.text('page')),
        'Collected',
        word: madinah.spell('يُوقِنُونَ'),
        onUndo: () {},
      );
      await settle(tester);
      final spans = <TextSpan>[];
      for (final rich in tester.widgetList<RichText>(find.byType(RichText))) {
        rich.text.visitChildren((span) {
          if (span is TextSpan && span.text != null) spans.add(span);
          return true;
        });
      }
      final word = spans.singleWhere((s) => s.text == madinah.spell('يُوقِنُونَ').text);
      expect(word.style!.fontFamily, 'KFGQPC Hafs');
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(seconds: 7));
      await settle(tester);
    });
  });
}

/// The app's assets; the files of the Madinah font wait for [release].
class _SlowBundle extends CachingAssetBundle {
  final List<String> asked = [];
  final Completer<void> _gate = Completer();
  bool _broken = false;

  void release({bool broken = false}) {
    _broken = broken;
    if (!_gate.isCompleted) _gate.complete();
  }

  @override
  Future<ByteData> load(String key) async {
    if (key.endsWith('madinah.json') || key.contains('UthmanicHafs')) {
      asked.add(key);
      await _gate.future;
      if (_broken) throw FlutterError('no $key');
    }
    return rootBundle.load(key);
  }
}
