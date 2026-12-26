import 'dart:async';

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/app.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/features/library/library_filter.dart';
import 'package:mufradat/features/library/library_rows.dart';
import 'package:mufradat/features/library/library_screen.dart';
import 'package:mufradat/features/library/root_figures.dart';
import 'package:mufradat/features/library/root_groups.dart';
import 'package:mufradat/features/library/root_page.dart';
import 'package:mufradat/features/library/word_host.dart';
import 'package:mufradat/features/word/word_panel.dart';
import 'package:mufradat/ui/shell/shell.dart';
import 'package:mufradat/ui/widgets/widgets.dart';

import 'support/drawn_arabic.dart';
import 'support/shots.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// What the row of أَمِنَ says on the page of its root.
  late String amina;
  setUpAll(() async {
    final repo = await QuranRepo.load();
    amina = repo.lemmaByKey('أَمِنَ|أمن')!.gloss.trim();
  });

  group('filters and figures', () {
    late QuranRepo repo;
    late UserStore store;
    late Lemma amana, anfaqa, kitab, min, mumin;

    setUpAll(() async => repo = await QuranRepo.load());

    setUp(() async {
      var now = DateTime(2026);
      store = await UserStore.open(
        repo: repo,
        storage: MemoryStorage(),
        clock: () => now = now.add(const Duration(minutes: 1)),
        autosave: false,
      );
      amana = repo.lemmaByKey('آمَنَ|أمن')!;
      anfaqa = repo.lemmaByKey('أَنفَقَ|نفق')!;
      kitab = repo.lemmaByKey('كِتاب|كتب')!;
      mumin = repo.lemmaByKey('مُؤْمِن|أمن')!;
      min = repo.lemmas.firstWhere((l) => l.text == 'مِن' && !l.hasRoot);
      // Oldest first. min: no root, no family. kitab: no family.
      store
        ..collect(min)
        ..collect(kitab)
        ..setFlag(kitab, Flag.root, true)
        ..setRemembered(mumin, true)
        ..setFlag(anfaqa, Flag.meaning, true)
        ..setFlag(amana, Flag.root, true);
    });

    List<Lemma> found({
      StatusFilter status = StatusFilter.all,
      Set<Flag> missing = const {},
      String search = '',
    }) => [
      for (final e in filterWords(
        repo,
        store.entries,
        LibraryFilter(status: status, missing: missing, search: search),
      ))
        e.lemma,
    ];

    test('newest first, by status', () {
      expect(found(), [amana, anfaqa, mumin, kitab, min]);
      expect(found(status: StatusFilter.learning), [amana, anfaqa, kitab, min]);
      expect(found(status: StatusFilter.remembered), [mumin]);
    });

    test('missing: learning words the flag applies to, combined', () {
      expect(found(missing: {Flag.root}), [anfaqa]);
      expect(found(missing: {Flag.family}), [amana, anfaqa]);
      expect(found(missing: {Flag.meaning}), [amana, kitab, min]);
      expect(found(missing: {Flag.family, Flag.meaning}), [amana]);
      expect(found(missing: Flag.values.toSet()), isEmpty);
      expect(found(status: StatusFilter.learning, missing: {Flag.root}), [anfaqa]);
      expect(found(status: StatusFilter.remembered, missing: {Flag.root}), isEmpty);
    });

    test('a missing flag can be switched on and off', () {
      final on = const LibraryFilter(search: 'x').toggleMissing(Flag.root);
      expect(on.missing, {Flag.root});
      expect(on.search, 'x');
      expect(on.toggleMissing(Flag.root).missing, isEmpty);
    });

    test('search by meaning, word and root, whatever the vowel marks', () {
      expect(found(search: 'SPENT'), [anfaqa]);
      expect(found(search: 'كتاب'), [kitab]);
      expect(found(search: 'كِتَاب'), [kitab]);
      expect(found(search: 'أ م ن'), [amana, mumin]);
      expect(found(search: 'امن'), [amana, mumin]);
      expect(found(search: 'zebra'), isEmpty);
      expect(found(search: '  '), hasLength(5));
      expect(found(search: 'امن', status: StatusFilter.learning), [amana]);
    });

    group('with the index of the whole Quran', () {
      late SearchIndex index;
      setUpAll(() async => index = await repo.loadSearchIndex());

      List<Lemma> found(String search, {StatusFilter status = StatusFilter.all}) => [
        for (final e in filterWords(
          repo,
          store.entries,
          LibraryFilter(search: search, status: status),
          index: index,
        ))
          e.lemma,
      ];

      test('every meaning counts, whole or begun, without "he" and "they"', () {
        final early = filterWords(repo, store.entries, const LibraryFilter(search: 'spend'));
        expect(early, isEmpty);
        for (final search in ['spend', 'SPEND', 'they spend', 'spen', 'spent', 'he spent']) {
          expect(found(search), contains(anfaqa), reason: search);
          expect(found(search), isNot(contains(kitab)), reason: search);
        }
        expect(found('zebra'), isEmpty);
        expect(found('spend zebra'), isEmpty);
        expect(found(' '), hasLength(5));
      });

      test('a word as it stands in the Quran, with or without its hamza', () {
        for (final search in ['يُنفِقُونَ', 'ينفقون', 'ينفقو']) {
          expect(found(search), [anfaqa], reason: search);
        }
        for (final search in ['ٱلْكِتَـٰبُ', 'الكتاب', 'والكتاب', 'كتاب']) {
          expect(found(search), [kitab], reason: search);
        }
        for (final search in ['يُؤْمِنُونَ', 'يؤمنون', 'ءَامَنُوا۟', 'امنوا']) {
          expect(found(search), contains(amana), reason: search);
        }
        expect(found('فبينفقون'), [anfaqa]); // not in the Quran like that
      });

      test('a word after ل and the article, which are joined in writing', () {
        for (final (letters, searches) in [
          ('قلم', ['للقلم', 'وللقلم', 'القلم']),
          ('قلب', ['للقلب', 'وللقلب']),
          ('حمد', ['للحمد']),
          ('ليل', ['لليل']),
        ]) {
          final lemma = repo.lemmas.firstWhere((l) => foldArabic(l.text) == letters);
          store.collect(lemma);
          for (final search in searches) {
            expect(found(search), contains(lemma), reason: search);
          }
        }
      });

      test('nothing that was found before is lost, and the order stays', () {
        for (final search in ['a', 'he', 'to', 'in', 'be', 'book', 'امن', 'ا', 'من', 'كت', 'شئ']) {
          final before = [
            for (final e in filterWords(repo, store.entries, LibraryFilter(search: search)))
              e.lemma,
          ];
          final after = found(search);
          expect(after, containsAll(before), reason: search);
          final order = [for (final e in store.entries) e.lemma];
          expect(after, [
            for (final l in order)
              if (after.contains(l)) l,
          ]);
        }
      });

      test('a word that is still being typed is found by its first letters', () {
        final dha = repo.lemmas.firstWhere((l) => foldArabic(l.text) == 'ذا');
        store.collect(dha);
        for (final search in ['ه', 'هذ', 'هذا', 'ذل', 'ذلك']) {
          expect(found(search), contains(dha), reason: search);
        }
        // Only at the start of a word, and only if nothing else has them.
        expect(found('قو'), isEmpty); // ينفقون
        expect(found('من'), isNot(contains(kitab)));
      });

      test('a status does not make the search looser', () {
        expect(found('كتاب', status: StatusFilter.remembered), isEmpty);
      });

      test('roots by every meaning of their words', () {
        List<String> roots(SearchIndex? index) => [
          for (final r in filterRoots(
            repo,
            store.collectedRoots,
            'spend',
            noteOf: store.rootNote,
            index: index,
          ))
            r.root.letters,
        ];
        expect(roots(null), isEmpty);
        expect(roots(index), ['نفق']);
      });
    });

    test('counts ignore what is chosen', () {
      final counts = LibraryCounts(store.entries);
      expect(StatusFilter.values.map(counts.of), [5, 4, 1]);
      expect(Flag.values.map(counts.missing), [1, 2, 3]);
    });

    test('roots, by letters, note and words', () {
      List<String> roots(String search) => [
        for (final r in filterRoots(repo, store.collectedRoots, search, noteOf: store.rootNote))
          r.root.letters,
      ];
      store.setRootNote(repo.rootByLetters('نفق')!, 'a tunnel');
      expect(roots(''), ['أمن', 'نفق', 'كتب']);
      expect(roots('tunnel'), ['نفق']);
      expect(roots('book'), ['كتب']);
      expect(roots('كتب'), ['كتب']);
    });

    test('wording', () {
      expect(librarySummary(14, 11), '14 words from 11 roots');
      expect(librarySummary(1, 1), '1 word from 1 root');
      expect(librarySummary(2, 0), '2 words');
      expect(grouped(879), '879');
      expect(grouped(2851), '2,851');
      expect(describeEntry(store.entryOf(mumin)!), 'Family IV · active participle · remembered');
      expect(describeEntry(store.entryOf(kitab)!), 'noun');
    });

    test('figures of a root', () {
      final root = repo.rootByLetters('أمن')!;
      final figures = RootFigures.of(repo, store, root);
      expect((figures.uses, figures.words, figures.collected), (879, 15, 2));
      expect(figures.knownLabel, 'Root known');
      final other = RootFigures.of(repo, store, repo.rootByLetters('نفق')!);
      expect(other.knownLabel, 'Root not known yet');
    });

    test('groups of a root: families ascending, then other nouns', () {
      final groups = rootGroups(repo, repo.rootByLetters('أمن')!);
      expect([for (final g in groups) g.title], ['I', 'IV', 'VIII', 'Other nouns']);
      expect([for (final g in groups) g.uses], [38, 812, 1, 28]);
      expect(groups.first.explanation, 'the plain verb');
      expect(groups.last.explanation, 'no verb family');
    });
  });

  Future<(ShotEnv, RecordingAppNav)> pump(
    WidgetTester tester,
    Widget Function(QuranRepo repo) page, {
    ShotSize size = ShotSize.phone,
  }) async {
    final env = await ShotEnv.load(tester);
    final nav = RecordingAppNav(tab: AppTab.library);
    await pumpShot(
      tester,
      AppFrame(repo: env.repo, store: env.store, nav: nav, child: page(env.repo)),
      size,
    );
    return (env, nav);
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await settle(tester);
  }

  Future<void> undoBarGone(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 7));
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('a word opens revealed at its card location; tapping again closes', (tester) async {
    await pump(tester, (_) => const LibraryScreen(), size: ShotSize.tablet);
    expect(find.byType(WordPanel), findsNothing);
    await tap(tester, find.text('he spent'));
    final panel = tester.widget<WordPanel>(find.byType(WordPanel));
    expect(panel.controller.word!.loc, const WordLoc(2, 3, 8));
    expect(find.text('Tap to reveal'), findsNothing);
    await tap(tester, find.text('he spent'));
    expect(find.byType(WordPanel), findsNothing);
  });

  testWidgets('filters, search and clearing them', (tester) async {
    final (_, nav) = await pump(tester, (_) => const LibraryScreen());
    await tap(tester, find.text('Remembered'));
    expect(find.text('he spent'), findsNothing);
    await tester.enterText(find.byType(TextField), 'zebra');
    await settle(tester);
    await tap(tester, find.text('Clear filters'));
    expect(find.text('No words match.'), findsNothing);
    expect(find.text('zebra'), findsNothing);
    await tap(tester, find.text('Roots'));
    await tap(tester, find.text('safety, security, being free from fear'));
    expect(nav.calls, ['openRoot أمن']);
  });

  testWidgets('one tap on the plus collects, undo takes it back', (tester) async {
    final handle = tester.ensureSemantics();
    final (env, _) = await pump(tester, (repo) => RootPage(root: repo.rootByLetters('أمن')!));
    final lemma = env.repo.lemmaByKey('أَمِنَ|أمن')!;
    await tap(tester, find.bySemanticsLabel('Collect ${lemma.text}'));
    expect(env.store.markOf(lemma).learning, isTrue);
    expect(find.byType(WordPanel), findsNothing);
    await tap(tester, find.text('Undo'));
    expect(env.store.entryOf(lemma), isNull);
    handle.dispose();
  });

  testWidgets('the guessed gloss stays hidden until its row is opened', (tester) async {
    await pump(
      tester,
      (repo) => RootPage(root: repo.rootByLetters('أمن')!, from: repo.lemmaByKey('آمَنَ|أمن')),
      size: ShotSize.tablet,
    );
    expect(find.text('believed'), findsNothing);
    await tap(tester, find.text('· · ·'));
    expect(find.text('believed'), findsOneWidget);
    expect(find.text('· · ·'), findsNothing);
  });

  testWidgets('the root note is edited in place', (tester) async {
    final (env, _) = await pump(tester, (repo) => RootPage(root: repo.rootByLetters('أمن')!));
    await tap(tester, find.textContaining('safety', findRichText: true).first);
    await tester.enterText(find.byType(TextField), 'to be safe ');
    await tap(tester, find.text(amina));
    expect(env.store.rootNote(env.repo.rootByLetters('أمن')!), 'to be safe');
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('in the app: back closes the sheet, then the root page', (tester) async {
    final env = await ShotEnv.load(tester);
    await pumpShot(tester, MufradatApp(repo: env.repo, store: env.store), ShotSize.phone);
    await tap(tester, find.text('Library'));
    await tap(tester, find.text('Roots'));
    await tap(tester, find.text('safety, security, being free from fear'));
    expect(find.byType(RootPage), findsOneWidget);
    await tap(tester, find.text('to be felt secure'));
    expect(find.byType(WordPanel), findsOneWidget);
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.byType(WordPanel), findsNothing);
    expect(find.byType(RootPage), findsOneWidget);
    await tap(
      tester,
      find.byWidgetPredicate((w) => w is AppIcon && w.icon == AppIcons.chevronLeft),
    );
    expect(find.byType(RootPage), findsNothing);
    expect(find.text('My roots'), findsOneWidget);
    await undoBarGone(tester);
  });

  /// The page in a window [width] wide, with the store as [prepare] leaves it.
  Future<ShotEnv> pumpAt(
    WidgetTester tester,
    double width,
    Widget Function(QuranRepo repo) page, {
    void Function(ShotEnv env)? prepare,
  }) async {
    final env = await ShotEnv.load(tester);
    prepare?.call(env);
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = Size(width, 844);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      AppFrame(
        key: UniqueKey(),
        repo: env.repo,
        store: env.store,
        nav: RecordingAppNav(tab: AppTab.library),
        child: page(env.repo),
      ),
    );
    await settle(tester);
    return env;
  }

  RootPage rootPage(QuranRepo repo, String letters) => RootPage(root: repo.rootByLetters(letters)!);

  bool isCut(WidgetTester tester, String text) => tester
      .renderObject<RenderParagraph>(
        find.descendant(of: find.text(text), matching: find.byType(RichText)),
      )
      .didExceedMaxLines;

  testWidgets('the root page says what the root means in the Quran, unless he guesses', (
    tester,
  ) async {
    const summary = 'In the Quran: believed, a believer, faith';
    await pumpAt(tester, 390, (repo) => rootPage(repo, 'أمن'));
    expect(find.text(summary), findsOneWidget);
    await pumpAt(
      tester,
      390,
      (repo) => RootPage(root: repo.rootByLetters('أمن')!, from: repo.lemmaByKey('أَمِنَ|أمن')),
    );
    expect(find.textContaining('In the Quran'), findsNothing);
    // Nor after he has opened it, when the page would jump.
    await tap(tester, find.text('· · ·'));
    expect(find.textContaining('In the Quran'), findsNothing);
  });

  testWidgets('the filters are two rows whatever the counts', (tester) async {
    for (final width in [360.0, 390.0]) {
      for (final words in [60, 200]) {
        await pumpAt(
          tester,
          width,
          (_) => const LibraryScreen(),
          prepare: (env) {
            for (final lemma in env.repo.lemmas.where((l) => l.hasFamily).take(words)) {
              env.store.collect(lemma);
            }
          },
        );
        final tops = {
          for (final chip in find.byType(AppChip).evaluate())
            tester.getTopLeft(find.byWidget(chip.widget)).dy,
        };
        expect(tops, hasLength(2), reason: '$words words at $width');
        await tester.ensureVisible(find.text('Meaning'));
        await settle(tester);
        final meaning = tester.getRect(find.widgetWithText(AppChip, 'Meaning'));
        expect(meaning.right, lessThanOrEqualTo(width), reason: '$words words at $width');
        // A little above the chip counts too.
        await tester.tapAt(meaning.topCenter - const Offset(0, 3));
        await settle(tester);
        expect(tester.widget<AppChip>(find.widgetWithText(AppChip, 'Meaning')).selected, isTrue);
      }
    }
  });

  testWidgets('a meaning is cut only when the row is full', (tester) async {
    for (final width in [360.0, 390.0]) {
      await pumpAt(tester, width, (repo) => rootPage(repo, 'غضب'));
      if (width == 390) expect(isCut(tester, 'one who earned wrath'), isFalse);
      await pumpAt(tester, width, (repo) => rootPage(repo, 'أمن'));
      expect(isCut(tester, 'to be felt secure'), isFalse, reason: '$width');
      // The notes about a verb with two entries and places in two families.
      await pumpAt(tester, width, (repo) => rootPage(repo, 'غني'));
      expect(isCut(tester, 'verb · listed twice'), isFalse, reason: '$width');
      expect(isCut(tester, 'verb · 4 places are family I'), isFalse, reason: '$width');
      expect(isCut(tester, 'the one who avails'), isFalse, reason: '$width');
      expect(tester.getTopRight(find.text('15×')).dx, tester.getTopRight(find.text('2×')).dx);
    }
  });

  testWidgets('two words of the Library that look alike say so', (tester) async {
    // Under each other from 360 on, in columns on a wide window.
    for (final width in [360.0, 390.0, 1280.0]) {
      await pumpAt(
        tester,
        width,
        (_) => const LibraryScreen(),
        prepare: (env) {
          final books = env.repo
              .lemmasOfRoot(env.repo.rootByLetters('كتب')!)
              .where((l) => l.text == 'كِتاب')
              .toList();
          expect(books, hasLength(2));
          books.forEach(env.store.collect);
        },
      );
      await tester.enterText(find.byType(TextField), 'كتاب');
      await settle(tester);
      final note = find.text('noun · listed twice');
      expect(note, findsNWidgets(2), reason: '$width');
      final lines = find.descendant(of: note, matching: find.byType(RichText));
      for (final line in tester.renderObjectList<RenderParagraph>(lines)) {
        expect(line.didExceedMaxLines, isFalse, reason: '$width');
      }
    }
  });

  testWidgets('figures and label of a root take one line each', (tester) async {
    for (final width in [360.0, 390.0]) {
      for (final letters in ['أمن', 'قول', 'غني', 'غضب', 'زلزل', 'كون']) {
        await pumpAt(tester, width, (repo) => rootPage(repo, letters));
        final reason = '$letters at $width';
        final uses = find.textContaining('uses', findRichText: true).first;
        final known = find.textContaining(RegExp('^Root (not )?known')).first;
        expect(tester.getCenter(known).dy, closeTo(tester.getCenter(uses).dy, 1), reason: reason);
        final label = find.textContaining(RegExp(r'^What .* to you$'));
        expect(tester.getSize(label).height, 20, reason: reason);
      }
    }
  });

  testWidgets('the list is at most 760 wide, in the middle', (tester) async {
    for (final (width, left) in [(1122.0, 0.0), (1920.0, WindowClass.listPaneWidth)]) {
      await pumpAt(tester, width, (_) => const LibraryScreen());
      final row = tester.getRect(find.byType(WordRow).first);
      final right = width == 1920 ? width - WindowClass.expanded.wordPaneWidth : width;
      expect(row.width, 760 + 2 * rowOutset);
      expect(row.center.dx, (left + right) / 2);
    }
  });

  testWidgets('a hidden Library is not built until it is shown again', (tester) async {
    final env = await ShotEnv.load(tester);
    await pumpShot(tester, MufradatApp(repo: env.repo, store: env.store), ShotSize.phone);
    await tap(tester, find.text('Library'));
    String summary() => tester
        .widget<Text>(find.textContaining(RegExp(r'^\d+ words from'), skipOffstage: false))
        .data!;
    final before = summary();
    await tap(tester, find.text('Read'));
    env.store.collect(env.repo.lemmaByKey('أَمِنَ|أمن')!);
    await settle(tester);
    expect(summary(), before);
    await tap(tester, find.text('Library'));
    expect(summary(), isNot(before));
  });

  Finder rowOf(Lemma lemma) => find.byKey(ValueKey(lemma.id));

  Future<void> scrollTo(WidgetTester tester, Lemma lemma) async {
    await tester.dragUntilVisible(
      rowOf(lemma),
      find.byType(CustomScrollView),
      const Offset(0, -150),
    );
    await tester.ensureVisible(rowOf(lemma));
    await settle(tester);
  }

  bool isLit(WidgetTester tester, Lemma lemma) => tester
      .widgetList<Tappable>(find.descendant(of: rowOf(lemma), matching: find.byType(Tappable)))
      .any((t) => t.selected);

  testWidgets('a row shows the tap at once, also while its surah loads', (tester) async {
    // Yusuf is large enough to be read on another isolate.
    late Word word;
    final env = await pumpAt(tester, 390, (_) => const LibraryScreen());
    await tester.runAsync(() async {
      await env.repo.warmUp();
      word = env.repo.lemmas
          .map((lemma) => env.repo.firstWordIfReady(lemma)!)
          .firstWhere((word) => word.loc.surah == 12);
    });
    final lemma = env.repo.lemmaOf(word)!;
    env.store.collect(lemma, at: word.loc);
    await settle(tester);
    await scrollTo(tester, lemma);
    expect(env.repo.surahIfLoaded(12), isNull);
    await tester.tap(rowOf(lemma));
    await tester.pump();
    expect(isLit(tester, lemma), isTrue);
    expect(find.byType(WordPanel), findsNothing);
    // A second tap takes it back, and nothing opens when the surah is there.
    await tester.tap(rowOf(lemma));
    await tester.pump();
    expect(isLit(tester, lemma), isFalse);
    for (var i = 0; i < 50 && env.repo.surahIfLoaded(12) == null; i++) {
      await settle(tester);
    }
    await settle(tester);
    expect(find.byType(WordPanel), findsNothing);
    expect(env.repo.surahIfLoaded(12), isNotNull);
    // Now it is in memory: row and sheet in the same frame.
    await tester.tap(rowOf(lemma));
    await tester.pump();
    expect(isLit(tester, lemma), isTrue);
    expect(find.byType(WordPanel), findsOneWidget);
    await settle(tester);
  });

  testWidgets('a word of a root page opens in the frame after the tap', (tester) async {
    final env = await ShotEnv.load(tester);
    await tester.runAsync(env.repo.warmUp);
    // Its surah is not in memory, and is not needed.
    final lemma = env.repo.lemmas.firstWhere(
      (l) => l.hasRoot && env.repo.firstWordIfReady(l)!.loc.surah == 18,
    );
    expect(env.repo.surahIfLoaded(18), isNull);
    await pumpAt(tester, 390, (repo) => RootPage(root: repo.rootOf(lemma)!));
    await tester.ensureVisible(rowOf(lemma));
    await settle(tester);
    await tester.tap(rowOf(lemma));
    await tester.pump();
    expect(isLit(tester, lemma), isTrue);
    expect(find.byType(WordPanel), findsOneWidget);
    await settle(tester);
  });

  testWidgets('a saved place that holds another word is passed over', (tester) async {
    late Lemma lemma;
    await pumpAt(
      tester,
      800,
      (_) => const LibraryScreen(),
      prepare: (env) {
        lemma = env.repo.lemmaByKey('أَمِنَ|أمن')!;
        env.store.collect(lemma, at: const WordLoc(2, 3, 8)); // يُنفِقُونَ
      },
    );
    await scrollTo(tester, lemma);
    await tester.tap(rowOf(lemma));
    await settle(tester);
    expect(isLit(tester, lemma), isTrue);
    expect(tester.widget<WordPanel>(find.byType(WordPanel)).controller.lemma, lemma);
  });

  testWidgets('dragging the sheet leaves the list alone and gives it room', (tester) async {
    for (final (page, row, type) in <(Widget Function(QuranRepo), String, Type)>[
      ((_) => const LibraryScreen(), 'he spent', WordRow),
      ((repo) => rootPage(repo, 'أمن'), amina, RootGroupView),
    ]) {
      await pumpAt(tester, 390, page);
      final rows = find.byType(type, skipOffstage: false).first;
      double end() => Scrollable.of(tester.element(rows)).position.maxScrollExtent;
      final closed = end();
      await tap(tester, find.text(row));
      final before = tester.widget(rows);
      final open = end();
      expect(open, greaterThan(closed + 300));
      await tester.dragFrom(const Offset(195, 844 * 0.44 + 12), const Offset(0, -200));
      await settle(tester);
      expect(end(), greaterThan(open + 100));
      expect(tester.widget(rows), same(before));
    }
  });

  testWidgets('back closes the word pane before it leaves the page', (tester) async {
    final env = await ShotEnv.load(tester);
    await pumpShot(tester, MufradatApp(repo: env.repo, store: env.store), ShotSize.tablet);
    Future<void> back() async {
      await tester.binding.handlePopRoute();
      await settle(tester);
    }

    await tap(tester, find.text('Library'));
    await tap(tester, find.text('he spent'));
    expect(find.byType(WordPanel), findsOneWidget);
    await back();
    expect(find.byType(WordPanel), findsNothing);
    expect(find.text('My words'), findsOneWidget);

    await tap(tester, find.text('Roots'));
    await tap(tester, find.text('safety, security, being free from fear'));
    await tap(tester, find.text(amina));
    expect(find.byType(WordPanel), findsOneWidget);
    await back();
    expect(find.byType(WordPanel), findsNothing);
    expect(find.byType(RootPage), findsOneWidget);
    await back();
    expect(find.byType(RootPage), findsNothing);
    await back();
    expect(find.text('My roots'), findsNothing); // Read
    await undoBarGone(tester);
  });

  testWidgets('back leaves the desktop Library, where the pane always is', (tester) async {
    final env = await ShotEnv.load(tester);
    await pumpShot(tester, MufradatApp(repo: env.repo, store: env.store), ShotSize.desktop);
    await tap(tester, find.text('Library'));
    await tap(tester, find.text('he spent'));
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.text('My words'), findsNothing);
  });

  testWidgets('a group outside the ten families takes at most two lines', (tester) async {
    for (final letters in ['وسوس', 'طمأن', 'شمز']) {
      await pump(tester, (repo) => RootPage(root: repo.rootByLetters(letters)!));
      for (final size in [
        const Size(360, 780), const Size(448, 998), const Size(834, 1194), //
        const Size(1194, 834), const Size(1440, 900),
      ]) {
        tester.view.physicalSize = size * tester.view.devicePixelRatio;
        await settle(tester, frames: 4);
        final title = tester.renderObject<RenderParagraph>(find.text('Outside the ten families'));
        final lines = title.getBoxesForSelection(
          const TextSelection(baseOffset: 0, extentOffset: 24),
        );
        expect({for (final box in lines) box.top}.length, lessThanOrEqualTo(2), reason: '$size');
        expect(tester.takeException(), isNull, reason: '$letters at $size');
      }
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('nothing overflows at any width or text size', (tester) async {
    for (final page in <Widget Function(QuranRepo)>[
      (_) => const LibraryScreen(),
      (repo) => RootPage(root: repo.rootByLetters('أمن')!),
    ]) {
      final env = await ShotEnv.load(tester);
      for (final size in const [
        Size(320, 640), Size(599, 800), Size(700, 400), Size(760, 900), //
        Size(1000, 700), Size(1280, 720), Size(1440, 900),
      ]) {
        for (final scale in [1.0, 1.3]) {
          tester.view
            ..devicePixelRatio = 1
            ..physicalSize = size;
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          await tester.pumpWidget(
            AppFrame(key: UniqueKey(), repo: env.repo, store: env.store, child: page(env.repo)),
          );
          await settle(tester, frames: 2);
          expect(tester.takeException(), isNull, reason: '$size at $scale');
        }
      }
    }
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  });

  // ------------------------------------------------------- closing the pane

  Finder closeButton() => find.bySemanticsLabel('Close word');

  testWidgets('a pane that can be closed has a cross, at every width and text size', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (final (page, row, widths) in <(Widget Function(QuranRepo), String, List<double>)>[
      ((_) => const LibraryScreen(), 'he spent', [760, 834, 1000, 1194, 1279]),
      ((r) => rootPage(r, 'أمن'), amina, [760, 834, 1000, 1194, 1280, 1440]),
    ]) {
      for (final width in widths) {
        for (final scale in [1.0, 1.3]) {
          final reason = '$row, $width at $scale';
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          await pumpAt(tester, width, page);
          expect(closeButton(), findsNothing, reason: reason);
          await tap(tester, find.text(row).first);
          expect(closeButton(), findsOneWidget, reason: reason);
          final cross = tester.getRect(closeButton());
          expect(cross.width, greaterThanOrEqualTo(44), reason: reason);
          expect(cross.height, greaterThanOrEqualTo(44), reason: reason);
          final pane = tester.getRect(find.byType(WordPanel));
          expect(pane.right - cross.right, inInclusiveRange(0, 12), reason: reason);
          expect(cross.top - pane.top, inInclusiveRange(0, 12), reason: reason);
          // Clear of the headword.
          final head = find.descendant(
            of: find.byType(WordPanel),
            matching: find.byType(ArabicText),
          );
          expect(
            tester.getRect(head.first).top,
            greaterThanOrEqualTo(cross.bottom - 0.01),
            reason: reason,
          );
          await tap(tester, closeButton());
          expect(find.byType(WordPanel), findsNothing, reason: reason);
          expect(tester.takeException(), isNull, reason: reason);
        }
      }
    }
    semantics.dispose();
  });

  testWidgets('no cross on the sheet, nor where the pane always is', (tester) async {
    Finder cross() => find.descendant(
      of: find.byType(WordPanel),
      matching: find.byWidgetPredicate((w) => w is AppIcon && w.icon == AppIcons.cross),
    );
    for (final width in [390.0, 700.0, 1280.0, 1440.0]) {
      await pumpAt(tester, width, (_) => const LibraryScreen());
      await tap(tester, find.text('he spent'));
      expect(find.byType(WordPanel), findsOneWidget);
      expect(cross(), findsNothing, reason: '$width');
    }
    final env = await ShotEnv.load(tester);
    await pumpShot(tester, MufradatApp(repo: env.repo, store: env.store), ShotSize.tablet);
    expect(find.byType(WordPanel), findsOneWidget); // Read
    expect(cross(), findsNothing);
  });

  testWidgets('editing a note leaves the cross and the first line where they are', (tester) async {
    final semantics = tester.ensureSemantics();
    final env = await pumpAt(tester, 834, (_) => const LibraryScreen());
    await tap(tester, find.text('he spent'));
    final first = find.descendant(of: find.byType(WordPanel), matching: find.byType(ArabicText));
    final before = (tester.getRect(closeButton()), tester.getRect(first.first));
    await tap(tester, find.bySemanticsLabel('Add how it morphed'));
    expect(
      find.descendant(of: find.byType(WordPanel), matching: find.byType(TextField)),
      findsOneWidget,
    );
    expect((tester.getRect(closeButton()), tester.getRect(first.first)), before);
    // Closing saves, as every other way out does.
    await tester.enterText(
      find.descendant(of: find.byType(WordPanel), matching: find.byType(TextField)),
      'to run out',
    );
    await tap(tester, closeButton());
    expect(find.byType(WordPanel), findsNothing);
    expect(env.store.entryOf(env.repo.lemmaByKey('أَنفَقَ|نفق')!)!.note, 'to run out');
    semantics.dispose();
  });

  testWidgets('in a low window the cross scrolls with the pane', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpAt(tester, 834, (_) => const LibraryScreen());
    await tap(tester, find.text('he spent'));
    final panel = find.byType(WordPanel);
    final top = tester.getRect(closeButton()).top;
    await tester.drag(
      find.descendant(of: panel, matching: find.text('Breakdown')),
      const Offset(0, -200),
    );
    await settle(tester);
    expect(tester.getRect(closeButton()).top, top); // always at hand

    tester.view.physicalSize = const Size(834, 400);
    await settle(tester);
    await tester.dragFrom(tester.getCenter(panel), const Offset(0, 600));
    await settle(tester);
    final low = tester.getRect(closeButton()).top;
    await tester.dragFrom(tester.getCenter(panel), const Offset(0, -30));
    await settle(tester);
    expect(tester.getRect(closeButton()).top, lessThan(low));
    semantics.dispose();
  });

  testWidgets('the cross by keyboard and mouse', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpAt(tester, 834, (_) => const LibraryScreen());
    await tap(tester, find.text('he spent'));
    bool inPanel() {
      final context = FocusManager.instance.primaryFocus?.context;
      return context?.findAncestorWidgetOfExactType<WordPanel>() != null;
    }

    for (var i = 0; i < 60 && !inPanel(); i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
    }
    // The first stop in the pane is the cross.
    expect(inPanel(), isTrue);
    expect(
      FocusManager.instance.primaryFocus!.context!
          .findAncestorWidgetOfExactType<Tappable>()!
          .semanticLabel,
      'Close word',
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await settle(tester);
    expect(find.byType(WordPanel), findsNothing);
    // The keyboard goes on in the list, not at the start of the page.
    expect(
      FocusManager.instance.primaryFocus!.context!.findAncestorWidgetOfExactType<WordRow>(),
      isNotNull,
    );

    await tap(tester, find.byType(WordRow).last);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(closeButton()));
    await tester.pump(const Duration(seconds: 1));
    await settle(tester);
    expect(find.text('Close word'), findsOneWidget);
    semantics.dispose();
  });

  FocusNode focus() => FocusManager.instance.primaryFocus!;
  bool isIn<T extends Widget>() => focus().context!.findAncestorWidgetOfExactType<T>() != null;

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await tester.pump();
  }

  testWidgets('Escape closes a word that was opened by mouse or touch', (tester) async {
    for (final size in ShotSize.values) {
      for (final kind in [PointerDeviceKind.mouse, PointerDeviceKind.touch]) {
        final env = await ShotEnv.load(tester);
        await pumpShot(
          tester,
          MufradatApp(key: UniqueKey(), repo: env.repo, store: env.store),
          size,
        );
        await tap(tester, find.text('Library'));
        final open = find.byWidgetPredicate((w) => w is WordPanel && w.controller.word != null);
        Future<void> openAndEscape(String gloss) async {
          await tester.tap(find.text(gloss).hitTestable().first, kind: kind);
          await settle(tester);
          expect(open, findsOneWidget, reason: '$gloss $size $kind');
          await press(tester, LogicalKeyboardKey.escape);
          await settle(tester);
          expect(open, findsNothing, reason: '$gloss $size $kind');
        }

        await openAndEscape('he spent');
        await openAndEscape('he spent');
        // From the search field, which lets go of the keyboard.
        await tester.enterText(find.byType(TextField), 'spent');
        await settle(tester);
        await openAndEscape('he spent');
        await tap(tester, find.text('Roots'));
        await tester.enterText(find.byType(TextField), '');
        await settle(tester);
        await tap(tester, find.text('safety, security, being free from fear'));
        await openAndEscape(amina);
        await undoBarGone(tester);
      }
    }
  });

  testWidgets('Escape closes the open word after a visit to another tab', (tester) async {
    // Not on a phone, where the sheet covers the tabs.
    for (final size in [ShotSize.tablet, ShotSize.tabletLandscape, ShotSize.desktop]) {
      final env = await ShotEnv.load(tester);
      await pumpShot(tester, MufradatApp(key: UniqueKey(), repo: env.repo, store: env.store), size);
      Lemma? open() => tester
          .widgetList<WordPanel>(find.byType(WordPanel).hitTestable())
          .firstOrNull
          ?.controller
          .lemma;
      Future<void> tab(String name) => tap(tester, find.text(name).hitTestable().last);
      Future<void> leaveAndComeBack() async {
        final before = open();
        expect(before, isNotNull, reason: '$size');
        await tab('Dictionary');
        await tab('Library');
        expect(open(), before, reason: '$size');
      }

      await tab('Library');
      await tap(tester, find.text('he spent'));
      await leaveAndComeBack();
      await press(tester, LogicalKeyboardKey.escape);
      await settle(tester);
      expect(open(), isNull, reason: '$size');

      // A page on top of the Library, with a word open on each.
      await tap(tester, find.text('believed'));
      final below = open();
      await tap(tester, find.textContaining('879×').hitTestable().first);
      expect(find.byType(RootPage), findsOneWidget);
      await tap(tester, find.text(amina).hitTestable().first);
      await leaveAndComeBack();
      await press(tester, LogicalKeyboardKey.escape);
      await settle(tester);
      expect(open(), isNull, reason: '$size');
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(open(), below, reason: '$size');
      await press(tester, LogicalKeyboardKey.escape);
      await settle(tester);
      expect(open(), isNull, reason: '$size');

      // With no word open the page does not ask for the keyboard.
      await tab('Dictionary');
      await tab('Library');
      expect(focus().debugLabel, isNot('page with words'));
      await undoBarGone(tester);
    }
  });

  testWidgets('Escape saves a note, and then closes the word', (tester) async {
    final semantics = tester.ensureSemantics();
    final env = await pumpAt(tester, 834, (_) => const LibraryScreen());
    await tap(tester, find.text('he spent'));
    await tap(tester, find.bySemanticsLabel('Add how it morphed'));
    final field = find.descendant(of: find.byType(WordPanel), matching: find.byType(TextField));
    await tester.enterText(field, 'to run out');
    await press(tester, LogicalKeyboardKey.escape);
    await settle(tester);
    expect(field, findsNothing);
    expect(find.byType(WordPanel), findsOneWidget);
    expect(env.store.entryOf(env.repo.lemmaByKey('أَنفَقَ|نفق')!)!.note, 'to run out');
    await press(tester, LogicalKeyboardKey.escape);
    await settle(tester);
    expect(find.byType(WordPanel), findsNothing);
    semantics.dispose();
  });

  testWidgets('after closing from inside the pane the focus is on the row it came from', (
    tester,
  ) async {
    /// Tabs to the cross, or to what stands [after] it in the pane.
    Future<void> tabIntoPane({int after = 0}) async {
      for (var i = 0; i < 200 && !isIn<WordPanel>(); i++) {
        await press(tester, LogicalKeyboardKey.tab);
      }
      expect(isIn<WordPanel>(), isTrue);
      for (var i = 0; i < after; i++) {
        await press(tester, LogicalKeyboardKey.tab);
      }
    }

    // A list so long that the row is gone when the focus reaches the pane.
    await pumpAt(
      tester,
      1000,
      (_) => const LibraryScreen(),
      prepare: (env) => env.repo.lemmas.where((l) => l.hasRoot).take(80).forEach(env.store.collect),
    );
    final position = tester
        .state<ScrollableState>(
          find.descendant(of: find.byType(CustomScrollView), matching: find.byType(Scrollable)),
        )
        .position;
    for (final key in [LogicalKeyboardKey.enter, LogicalKeyboardKey.escape]) {
      for (var i = 0; i < 40 && !isIn<WordRow>(); i++) {
        await press(tester, LogicalKeyboardKey.tab);
      }
      await press(tester, LogicalKeyboardKey.tab);
      final row = focus().context!.findAncestorWidgetOfExactType<WordRow>()!;
      await press(tester, LogicalKeyboardKey.enter);
      await settle(tester);
      expect(find.byType(WordPanel), findsOneWidget);
      await tabIntoPane(after: key == LogicalKeyboardKey.enter ? 0 : 1);
      expect(position.pixels, greaterThan(3000));
      expect(rowOf(row.entry.lemma), findsNothing);
      await press(tester, key);
      await settle(tester);
      expect(find.byType(WordPanel), findsNothing);
      expect(
        focus().context!.findAncestorWidgetOfExactType<WordRow>()?.entry.lemma,
        row.entry.lemma,
      );
      final list = tester.getRect(find.byType(CustomScrollView));
      final shown = tester.getRect(rowOf(row.entry.lemma));
      expect(shown.top, greaterThanOrEqualTo(list.top));
      expect(shown.bottom, lessThanOrEqualTo(list.bottom));
      focus().unfocus();
      await tester.pump();
    }

    // The root page, opened there with the mouse.
    await pumpAt(tester, 834, (repo) => rootPage(repo, 'أمن'));
    await tester.ensureVisible(find.text(amina));
    await tester.tap(find.text(amina), kind: PointerDeviceKind.mouse);
    await settle(tester);
    await tabIntoPane();
    await press(tester, LogicalKeyboardKey.enter);
    await settle(tester);
    expect(find.byType(WordPanel), findsNothing);
    final around = find.byElementPredicate((e) => e == focus().context);
    expect(find.descendant(of: around, matching: find.text(amina)), findsOneWidget);
    expect(tester.getRect(find.text(amina)).bottom, lessThan(844));
  });

  testWidgets('the title is never cut, and stands clear of Words and Roots', (tester) async {
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (final (width, opens, scale, whole) in [
      (760.0, true, 1.3, false),
      (768.0, true, 1.3, false),
      (834.0, true, 1.3, true),
      (320.0, false, 1.15, false),
      (320.0, false, 1.3, false),
      (360.0, false, 1.0, true),
      (390.0, false, 1.3, true),
      (834.0, false, 1.0, true),
    ]) {
      final reason = '$width at $scale';
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      await pumpAt(
        tester,
        width,
        // Beside the rail, as in the app.
        (_) => Padding(
          padding: EdgeInsets.only(left: width < 600 ? 0 : WindowClass.railWidth),
          child: const LibraryScreen(),
        ),
      );
      if (opens) await tap(tester, find.text('he spent'));
      final title = find.text('My words');
      final text = tester.renderObject<RenderParagraph>(
        find.descendant(of: title, matching: find.byType(RichText)),
      );
      expect(text.size.width, greaterThanOrEqualTo(text.getMaxIntrinsicWidth(36)), reason: reason);
      final shown = tester.getRect(title);
      expect(shown.height, whole ? text.size.height : lessThan(36 * scale), reason: reason);
      expect(shown.height, greaterThan(23), reason: reason);
      final views = tester.getRect(find.byType(SegmentedControl<LibraryView>));
      expect(views.left - shown.right, greaterThanOrEqualTo(12), reason: reason);
    }
  });

  // ------------------------------------------------------------ the Arabic font

  testWidgets('in Madinah dictionary words change their font, roots do not', (tester) async {
    final env = await ShotEnv.load(tester, font: ArabicFont.madinah);
    final script = env.repo.scriptIfLoaded(ArabicFont.madinah)!;
    for (final width in [390.0, 1440.0]) {
      Future<void> show(Widget page) async {
        tester.view
          ..devicePixelRatio = 1
          ..physicalSize = Size(width, 844);
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          AppFrame(
            key: UniqueKey(),
            repo: env.repo,
            store: env.store,
            nav: RecordingAppNav(tab: AppTab.library),
            child: page,
          ),
        );
        await settle(tester);
      }

      await show(const LibraryScreen());
      final rows = tester.widgetList<WordRow>(find.byType(WordRow)).toList();
      expect(rows, hasLength(greaterThan(5)));
      expectDrawnIn(script, tester, [for (final r in rows) script.spell(r.entry.lemma.text)]);
      await tap(tester, find.text('Roots'));
      expectDrawnIn(script, tester, []);

      final root = env.repo.rootByLetters('أمن')!;
      await show(RootPage(root: root));
      expectDrawnIn(script, tester, [
        for (final lemma in env.repo.lemmasOfRoot(root)) script.spell(lemma.text),
        for (final group in rootGroups(env.repo, root))
          if (group.family case final family?) script.spell(family.perfect),
      ]);
    }
    // The message too.
    final semantics = tester.ensureSemantics();
    final lemma = env.repo.lemmaByKey('أَمِنَ|أمن')!;
    await tap(tester, find.bySemanticsLabel('Collect ${lemma.text}'));
    final bar = tester.widget<RichText>(find.textContaining('Collected', findRichText: true));
    final word = script.spell(lemma.text);
    final spans = <TextSpan>[];
    bar.text.visitChildren((span) {
      spans.add(span as TextSpan);
      return true;
    });
    final drawn = spans.where((span) => span.text == word.text).single;
    expect(drawn.style!.fontFamily, script.font.family);
    semantics.dispose();
    await undoBarGone(tester);
  });

  testWidgets('rows are as high in Madinah as in Amiri, the words on the same line', (
    tester,
  ) async {
    Future<List<Object>> places(ArabicFont font, double width, bool isRoot) async {
      final env = await ShotEnv.load(tester, font: font);
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = Size(width, 844);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        AppFrame(
          key: UniqueKey(),
          repo: env.repo,
          store: env.store,
          child: isRoot ? rootPage(env.repo, 'أمن') : const LibraryScreen(),
        ),
      );
      await settle(tester);
      return [
        for (final word in find.byType(ArabicWord).evaluate())
          () {
            final rect = tester.getRect(find.byWidget(word.widget));
            return (word.widget.toString(), rect.right, rect.top, rect.bottom);
          }(),
        for (final mark in find.byType(FlagMark).evaluate())
          tester.getRect(find.byWidget(mark.widget)),
      ];
    }

    for (final width in [360.0, 834.0, 1440.0]) {
      for (final isRoot in [false, true]) {
        final amiri = await places(ArabicFont.amiri, width, isRoot);
        expect(amiri, hasLength(greaterThan(10)));
        // Family patterns stand beside their numeral, so only their right edge
        // differs.
        Object line(Object place) => place is (String, double, double, double)
            ? (place.$3, place.$4, isRoot ? null : place.$2)
            : place;
        expect(
          (await places(ArabicFont.madinah, width, isRoot)).map(line),
          amiri.map(line),
          reason: '$width $isRoot',
        );
      }
    }
  });

  testWidgets('the columns of a root page are measured again in another font', (tester) async {
    for (final letters in ['ضعف', 'غني']) {
      List<Rect> counts() => [
        for (final e in find.textContaining('×').evaluate())
          tester.getRect(find.byWidget(e.widget)),
      ];
      List<double> glosses() => [
        for (final e in find.byType(LemmaColumn).evaluate())
          tester.getRect(find.byWidget(e.widget)).left,
      ];
      final env = await pumpAt(tester, 360, (repo) => rootPage(repo, letters));
      final amiri = glosses();
      await tester.runAsync(() => env.repo.script(ArabicFont.madinah));
      env.store.updateSettings((s) => s.copyWith(arabicFont: ArabicFont.madinah));
      await settle(tester);
      final after = [counts(), glosses()];
      // As on a page that was in Madinah from the start.
      await tester.pumpWidget(
        AppFrame(
          key: UniqueKey(),
          repo: env.repo,
          store: env.store,
          child: rootPage(env.repo, letters),
        ),
      );
      await settle(tester);
      expect(after, [counts(), glosses()], reason: letters);
      if (letters == 'ضعف') expect(glosses(), isNot(amiri));
      expect(glosses().toSet(), hasLength(1), reason: 'one column');
      env.store.updateSettings((s) => s.copyWith(arabicFont: ArabicFont.amiri));
      await settle(tester);
    }
  });

  // ------------------------------------------------ search in the whole Quran

  /// The Library with search data that comes when the test says so.
  Future<_SlowSearch> pumpSlow(
    WidgetTester tester, {
    void Function(UserStore store)? prepare,
  }) async {
    final env = await ShotEnv.load(tester);
    final files = _SlowSearch();
    final repo = (await tester.runAsync(() => QuranRepo.load(bundle: files)))!;
    prepare?.call(env.store);
    await pumpShot(
      tester,
      AppFrame(
        repo: repo,
        store: env.store,
        nav: RecordingAppNav(tab: AppTab.library),
        child: const LibraryScreen(),
      ),
      ShotSize.phone,
    );
    return files;
  }

  testWidgets('the search data loads with the first focus, not before', (tester) async {
    final repo = await pumpSlow(tester);
    expect(repo.asked, 0);
    await tap(tester, find.text('Remembered'));
    await tap(tester, find.text('All'));
    expect(repo.asked, 0);
    await tap(tester, find.byType(TextField));
    expect(repo.asked, 1);
    // Until it is there: what the rows show.
    await tester.enterText(find.byType(TextField), 'spent');
    await settle(tester);
    expect(find.text('he spent'), findsOneWidget);
    // Nothing found is not the last word yet.
    await tester.enterText(find.byType(TextField), 'spend');
    await settle(tester);
    expect(find.text('he spent'), findsNothing);
    expect(find.text('No words match.'), findsNothing);
    expect(repo.asked, 1);
    await repo.finish(tester);
    expect(find.text('he spent'), findsOneWidget);
    // The field kept its keyboard.
    expect(tester.testTextInput.hasAnyClients, isTrue);
  });

  testWidgets('if the search data cannot be loaded, the next letter tries again', (tester) async {
    final repo = await pumpSlow(tester);
    await tester.enterText(find.byType(TextField), 'spend');
    await settle(tester);
    repo.fail();
    await settle(tester);
    expect(find.text('No words match.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'spen');
    await settle(tester);
    expect(repo.asked, 2);
    await repo.finish(tester);
    expect(find.text('he spent'), findsOneWidget);
  });

  testWidgets('words found late do not move the list under a finger', (tester) async {
    late QuranRepo real;
    final index = (await tester.runAsync(() async {
      real = await QuranRepo.load();
      return real.loadSearchIndex();
    }))!;
    // In the glosses of many words, and more words mean it elsewhere.
    const search = LibraryFilter(search: 'in');
    late UserStore store;
    final repo = await pumpSlow(
      tester,
      prepare: (s) {
        store = s;
        for (final l in real.lemmas.take(1500)) {
          s.collect(l);
        }
      },
    );
    await tester.enterText(find.byType(TextField), search.search);
    await settle(tester);
    final early = filterWords(real, store.entries, search);
    final late_ = filterWords(real, store.entries, search, index: index);
    expect(early.length, greaterThan(20));
    expect(late_.length, greaterThan(early.length));

    final list = find.byType(CustomScrollView);
    final finger = await tester.startGesture(tester.getCenter(list));
    await finger.moveBy(const Offset(0, -30));
    // Far enough for new words above, whatever the data.
    await finger.moveBy(const Offset(0, -8000));
    await tester.pump();
    List<(int, double)> rows() => [
      for (final e in find.byType(WordRow).evaluate())
        (
          (e.widget as WordRow).entry.lemma.id,
          (e.renderObject! as RenderBox).localToGlobal(Offset.zero).dy,
        ),
    ];
    final during = rows();
    await repo.finish(tester);
    expect(rows(), during); // the finger is still down
    await finger.up();
    await settle(tester);
    // The new words are there, and the row at the top edge has not moved.
    final top = tester.getRect(list).top;
    final (id, y) = during.firstWhere((r) => r.$2 + 60 > top);
    expect(rows().firstWhere((r) => r.$1 == id).$2, moreOrLessEquals(y, epsilon: 1));
    final before = early.indexWhere((e) => e.lemma.id == id);
    expect(late_.indexWhere((e) => e.lemma.id == id), greaterThan(before));
    await undoBarGone(tester);
  });

  testWidgets('a row does not change under a finger before it is let go', (tester) async {
    final repo = (await tester.runAsync(QuranRepo.load))!;
    final files = await pumpSlow(
      tester,
      prepare: (store) => repo.lemmas.take(300).forEach(store.collect),
    );
    // The search data adds a word above the ones found without it.
    await tester.enterText(find.byType(TextField), 'give');
    await settle(tester);
    List<int> ids() => [
      for (final row in tester.widgetList<WordRow>(find.byType(WordRow))) row.entry.lemma.id,
    ];
    final before = ids();
    final finger = await tester.startGesture(tester.getCenter(find.byType(WordRow).first));
    await files.finish(tester);
    expect(ids(), before);
    await finger.cancel();
    await settle(tester);
    expect(ids(), isNot(before));
  });

  // ------------------------------------------------------------ empty library

  testWidgets('the empty Library leads to Settings to bring words back', (tester) async {
    final semantics = tester.ensureSemantics();
    const line = 'Used Mufradat before? Import your words in Settings.';
    final env = await ShotEnv.load(tester, empty: true);
    final nav = RecordingAppNav(tab: AppTab.library);
    await pumpShot(
      tester,
      AppFrame(repo: env.repo, store: env.store, nav: nav, child: const LibraryScreen()),
      ShotSize.phone,
    );
    final link = find.bySemanticsLabel(line);
    expect(link, findsOneWidget);
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    expect(
      tester.getRect(link).top,
      greaterThan(tester.getRect(find.text('Words you collect while reading appear here.')).bottom),
    );
    // The whole line, the question too.
    await tester.tap(find.textContaining('Used Mufradat before?'));
    await tester.tap(find.text('Import your words in Settings.'));
    expect(nav.calls, ['go settings', 'go settings']);

    // Gone with the first word, also when a filter finds nothing.
    env.store.collect(env.repo.lemmas.firstWhere((l) => !l.hasRoot));
    await settle(tester);
    expect(link, findsNothing);
    await tap(tester, find.text('Roots'));
    expect(find.text('Roots appear here once you collect a word.'), findsOneWidget);
    expect(link, findsNothing);
    semantics.dispose();
  });
}

/// The app's files, but the search data comes when the test says so.
class _SlowSearch extends CachingAssetBundle {
  int asked = 0;
  Completer<void> _gate = Completer();

  @override
  Future<ByteData> load(String key) async {
    if (key.endsWith('search.json')) {
      asked++;
      await (_gate = Completer()).future;
    }
    return rootBundle.load(key);
  }

  Future<void> finish(WidgetTester tester) async {
    _gate.complete();
    // It is read on another isolate.
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 600)));
    await settle(tester);
  }

  void fail() => _gate.completeError(StateError('no data'));
}
