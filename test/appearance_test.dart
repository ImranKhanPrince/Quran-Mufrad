import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/app.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/features/reader/reader_text.dart';
import 'package:mufradat/features/settings/appearance_section.dart';
import 'package:mufradat/features/settings/licences_page.dart';
import 'package:mufradat/ui/ayah/ayah.dart';
import 'package:mufradat/ui/shell/shell.dart';
import 'package:mufradat/ui/widgets/widgets.dart';

import 'support/font_bundle.dart';
import 'support/shots.dart';

const _failed = 'That font could not be loaded.';

/// Settings, Appearance: the row "Arabic font" and the sample; and what the
/// licences page says about the two fonts.
void main() {
  late FontBundle bundle;
  late QuranRepo repo;
  late UserStore store;

  /// Data whose Madinah files wait for the bundle, and a store set to [font].
  Future<void> load(WidgetTester tester, ArabicFont font, {bool ready = false}) async {
    await tester.runAsync(() async {
      await loadAppFonts();
      bundle = FontBundle();
      if (ready) bundle.release();
      repo = await QuranRepo.load(bundle: bundle, firstSurah: 2);
      if (ready) await repo.script(ArabicFont.madinah);
      store = await UserStore.open(repo: repo, storage: MemoryStorage(), autosave: false);
    });
    store.updateSettings((s) => s.copyWith(arabicFont: font, lastSurah: 2, lastAyah: 60));
  }

  Future<void> pumpSection(WidgetTester tester) => pumpShot(
    tester,
    AppFrame(
      repo: repo,
      store: store,
      child: const SingleChildScrollView(child: AppearanceSection()),
    ),
    ShotSize.phone,
  );

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text));
    await tester.pump();
    await tester.tap(find.text(text));
    await settle(tester);
  }

  final control = find.byType(SegmentedControl<ArabicFont>);
  ArabicFont selected(WidgetTester tester) =>
      tester.widget<SegmentedControl<ArabicFont>>(control).value;

  /// The font and the words of the sample line.
  (String?, String) sample(WidgetTester tester) {
    final spans = <TextSpan>[];
    for (final text in tester.widgetList<Text>(find.byType(Text))) {
      if (text.textDirection != TextDirection.rtl) continue;
      text.textSpan!.visitChildren((span) {
        if (span is TextSpan && span.text != null) spans.add(span);
        return true;
      });
    }
    final fonts = {for (final span in spans) span.style?.fontFamily}..remove(null);
    return (fonts.single, spans.map((s) => s.text).join());
  }

  testWidgets('the sample is the start of 2:2, code point for code point', (tester) async {
    await load(tester, ArabicFont.amiri, ready: true);
    final words = repo.surahIfLoaded(2)!.ayah(2).words;
    for (final (i, word) in sampleWords.indexed) {
      expect(word.loc, words[i].loc);
      for (final font in ArabicFont.values) {
        final script = repo.scriptIfLoaded(font)!;
        expect(script.plainTextOf(word), script.plainTextOf(words[i]));
      }
    }
    store.dispose();
  });

  testWidgets('a choice switches at once, and the sample with it', (tester) async {
    await load(tester, ArabicFont.madinah, ready: true);
    await pumpSection(tester);
    String words(ArabicFont font) =>
        sampleWords.map((w) => repo.scriptIfLoaded(font)!.plainTextOf(w).text).join(' ');
    expect(
      tester.getTopLeft(find.text('Arabic font')).dy,
      inExclusiveRange(
        tester.getTopLeft(find.text('Theme')).dy,
        tester.getTopLeft(find.text('Arabic size')).dy,
      ),
    );
    expect(selected(tester), ArabicFont.madinah);
    expect(sample(tester), ('KFGQPC Hafs', words(ArabicFont.madinah)));
    await tester.tap(find.text('Amiri'));
    await tester.pump();
    expect(selected(tester), ArabicFont.amiri);
    expect(store.settings.value.arabicFont, ArabicFont.amiri);
    expect(sample(tester), ('Amiri Quran', words(ArabicFont.amiri)));
    await tester.tap(find.text('Madinah'));
    await tester.pump();
    expect(sample(tester), ('KFGQPC Hafs', words(ArabicFont.madinah)));
    expect(find.text(_failed), findsNothing);
    await tester.pumpWidget(const SizedBox());
    store.dispose();
  });

  testWidgets('a font that cannot be loaded is told until one can', (tester) async {
    await load(tester, ArabicFont.amiri);
    await pumpSection(tester);
    await tap(tester, 'Madinah');
    // On its way: chosen, but the old font is still on screen.
    expect(selected(tester), ArabicFont.madinah);
    expect(sample(tester).$1, 'Amiri Quran');
    expect(find.text(_failed), findsNothing);

    final handle = tester.ensureSemantics();
    bundle.release(broken: true);
    await settle(tester);
    expect(selected(tester), ArabicFont.amiri);
    expect(sample(tester).$1, 'Amiri Quran');
    expect(
      tester.getSemantics(find.text(_failed)),
      isSemantics(label: _failed, isLiveRegion: true),
    );
    expect(
      tester.getTopLeft(find.text(_failed)).dy,
      inExclusiveRange(
        tester.getBottomLeft(control).dy,
        tester.getTopLeft(find.text('Arabic size')).dy,
      ),
    );

    // Again, in vain.
    await tap(tester, 'Madinah');
    expect(selected(tester), ArabicFont.amiri);
    expect(find.text(_failed), findsOneWidget);

    // Another setting has nothing to do with it.
    store.updateSettings((s) => s.copyWith(arabicScale: 1.2));
    await tester.pump();
    expect(find.text(_failed), findsOneWidget);

    bundle.release();
    await tap(tester, 'Madinah');
    await settle(tester, frames: 40);
    expect(selected(tester), ArabicFont.madinah);
    expect(sample(tester).$1, 'KFGQPC Hafs');
    expect(find.text(_failed), findsNothing);
    handle.dispose();
    await tester.pumpWidget(const SizedBox());
    store.dispose();
  });

  testWidgets('choosing back while a font loads is no failure', (tester) async {
    await load(tester, ArabicFont.amiri);
    await pumpSection(tester);
    await tap(tester, 'Madinah');
    await tap(tester, 'Amiri');
    bundle.release(broken: true);
    await settle(tester);
    expect(selected(tester), ArabicFont.amiri);
    expect(find.text(_failed), findsNothing);
    await tester.pumpWidget(const SizedBox());
    store.dispose();
  });

  testWidgets('a font missing at the start is told, and can be tried again', (tester) async {
    await load(tester, ArabicFont.madinah);
    await pumpSection(tester);
    expect(selected(tester), ArabicFont.amiri, reason: 'what is on screen');
    expect(find.text(_failed), findsOneWidget);
    bundle.release();
    await tap(tester, 'Madinah');
    await settle(tester, frames: 40);
    expect(selected(tester), ArabicFont.madinah);
    expect(sample(tester).$1, 'KFGQPC Hafs');
    expect(store.settings.value.arabicFont, ArabicFont.madinah);
    expect(find.text(_failed), findsNothing);
    await tester.pumpWidget(const SizedBox());
    store.dispose();
  });

  testWidgets('by keyboard, and for screen readers', (tester) async {
    await load(tester, ArabicFont.madinah, ready: true);
    await pumpSection(tester);
    final handle = tester.ensureSemantics();
    void expectSelected(String on, String off) {
      for (final (label, isSelected) in [(on, true), (off, false)]) {
        expect(
          tester.getSemantics(find.text(label)),
          isSemantics(
            label: label,
            isButton: true,
            isInMutuallyExclusiveGroup: true,
            hasSelectedState: true,
            isSelected: isSelected,
          ),
        );
      }
    }

    expectSelected('Madinah', 'Amiri');
    // Theme has three stops, then come Madinah and Amiri.
    for (var i = 0; i < 5; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expectSelected('Amiri', 'Madinah');
    expect(store.settings.value.arabicFont, ArabicFont.amiri);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shift);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shift);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expectSelected('Madinah', 'Amiri');
    handle.dispose();
    await tester.pumpWidget(const SizedBox());
    store.dispose();
  });

  testWidgets('the reading place is kept when the font is changed in Settings', (tester) async {
    await load(tester, ArabicFont.madinah, ready: true);
    await pumpShot(tester, MufradatApp(repo: repo, store: store), ShotSize.phone);
    int topAyah() {
      final top = tester.getTopLeft(find.byType(ReaderText)).dy;
      final lines = [
        for (final e in find.byType(AyahLineView).evaluate())
          (
            (e.widget as AyahLineView).line.cells.first.word.loc.ayah,
            tester.getTopLeft(find.byWidget(e.widget)).dy,
          ),
      ]..sort((a, b) => a.$2.compareTo(b.$2));
      return lines.firstWhere((line) => line.$2 >= top).$1;
    }

    Set<ArabicFont> shown() => {
      for (final view in tester.widgetList<AyahLineView>(find.byType(AyahLineView)))
        for (final cell in view.line.cells) cell.text.font,
    };

    await tester.drag(find.byType(ReaderText), const Offset(0, -900));
    await settle(tester);
    final ayah = topAyah();
    expect(ayah, greaterThan(60));
    for (final (label, font) in [('Amiri', ArabicFont.amiri), ('Madinah', ArabicFont.madinah)]) {
      await tap(tester, 'Settings');
      await tap(tester, label);
      await tap(tester, 'Read');
      expect(shown(), {font});
      expect(topAyah(), ayah);
      expect(store.settings.value.lastAyah, ayah);
    }
    await tester.pumpWidget(const SizedBox());
    store.dispose();
  });

  testWidgets('the licences page names both fonts, and has the whole licence', (tester) async {
    rootBundle.clear();
    addTearDown(rootBundle.clear);
    await load(tester, ArabicFont.madinah, ready: true);
    late String licence;
    await tester.runAsync(() async {
      licence = await rootBundle.loadString('assets/licenses/KFGQPC-Hafs.txt');
    });
    await pumpShot(
      tester,
      AppFrame(repo: repo, store: store, child: const LicencesPage()),
      ShotSize.phone,
    );
    // High enough that the list builds all of it.
    tester.view.physicalSize = const Size(390, 9000) * 2;
    await settle(tester);
    expect(find.text('KFGQPC Uthmanic Script HAFS'), findsOneWidget);
    expect(find.textContaining('QPC Hafs text'), findsOneWidget);
    expect(find.textContaining('surah names are always in this font'), findsOneWidget);
    expect(find.textContaining('All Arabic text'), findsNothing);
    final onPage = tester.widgetList<Text>(find.byType(Text)).map((t) => t.data).join(' ');
    // Its lines are not broken by hand, so each stays a line of its own.
    expect(find.text('ISBN: 978-603-8010-15-0, Accession No. 1430/7278'), findsOneWidget);
    expect(onPage, contains(licence.replaceAll(RegExp(r'\s+'), ' ').trim()));
    await tester.pumpWidget(const SizedBox());
    store.dispose();
  });
}
