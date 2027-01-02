import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';

/// Files that the code of build 1.0.0+8 wrote: the last before the review log.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('build-8: everything is there, nothing new is said, and a review is counted', () async {
    String file(String name) => File('test/support/saves/$name.json').readAsStringSync();
    final repo = await QuranRepo.load();
    final disk = MemoryStorage(file('build-8'))
      ..backup = file('build-8-backup')
      ..settings = file('build-8-settings');
    final had = jsonDecode(disk.data!) as Map<String, dynamic>;
    final store = await UserStore.open(
      repo: repo, storage: disk, clock: () => DateTime(2027, 1, 20, 9), autosave: false);
    void same(String text) {
      final now = jsonDecode(text) as Map<String, dynamic>;
      for (final part in ['words', 'rootNotes', 'familyNotes', 'lastSession']) {
        expect(now[part], had[part], reason: part);
      }
      expect(now.containsKey('reviewLog'), isFalse);
      expect(now['settings'], {
        ...jsonDecode(file('build-8-settings'))['settings'] as Map,
        'language': 'en', // the default of the tests
        'pieceMeanings': false,
      });
    }

    same(store.exportJson());
    // What the file already told its user still stands, and nothing is added.
    final told = jsonDecode(file('build-8-settings')) as Map<String, dynamic>;
    expect(store.notice.value!.toJson(), told['notice']);
    store.updateSettings((s) => s.copyWith(lastAyah: 41));
    await store.flush();
    expect(disk.data, file('build-8'), reason: 'nothing of the words is written again');
    expect(disk.backup, file('build-8-backup'));
    store.updateSettings((s) => s.copyWith(lastAyah: 40));
    final word = store.entries.first.lemma;
    store.grade(word, root: false, family: false, meaning: true);
    await store.flush();
    expect(store.reviewDays().single.reviews, 1);
    final words = jsonDecode(disk.data!)['words'] as Map;
    expect({...words}..remove(word.key), {...had['words'] as Map}..remove(word.key));
    expect(disk.kept, isEmpty);
  });
}
