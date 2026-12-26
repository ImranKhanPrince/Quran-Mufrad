import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/app.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/main.dart';
import 'package:mufradat/ui/ayah/ayah.dart';

/// Starting the app (its own file: the data must not be in memory yet).
void main() {
  setUp(rootBundle.clear);

  testWidgets('the first frame of the reader has its text', (tester) async {
    final storage = MemoryStorage();
    late QuranRepo repo;
    late UserStore store;
    await tester.runAsync(() async {
      final before = await UserStore.open(
        repo: await QuranRepo.load(),
        storage: storage,
        autosave: false,
      );
      before.updateSettings((s) => s.copyWith(lastSurah: 36, lastAyah: 12));
      await before.flush();
      rootBundle.clear();
      (repo, store) = await loadApp(storage: storage);
    });
    expect(store.settings.value.lastSurah, 36);
    expect(repo.surahIfLoaded(36), isNotNull);
    await tester.pumpWidget(MufradatApp(repo: repo, store: store));
    final lines = tester.widgetList<AyahLineView>(find.byType(AyahLineView));
    expect(lines.first.line.ayah, 12);
    await tester.pumpWidget(const SizedBox());
    store.dispose();
  });

  for (final (name, saved, font) in [
    ('a first start', null, ArabicFont.madinah),
    // As written before there was a choice.
    ('an older save', '{"settings":{"lastSurah":36}}', ArabicFont.madinah),
    ('a font of a later version', '{"settings":{"arabicFont":"naskh"}}', ArabicFont.madinah),
    ('Madinah', '{"settings":{"arabicFont":"madinah"}}', ArabicFont.madinah),
    ('Amiri', '{"settings":{"arabicFont":"amiri"}}', ArabicFont.amiri),
  ]) {
    testWidgets('$name: the first frame is in ${font.name} and stays so', (tester) async {
      late QuranRepo repo;
      late UserStore store;
      await tester.runAsync(() async {
        (repo, store) = await loadApp(storage: MemoryStorage()..settings = saved);
      });
      expect(store.settings.value.arabicFont, font);
      // Whoever reads in Amiri does not pay for the other.
      expect(repo.scriptIfLoaded(ArabicFont.madinah) != null, font == ArabicFont.madinah);
      await tester.pumpWidget(MufradatApp(repo: repo, store: store));
      Set<ArabicFont> shown() => {
        for (final view in tester.widgetList<AyahLineView>(find.byType(AyahLineView)))
          for (final cell in view.line.cells) cell.text.font,
      };
      expect(shown(), {font});
      await tester.pump(const Duration(seconds: 1));
      expect(shown(), {font});
      await tester.pumpWidget(const SizedBox());
      store.dispose();
    });
  }

  testWidgets('the font of settings that only the words document has', (tester) async {
    await tester.runAsync(() async {
      final storage = MemoryStorage();
      await storage.write(
        '{"app":"mufradat","savedAt":1,"words":{},"settings":{"arabicFont":"amiri"}}',
      );
      final (repo, store) = await loadApp(storage: storage);
      expect(store.settings.value.arabicFont, ArabicFont.amiri);
      expect(repo.scriptIfLoaded(ArabicFont.madinah), isNull);
      store.dispose();
    });
  });

  testWidgets('a first start opens the first surah', (tester) async {
    await tester.runAsync(() async {
      final (repo, store) = await loadApp(storage: MemoryStorage());
      expect(repo.surahIfLoaded(store.settings.value.lastSurah), isNotNull);
      store.dispose();
    });
  });

  testWidgets('damaged settings do not stop the start', (tester) async {
    await tester.runAsync(() async {
      final storage = MemoryStorage()..settings = '{"lastSurah": 900, "x"';
      final (repo, store) = await loadApp(storage: storage);
      expect(repo.surahIfLoaded(store.settings.value.lastSurah), isNotNull);
      store.dispose();
    });
  });
}
