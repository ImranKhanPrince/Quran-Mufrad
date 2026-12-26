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
