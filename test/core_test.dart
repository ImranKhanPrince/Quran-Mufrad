import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/l10n/l10n.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late QuranRepo repo;
  var now = DateTime(2026, 1, 1, 9);

  setUpAll(() async => repo = await QuranRepo.load());
  setUp(() => now = DateTime(2026, 1, 1, 9));

  Future<UserStore> open([MemoryStorage? storage]) => UserStore.open(
        repo: repo,
        storage: storage ?? MemoryStorage(),
        clock: () => now,
        autosave: false,
      );

  group('data', () {
    test('surah list and lexicon', () {
      expect(repo.surahs, hasLength(114));
      expect(repo.surahs[1].nameEn, 'Al-Baqarah');
      expect(repo.surahs[1].ayahCount, 286);
      expect(repo.surahs[0].bismillahPre, isFalse);
      expect(repo.surahs[8].bismillahPre, isFalse);
      expect(repo.roots.length, greaterThan(1600));
      expect(repo.lemmas.length, greaterThan(4600));
    });

    test('every surah loads with the right number of ayahs', () async {
      var words = 0;
      for (final m in repo.surahs) {
        final s = await repo.surah(m.number);
        expect(s.ayahs, hasLength(m.ayahCount), reason: 'surah ${m.number}');
        for (final a in s.ayahs) {
          words += a.words.length;
          for (final w in a.words) {
            expect(w.segments, isNotEmpty);
            expect(w.mainSegment, lessThan(w.segments.length));
            expect(w.lemmaId, lessThan(repo.lemmas.length));
          }
        }
      }
      expect(words, 77429);
    });

    test('the worked example: يُؤْمِنُونَ in 2:3', () async {
      final w = await repo.wordAt(const WordLoc(2, 3, 2));
      expect(w.gloss, 'believe');
      final lemma = repo.lemmaOf(w)!;
      expect(lemma.text, 'آمَنَ');
      expect(lemma.form, 4);
      expect(lemma.isVerb, isTrue);
      expect(repo.rootOf(lemma)!.letters, 'أمن');
      expect(repo.rootOf(lemma)!.spaced, 'أ م ن');
      expect(repo.rootOf(lemma)!.count, 879);

      expect(segmentLabel(w, 0), 'verb · imperfect');
      expect(segmentLabel(w, 1), 'subject pronoun · 3rd masc. pl.');

      final facts = grammarFacts(w);
      expect(facts.map((f) => f.label), ['Tense', 'Person', 'Voice', 'Mood']);
      expect(facts[0].value, startsWith('Present-future'));
      expect(facts[1].value, '3rd person masculine plural');
      expect(facts[2].value, 'Active');
      expect(facts[3].value, startsWith('Indicative'));

      final sarf = sarfOf(repo, lemma);
      expect(sarf[0].text, 'آمَنَ');
      expect(sarf[1].text, 'يُؤْمِنُ');
      expect(sarf[1].note, isEmpty);
      expect(sarf[2].text, 'إِيمان');
      expect(sarf[3].text, 'مُؤْمِن');
      expect(familyInfo(4)!.roman, 'IV');
      expect(familyInfo(0), isNull);
    });

    test('ism properties and pronoun roles', () async {
      // بِٱلْغَيْبِ: preposition + article + noun
      final ghayb = await repo.wordAt(const WordLoc(2, 3, 3));
      expect(segmentLabel(ghayb, 0), 'preposition');
      expect(segmentLabel(ghayb, 1), 'definite article');
      final facts = grammarFacts(ghayb);
      expect(facts.map((f) => f.label), ['Status', 'Number', 'Gender', 'Type']);
      expect(facts[0].value, startsWith('Genitive'));
      expect(facts[1].value, 'Singular');
      expect(facts[2].value, 'Masculine');
      expect(facts[3].value, startsWith('Definite'));

      // هُدًى: indefinite
      final huda = await repo.wordAt(const WordLoc(2, 2, 6));
      expect(grammarFacts(huda)[3].value, 'Indefinite');

      // رَزَقْنَـٰهُمْ: verb + subject + object
      final razaqna = await repo.wordAt(const WordLoc(2, 3, 7));
      expect(segmentLabel(razaqna, 1), startsWith('subject pronoun'));
      expect(segmentLabel(razaqna, 2), startsWith('object pronoun'));

      // ٱهْدِنَا: the suffix is the object, not the subject
      final ihdina = await repo.wordAt(const WordLoc(1, 6, 1));
      expect(segmentLabel(ihdina, 1), startsWith('object pronoun'));

      // رَّبِّهِمْ: possessive
      final rabbihim = await repo.wordAt(const WordLoc(2, 5, 5));
      expect(segmentLabel(rabbihim, rabbihim.segments.length - 1), startsWith('possessive pronoun'));
      expect(grammarFacts(rabbihim)[3].value, contains('muḍāf'));
    });

    test('root page grouping and occurrences', () async {
      final root = repo.rootByLetters('أمن')!;
      final groups = lemmasByFamily(repo, root);
      expect(groups.first.form, 1);
      expect(groups.last.form, 0);
      expect(groups.map((g) => g.form), containsAll([1, 4, 8, 0]));
      final amana = repo.lemmaByKey('آمَنَ|أمن')!;
      final occ = await repo.occurrences(amana);
      expect(occ, hasLength(amana.count));
      expect(occ.first, await repo.firstOccurrence(amana));
      expect(occ, contains(const WordLoc(2, 3, 2)));
    });

    test('words without a root are not offered root or family', () async {
      final alladhina = await repo.wordAt(const WordLoc(2, 3, 1));
      final lemma = repo.lemmaOf(alladhina)!;
      expect(lemma.hasRoot, isFalse);
      expect(lemma.hasFamily, isFalse);
      expect(sarfOf(repo, lemma), isEmpty);
      final initials = await repo.wordAt(const WordLoc(2, 1, 1));
      expect(repo.lemmaOf(initials), isNull);
    });
  });

  group('root dictionary', () {
    test('dictionary order and sections', () {
      final d = RootDictionary.of(repo);
      expect(identical(d, RootDictionary.of(repo)), isTrue);
      expect(d.alphabetical, hasLength(repo.roots.length));
      expect(d.sections.first.letter, 'أ');
      expect(d.sections.last.letter, 'ي');
      expect(d.sections.fold<int>(0, (n, s) => n + s.roots.length), repo.roots.length);
      // Hamza-initial roots come first, and أمن is filed under أ.
      expect(rootSection(repo.rootByLetters('أمن')!), 'أ');
      expect(d.alphabetical.first.letters[0], anyOf('أ', 'ء', 'ا'));
      int at(String r) => d.alphabetical.indexOf(repo.rootByLetters(r)!);
      expect(at('أمن'), lessThan(at('بحر')));
      expect(at('كتب'), lessThan(at('كفر')));
      expect(at('كفر'), lessThan(at('يقن')));
      expect(d.byFrequency.first.count, greaterThanOrEqualTo(d.byFrequency[1].count));
      expect(d.summaryOf(repo.rootByLetters('أمن')!), isNotEmpty);
    });

    test('search by letters, word, meaning and note', () {
      final d = RootDictionary.of(repo);
      final amn = repo.rootByLetters('أمن')!;
      expect(d.search(''), isEmpty);
      for (final q in ['أمن', 'امن', 'أ م ن', 'أَمن']) {
        final r = d.search(q);
        expect(r.first.root, amn, reason: q);
        expect(r.first.kind, RootMatchKind.root, reason: q);
      }
      // A prefix lists every root that starts with it.
      final prefix = d.search('كت').where((m) => m.kind == RootMatchKind.root).toList();
      expect(prefix.map((m) => m.root!.letters), contains('كتب'));
      expect(prefix.every((m) => foldForSearch(m.root!.letters).startsWith('كت')), isTrue);
      // A dictionary word finds its root.
      final byWord = d.search('مؤمن');
      expect(byWord.map((m) => m.root), contains(amn));
      // English finds roots by the glosses of their words, and says which word.
      final byMeaning = d.search('believ');
      expect(byMeaning.first.root, amn);
      expect(byMeaning.first.kind, RootMatchKind.meaning);
      expect(byMeaning.first.via!.gloss.toLowerCase(), contains('believ'));
      expect(d.search('zzzz'), isEmpty);
      // The user's own note wins.
      final nfq = repo.rootByLetters('نفق')!;
      final byNote = d.search('tunnel', noteOf: (r) => r == nfq ? 'a tunnel with two openings' : '');
      expect(byNote.first.root, nfq);
      expect(byNote.first.kind, RootMatchKind.note);
    });
  });

  group('scheduler', () {
    int at(int month, int day, int hour, [int minute = 0]) =>
        DateTime(2026, month, day, hour, minute).millisecondsSinceEpoch;

    test('correct answers climb, a miss comes back in minutes', () {
      var s = newSched(at(1, 5, 8, 10));
      expect(s.due, at(1, 5, 8, 10));
      s = review(s, allCorrect: true, nowMs: at(1, 5, 8, 10));
      expect(s.box, 1);
      expect(s.due, at(1, 6, 4), reason: 'ready on the next day, whatever the hour');
      s = review(s, allCorrect: true, nowMs: at(1, 6, 7));
      expect(s.box, 2);
      expect(s.due, at(1, 9, 4));
      s = review(s, allCorrect: false, nowMs: at(1, 9, 23, 55));
      expect(s.box, 0);
      expect(s.due, at(1, 9, 23, 55) + missDelay.inMilliseconds);
      expect(s.lapses, 1);
      expect(s.reviews, 3);
      for (var i = 0; i < 20; i++) {
        s = review(s, allCorrect: true, nowMs: s.due);
      }
      expect(s.box, intervalDays.length - 1);
      expect(DateTime.fromMillisecondsSinceEpoch(s.due).hour, dueHour);
    });

    test('practising before a word is due does not push it away', () {
      final waiting = review(newSched(at(1, 5, 20)), allCorrect: true, nowMs: at(1, 5, 20));
      var s = waiting;
      for (var round = 0; round < 8; round++) {
        s = review(s, allCorrect: true, nowMs: at(1, 5, 20, round));
      }
      expect((s.box, s.due), (waiting.box, waiting.due));
      expect(s.reviews, 9);
      expect(s.last, at(1, 5, 20, 7));
      s = review(s, allCorrect: false, nowMs: at(1, 5, 21));
      expect((s.box, s.due), (0, at(1, 5, 21, 10)), reason: 'a miss still brings it back');
      expect(review(s, allCorrect: true, nowMs: at(1, 5, 21, 10)).box, 1);
    });

    test('how long a word still waits', () {
      String label(int due, int now) =>
          l10n.revise.waitPhrase(Sched(due: due).waitLabel(now));
      expect(label(at(1, 6, 4), at(1, 5, 21)), 'in 1 day');
      expect(label(at(1, 8, 4), at(1, 5, 21)), 'in 3 days');
      expect(label(at(1, 8, 4), at(1, 7, 6)), 'in 1 day');
      expect(label(at(1, 6, 4), at(1, 6, 1)), 'later today');
      expect(label(at(1, 6, 0, 5), at(1, 5, 23, 55)), 'soon', reason: 'over midnight');
      expect(label(at(1, 5, 4), at(1, 5, 21)), 'soon', reason: 'due already');
      expect(label(at(2, 4, 4), at(1, 5, 21)), 'in 1 month');
      expect(label(at(9, 2, 4), at(1, 5, 21)), 'in 8 months');
      for (final (box, wait) in const [
        (1, 'in 1 day'), (2, 'in 3 days'), (3, 'in 7 days'), (4, 'in 14 days'),
        (5, 'in 1 month'), (6, 'in 2 months'), (7, 'in 4 months'), (8, 'in 8 months'),
      ]) {
        final next = review(Sched(box: box - 1), allCorrect: true, nowMs: at(3, 20, 22));
        expect(l10n.revise.waitPhrase(next.waitLabel(at(3, 20, 22))), wait);
      }
    });
  });

  group('user store', () {
    test('collecting, flags and the familiar-root hint', () async {
      final store = await open();
      final amana = repo.lemmaByKey('آمَنَ|أمن')!;
      final mumin = repo.lemmaByKey('مُؤْمِن|أمن')!;
      final sibling = store.watch(mumin);
      var siblingChanges = 0;
      sibling.addListener(() => siblingChanges++);

      expect(store.markOf(amana).collected, isFalse);
      expect(store.markOf(amana).rootApplicable, isTrue);
      expect(store.markOf(amana).familyApplicable, isTrue);

      store.collect(amana, at: const WordLoc(2, 3, 2));
      expect(store.markOf(amana).learning, isTrue);
      expect(store.dueCount, 1);
      expect(sibling.value.familiarRoot, isFalse);

      store.setFlag(amana, Flag.root, true);
      expect(store.markOf(amana).root, isTrue);
      expect(sibling.value.familiarRoot, isTrue);
      expect(sibling.value.collected, isFalse);
      expect(siblingChanges, 1);

      store.setFlag(amana, Flag.root, false);
      expect(sibling.value.familiarRoot, isFalse);

      // Toggling a flag on an untouched word collects it.
      expect(store.toggleFlag(mumin, Flag.meaning), isTrue);
      expect(store.markOf(mumin).learning, isTrue);
      expect(store.collectedCount, 2);

      store.remove(mumin);
      expect(store.markOf(mumin).collected, isFalse);
    });

    test('flags that do not apply are ignored', () async {
      final store = await open();
      final alladhi = repo.lemmaOf(await repo.wordAt(const WordLoc(2, 3, 1)))!;
      store.setFlag(alladhi, Flag.root, true);
      expect(store.markOf(alladhi).collected, isFalse);
      store.setFlag(alladhi, Flag.meaning, true);
      expect(store.markOf(alladhi).allKnown, isTrue);
      store.setRemembered(alladhi, true);
      final e = store.entryOf(alladhi)!;
      expect(e.root, isFalse);
      expect(e.family, isFalse);
      expect(e.status, WordStatus.remembered);
    });

    test('grading drives the flags and the schedule', () async {
      final store = await open();
      final amana = repo.lemmaByKey('آمَنَ|أمن')!;
      store.collect(amana, at: const WordLoc(2, 3, 2));
      expect(await store.cardLocation(store.entryOf(amana)!), const WordLoc(2, 3, 2));

      store.grade(amana, root: true, family: true, meaning: false);
      var mark = store.markOf(amana);
      expect([mark.root, mark.family, mark.meaning], [true, true, false]);
      expect(store.dueCount, 0, reason: 'a miss returns in ten minutes, not now');
      expect(store.sessionQueue(), hasLength(1), reason: 'practice is always possible');

      now = now.add(const Duration(minutes: 11));
      expect(store.dueCount, 1);
      store.grade(amana, root: true, family: true, meaning: true);
      expect(store.markOf(amana).allKnown, isTrue);
      expect(store.dueCount, 0);
      expect(store.nextDue, DateTime(2026, 1, 2, 4));

      // The same evening again: practice, which moves nothing.
      final waiting = store.entryOf(amana)!.sched;
      store.grade(amana, root: true, family: true, meaning: true);
      expect(store.nextDue, DateTime(2026, 1, 2, 4));
      expect(store.entryOf(amana)!.sched.box, waiting.box);
      now = DateTime(2026, 1, 2, 8);
      expect(store.dueCount, 1, reason: 'earlier in the day than yesterday, and still ready');

      store.setRemembered(amana, true);
      expect(store.rememberedCount, 1);
      expect(store.sessionQueue(), isEmpty);
      store.setRemembered(amana, false);
      expect(store.dueCount, 1);
    });

    test('clearing a flag of a remembered word brings it back', () async {
      final store = await open();
      final amana = repo.lemmaByKey('آمَنَ|أمن')!;
      store.setRemembered(amana, true);
      expect(store.dueCount, 0);
      store.setFlag(amana, Flag.root, true);
      expect(store.markOf(amana).remembered, isTrue);
      expect(store.toggleFlag(amana, Flag.root), isFalse);
      final mark = store.markOf(amana);
      expect([mark.learning, mark.root, mark.family, mark.meaning], [true, false, true, true]);
      expect(store.dueCount, 1);
      expect((store.learningCount, store.rememberedCount), (1, 0));
    });

    test('a card is shown where its word stands', () async {
      final store = await open();
      final amana = repo.lemmaByKey('آمَنَ|أمن')!;
      store.collect(amana, at: const WordLoc(2, 3, 2));
      final doc = jsonDecode(store.exportJson()) as Map<String, dynamic>;
      Future<WordLoc> placeOf(List<WordLoc> sources) async {
        ((doc['words'] as Map)['آمَنَ|أمن'] as Map)['src'] = [for (final s in sources) s.packed];
        store.importJson(jsonEncode(doc), merge: false);
        return store.cardLocation(store.entryOf(amana)!);
      }

      const wrong = [
        WordLoc(2, 3, 3), WordLoc(2, 3, 99), WordLoc(2, 3, 0), WordLoc(2, 999, 1),
        WordLoc(115, 1, 1), WordLoc(0, 0, 0),
      ];
      expect(await placeOf([...wrong, const WordLoc(2, 3, 2)]), const WordLoc(2, 3, 2));
      expect(await placeOf(wrong), await repo.firstOccurrence(amana));
      expect(await placeOf([]), await repo.firstOccurrence(amana));
    });

    test('lists are sorted once per change', () async {
      final store = await open();
      final amana = repo.lemmaByKey('آمَنَ|أمن')!;
      final mumin = repo.lemmaByKey('مُؤْمِن|أمن')!;
      store.collect(amana);
      now = now.add(const Duration(minutes: 1));
      store.collect(mumin);
      final entries = store.entries;
      final roots = store.collectedRoots;
      expect(entries.map((e) => e.lemma), [mumin, amana]);
      expect(roots.single.words, entries);
      store.updateSettings((s) => s.copyWith(lastSurah: 3));
      expect(identical(store.entries, entries), isTrue);
      expect(identical(store.collectedRoots, roots), isTrue);
      store.setFlag(amana, Flag.root, true);
      expect(store.entries.last.root, isTrue);
      expect(store.collectedRoots.single.words.last.root, isTrue);
      store.remove(mumin);
      expect(store.entries, hasLength(1));
      expect((store.collectedCount, store.learningCount), (1, 1));
    });

    test('notes', () async {
      final store = await open();
      final amana = repo.lemmaByKey('آمَنَ|أمن')!;
      final root = repo.rootOf(amana)!;
      store.setRootNote(root, ' safety, security ');
      store.setNote(amana, 'safety → to give trust → to believe');
      store.setFamilyNote(4, 'to cause');
      expect(store.rootNote(root), 'safety, security');
      expect(store.entryOf(amana)!.note, contains('believe'));
      expect(store.familyNote(4), 'to cause');
      expect(store.collectedRoots.single.root.letters, 'أمن');
    });

    test('saves, reloads, and writes a backup', () async {
      final storage = MemoryStorage();
      final store = await open(storage);
      final amana = repo.lemmaByKey('آمَنَ|أمن')!;
      store.collect(amana, at: const WordLoc(2, 3, 2));
      store.setFlag(amana, Flag.root, true);
      store.setRootNote(repo.rootOf(amana)!, 'safety');
      store.updateSettings((s) => s.copyWith(theme: AppTheme.dark, showGloss: true, lastSurah: 2));
      expect(storage.data, isNull, reason: 'autosave is off in tests');
      await store.flush();
      expect(storage.data, isNotNull);
      expect(storage.backup, isNotNull);
      expect(jsonDecode(storage.backup!)['words'], contains('آمَنَ|أمن'));

      final again = await open(storage);
      final mark = again.markOf(amana);
      expect(mark.learning, isTrue);
      expect(mark.root, isTrue);
      expect(again.rootNote(repo.rootOf(amana)!), 'safety');
      expect(again.settings.value.theme, AppTheme.dark);
      expect(again.settings.value.showGloss, isTrue);
      expect(again.settings.value.lastSurah, 2);
      expect(again.entryOf(amana)!.sources, [const WordLoc(2, 3, 2)]);
      expect(again.markOf(repo.lemmaByKey('مُؤْمِن|أمن')).familiarRoot, isTrue);
    });

    test('undo restores the whole earlier record', () async {
      final store = await open();
      final amana = repo.lemmaByKey('آمَنَ|أمن')!;
      final mumin = repo.lemmaByKey('مُؤْمِن|أمن')!;
      store.collect(amana);
      store.setFlag(amana, Flag.root, true);
      final before = store.entryOf(amana);
      store.setRemembered(amana, true);
      expect(store.markOf(amana).family, isTrue);
      store.restore(amana, before);
      final mark = store.markOf(amana);
      expect([mark.learning, mark.root, mark.family, mark.meaning], [true, true, false, false]);

      // Undoing a collect removes the word and its familiar-root hint.
      final none = store.entryOf(mumin);
      store.setFlag(mumin, Flag.root, true);
      store.restore(mumin, none);
      expect(store.markOf(mumin).collected, isFalse);
      store.setFlag(amana, Flag.root, false);
      expect(store.markOf(mumin).familiarRoot, isFalse);
    });

    test('new settings, session record and backup inspection', () async {
      final storage = MemoryStorage();
      final store = await open(storage);
      expect(store.settings.value.collectOnTap, isTrue);
      expect(store.settings.value.sessionLength, 5);
      store.updateSettings((s) => s.copyWith(collectOnTap: false, sessionLength: 10));
      store.saveSession(const SessionStats(
          words: 9, rootKnown: 7, rootOf: 9, familyKnown: 3, familyOf: 6,
          meaningKnown: 8, meaningOf: 9, at: 1));
      await store.flush();
      final again = await open(storage);
      expect(again.settings.value.collectOnTap, isFalse);
      expect(again.settings.value.sessionLength, 10);
      expect(again.lastSession!.familyOf, 6);
      expect(again.lastSession!.score, closeTo(18 / 24, 1e-9));
      expect(UserStore.inspectBackup(store.exportJson()), 0);
      expect(() => UserStore.inspectBackup('{}'), throwsFormatException);
      expect(repo.deepWords, contains('مُّسْتَقِيمٍۢ'));
      expect(familyInfo(4)!.short, 'to cause / to make (causative)');
      expect(foldForSearch('Al-Baqarah'), foldForSearch('al baqarah'));
      expect(foldForSearch("yu'minūna"), 'yuminuna');
      expect(foldForSearch('آمَنَ'), foldForSearch('امن'));
    });

    test('an empty store never overwrites a backup', () async {
      final storage = MemoryStorage()..backup = 'precious';
      final store = await open(storage);
      store.updateSettings((s) => s.copyWith(showGloss: true));
      await store.flush();
      expect(storage.backup, 'precious');
    });

    test('import merges, keeps unknown words, rejects foreign files', () async {
      final a = await open();
      final amana = repo.lemmaByKey('آمَنَ|أمن')!;
      final kitab = repo.lemmaOf(await repo.wordAt(const WordLoc(2, 2, 2)))!;
      a.collect(amana);
      a.setFlag(amana, Flag.meaning, true);
      final doc = jsonDecode(a.exportJson()) as Map<String, dynamic>;
      (doc['words'] as Map<String, dynamic>)['not-a-word|xyz'] = {'s': 'l', 'u': 1};

      final b = await open();
      b.collect(kitab);
      final watched = b.watch(amana);
      expect(b.importJson(jsonEncode(doc)), 2);
      expect(b.collectedCount, 2);
      expect(watched.value.meaning, isTrue);
      expect(b.exportJson(), contains('not-a-word|xyz'));

      expect(() => b.importJson('{"hello": 1}'), throwsFormatException);
      expect(() => b.importJson('not json'), throwsFormatException);
      expect(b.importJson(jsonEncode(doc), merge: false), 2);
      expect(b.markOf(kitab).collected, isFalse);
    });
  });
}
