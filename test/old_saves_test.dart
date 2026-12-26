import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/core/storage_io.dart';
import 'package:mufradat/features/revise/card_place.dart';

/// Files that the code of builds 1.0.0+2 and 1.0.0+3 wrote, with every word that
/// has had another spelling, another root or other places since then. The words are
/// saved under a key that never changes; what is shown for it may.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const saves = 'test/support/saves';
  late QuranRepo repo;
  setUpAll(() async => repo = await QuranRepo.load());

  for (final build in ['build-2', 'build-3']) {
    group(build, () {
      late Directory folder;
      late UserStore store;
      late Map<String, dynamic> had;

      Future<UserStore> open() => UserStore.open(
            repo: repo,
            storage: IoStorage(
              documents: Directory('${folder.path}/app'),
              backupFolders: [Directory('${folder.path}/Documents')],
            ),
            autosave: false,
          );
      setUp(() async {
        folder = Directory.systemTemp.createTempSync('mufradat-old');
        Directory('${folder.path}/app').createSync();
        Directory('${folder.path}/Documents').createSync();
        final save = File('$saves/$build.json')..copySync('${folder.path}/app/mufradat.json');
        save.copySync('${folder.path}/Documents/mufradat-backup.json');
        File('$saves/$build-settings.json')
            .copySync('${folder.path}/app/mufradat-settings.json');
        had = jsonDecode(save.readAsStringSync()) as Map<String, dynamic>;
        store = await open();
      });
      tearDown(() => folder.deleteSync(recursive: true));

      WordEntry entry(String key) => store.entries.singleWhere((e) => e.lemma.key == key);

      test('every word, status, flag, note and place is there, and stays', () async {
        void same(UserStore store) {
          final now = jsonDecode(store.exportJson()) as Map<String, dynamic>;
          for (final part in ['words', 'rootNotes', 'familyNotes', 'lastSession']) {
            expect(now[part], had[part], reason: part);
          }
          expect(store.entries, hasLength((had['words'] as Map).length));
          expect(store.notice.value, isNull);
          expect(store.settings.value.lastSurah, 14);
          expect(store.settings.value.arabicScale, 1.3);
        }

        expect((had['words'] as Map).length, greaterThan(125));
        same(store);
        await store.flush();
        same(await open());
        expect(Directory('${folder.path}/Documents').listSync(), hasLength(1));
      });

      test('every word opens itself, at a place that has it', () async {
        for (final e in store.entries) {
          final at = await store.cardLocation(e);
          expect((await repo.wordAt(at)).lemmaId, e.lemma.id, reason: e.lemma.key);
          expect((await loadCardPlace(repo, store, e.lemma)).word.lemmaId, e.lemma.id);
        }
      });

      test('and is shown as it is written today, under its root', () {
        for (final (key, text, root) in const [
          ('عِبادَت|عبد', 'عِبادَة', 'عبد'),
          ('هاد|هدي', 'هادٍ', 'هدي'),
          ('ظالِمِي|ظلم', 'ظالِم', 'ظلم'),
          ('والِدَي|ولد', 'والِد', 'ولد'),
          ('ه|', 'ها', null),
          ('مُغِيرَة|غير', 'مُغِيرَة', 'غور'),
          ('هَواء|هوي', 'هَوًى', 'هوي'),
          ('دُعاء|دعو', 'دُعاء', 'دعو'),
        ]) {
          expect(entry(key).lemma.text, text, reason: key);
          expect(repo.rootOf(entry(key).lemma)?.letters, root, reason: key);
          final page = store.collectedRoots.where((g) => g.root.letters == root).toList();
          if (root != null) {
            expect(page.single.words.map((e) => e.lemma.key), contains(key), reason: key);
          }
        }
      });

      test('a place that is another word by now is kept, and another one opens', () async {
        // Collected at 14:43 هَوَآءٌ, 11:42 يَـٰبُنَىَّ, 33:4 أَدْعِيَآءَكُمْ and 7:22 فَدَلَّىٰهُمَا, which
        // have entries of their own now.
        var moved = 0;
        for (final e in store.entries) {
          for (final at in e.sources) {
            if ((await repo.wordAt(at)).lemmaId == e.lemma.id) continue;
            moved++;
            expect(await store.cardLocation(e), isNot(at));
          }
        }
        // In build 3 the word at 7:22 had its own entry already.
        expect(moved, build == 'build-2' ? 4 : 3);
      });
    });
  }
}
