import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/app.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/features/library/word_host.dart' show LemmaColumn;
import 'package:mufradat/features/revise/revise_screen.dart';
import 'package:mufradat/features/statistics/statistics_charts.dart';
import 'package:mufradat/features/statistics/statistics_page.dart';
import 'package:mufradat/features/statistics/study_figures.dart';
import 'package:mufradat/features/word/word_controller.dart';
import 'package:mufradat/features/word/word_panel.dart';
import 'package:mufradat/l10n/l10n.dart';
import 'package:mufradat/l10n/statistics.dart' show StatisticsText;
import 'package:mufradat/ui/shell/shell.dart';

import 'support/bangla.dart';
import 'support/shots.dart';

/// A store with six weeks of revision up to [shotNow]: 24 common words, some
/// often not known, two remembered, three never asked. Its clock stays at
/// [shotNow] afterwards. Also used by test/shots/statistics_test.dart.
Future<UserStore> studyHistory(WidgetTester tester, QuranRepo repo) async {
  var now = shotNow.subtract(const Duration(days: 42));
  late UserStore store;
  await tester.runAsync(() async {
    store = await UserStore.open(
      repo: repo,
      storage: MemoryStorage(),
      clock: () => now,
      autosave: false,
    );
  });
  final common = [...repo.lemmas]..sort((a, b) => b.count.compareTo(a.count));
  final words = common.where((l) => l.hasRoot).take(24).toList();
  for (final lemma in words) {
    store.collect(lemma);
  }
  for (var day = 0; day < 42; day++) {
    // Not every day, and more on some.
    if (day % 5 == 3 || day % 7 == 6) continue;
    now = DateTime(shotNow.year, shotNow.month, shotNow.day - 42 + day, 19);
    for (final entry in store.dueNow()) {
      final lemma = entry.lemma;
      final miss = (lemma.id + day) % 3 == 0 && words.indexOf(lemma) < 8;
      store.grade(lemma, root: true, family: !miss, meaning: !miss);
      if (miss) {
        now = now.add(const Duration(minutes: 12));
        store.grade(lemma, root: true, family: true, meaning: true);
        now = now.subtract(const Duration(minutes: 12));
      }
    }
  }
  store.setRemembered(words[20], true);
  store.setRemembered(words[21], true);
  now = shotNow;
  for (final lemma in common.where((l) => l.hasRoot).skip(24).take(3)) {
    store.collect(lemma);
  }
  return store;
}

/// A fresh store at [shotNow] with [words] common words collected.
Future<UserStore> freshStore(WidgetTester tester, QuranRepo repo, {int words = 5}) async {
  late UserStore store;
  await tester.runAsync(() async {
    store = await UserStore.open(
      repo: repo,
      storage: MemoryStorage(),
      clock: () => shotNow,
      autosave: false,
    );
  });
  final common = [...repo.lemmas]..sort((a, b) => b.count.compareTo(a.count));
  for (final lemma in common.take(words)) {
    store.collect(lemma);
  }
  return store;
}

Future<void> pumpPage(WidgetTester tester, QuranRepo repo, UserStore store, {Size? size}) async {
  await pumpShot(
    tester,
    AppFrame(repo: repo, store: store, child: const StatisticsPage()),
    ShotSize.phone,
  );
  if (size != null) {
    tester.view.physicalSize = size * tester.view.devicePixelRatio;
    await settle(tester);
  }
}

/// The real app on the Revise tab, with Statistics opened over it.
Future<void> openInApp(WidgetTester tester, QuranRepo repo, UserStore store, ShotSize size) async {
  await pumpShot(tester, MufradatApp(repo: repo, store: store), size);
  await tester.tap(find.text(l10n.common.revise).last);
  await settle(tester);
  Navigator.of(
    tester.element(find.byType(ReviseScreen)),
  ).push(instantRoute<void>((_) => const StatisticsPage()));
  await settle(tester);
}

Finder _inPage(Finder finder) => find.descendant(of: find.byType(StatisticsPage), matching: finder);

void main() {
  late QuranRepo repo;

  Future<void> load(WidgetTester tester) async => repo = (await ShotEnv.load(tester)).repo;

  group('layout', () {
    const widths = [320.0, 390.0, 448.0, 738.0, 762.0, 964.0, 1122.0, 1368.0];

    testWidgets('every width at scale 1 and 1.3, in one or two columns', (tester) async {
      await load(tester);
      final store = await studyHistory(tester, repo);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      for (final scale in [1.0, 1.3]) {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        for (final width in widths) {
          await pumpPage(tester, repo, store, size: Size(width, 900));
          final reason = '$width at $scale';
          expect(tester.takeException(), isNull, reason: reason);
          expectNothingCut(tester, within: find.byType(StatisticsPage));
          final side = switch (width) {
            >= 840 => (width - (width - 96).clamp(0, 880)) / 2,
            >= 600 => (width - (width - 80).clamp(0, 560)) / 2,
            _ => 20.0,
          };
          expect(tester.getTopLeft(find.text('In the Quran')).dx, side, reason: reason);
          final weeks = tester.getTopLeft(find.text('Last 4 weeks'));
          final known = tester.getTopLeft(find.text('What you know'));
          if (width >= 840) {
            expect(known.dy, weeks.dy, reason: reason);
            expect(known.dx, greaterThan(width / 2), reason: reason);
          } else {
            expect(known.dx, weeks.dx, reason: reason);
            expect(known.dy, greaterThan(weeks.dy), reason: reason);
          }
          // The blocks are all there, and the end of the page.
          await tester.scrollUntilVisible(
            find.text('All of this comes from what you marked yourself.'),
            300,
            scrollable: _inPage(find.byType(Scrollable)).first,
          );
          expect(find.text('How firm your words are'), findsOneWidget);
          expect(find.text('Worth another look'), findsOneWidget);
          expect(tester.takeException(), isNull, reason: reason);
        }
      }
    });

    testWidgets('the squares go under the text where it would be narrow', (tester) async {
      await load(tester);
      final store = await studyHistory(tester, repo);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      Future<bool> under(double width, double scale) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        await pumpPage(tester, repo, store, size: Size(width, 900));
        final squares = tester.getTopLeft(find.byType(QuranSquares));
        return squares.dy > tester.getBottomLeft(find.text('In the Quran')).dy + 60;
      }

      expect(await under(320, 1), isTrue);
      expect(await under(390, 1), isFalse);
      expect(await under(390, 1.3), isTrue);
      expect(await under(762, 1.3), isFalse);
    });

    testWidgets('the column beside the open pane', (tester) async {
      await load(tester);
      final store = await studyHistory(tester, repo);
      await openInApp(tester, repo, store, ShotSize.desktop);
      await tester.tap(_inPage(find.byType(LemmaColumn)).first);
      await settle(tester);
      expect(find.byType(WordPanel), findsOneWidget);
      expect(tester.takeException(), isNull);
      final weeks = tester.getTopLeft(find.text('Last 4 weeks'));
      final known = tester.getTopLeft(find.text('What you know'));
      expect(known.dy, weeks.dy, reason: 'two columns at 964');
      expectNothingCut(tester, within: find.byType(StatisticsPage));
    });
  });

  group('the blocks', () {
    testWidgets('numbers as the figures give them', (tester) async {
      final handle = tester.ensureSemantics();
      await load(tester);
      final store = await studyHistory(tester, repo);
      await pumpPage(tester, repo, store);
      final share = quranShare(store.entries);
      expect(find.text(_en.percentOf(share.known)), findsOneWidget);
      final weeks = LastWeeks.of(
        now: store.now,
        days: store.reviewDays(),
        firstDay: store.firstReviewDay,
      );
      expect(weeks.days, greaterThan(10));
      expect(find.text('You revised on ${weeks.days} days'), findsOneWidget);
      expect(find.text('${weeks.total} reviews'), findsOneWidget);
      expect(find.textContaining('When a word came back on a later day'), findsOneWidget);
      expect(find.textContaining('Counted since'), findsNothing);
      for (final (:flag, :known, :of) in flagTallies(store.entries)) {
        expect(find.bySemanticsLabel(_en.knownSpoken(flag, known, of)), findsOneWidget);
      }
      final counts = stageCounts(store.entries);
      expect(counts.values.fold(0, (a, b) => a + b), store.collectedCount);
      for (final MapEntry(key: stage, value: n) in counts.entries) {
        expect(find.bySemanticsLabel(_en.stageSpoken(stage, n)), findsOneWidget);
      }
      final look = worthAnotherLook(store.entries);
      expect(look, isNotEmpty);
      for (final entry in look) {
        expect(find.byKey(ValueKey(entry.lemma.id)), findsOneWidget);
      }
      handle.dispose();
    });

    testWidgets('a tap on the bars chooses a day, again or outside lets it go', (tester) async {
      await load(tester);
      final store = await studyHistory(tester, repo);
      await pumpPage(tester, repo, store);
      final weeks = LastWeeks.of(
        now: store.now,
        days: store.reviewDays(),
        firstDay: store.firstReviewDay,
      );
      final total = '${weeks.total} reviews';
      final chart = find.byType(DayBars);
      expect(tester.getSize(chart).height, greaterThanOrEqualTo(72));
      final box = tester.getRect(chart);
      // The last day, today.
      await tester.tapAt(Offset(box.right - 2, box.center.dy));
      await tester.pump();
      final today = store.reviewDays().last;
      final todayText = _en.dayReviews(weeks.dayAt(27), weeks.reviews[27]);
      expect(find.text(todayText), findsOneWidget, reason: '$today');
      expect(find.text(total), findsNothing);
      await tester.tapAt(Offset(box.right - 2, box.center.dy));
      await tester.pump();
      expect(find.text(total), findsOneWidget);
      // A day without reviews says so.
      final empty = weeks.reviews.indexOf(0);
      expect(empty, greaterThanOrEqualTo(0));
      await tester.tapAt(Offset(box.left + box.width / 28 * (empty + 0.5), box.center.dy));
      await tester.pump();
      expect(find.text(_en.dayReviews(weeks.dayAt(empty), 0)), findsOneWidget);
      expect(find.textContaining(': none'), findsOneWidget);
      await tester.tapAt(tester.getCenter(find.text('In the Quran')));
      await tester.pump();
      expect(find.text(total), findsOneWidget);
    });

    testWidgets('screen readers: a sentence for every chart', (tester) async {
      await load(tester);
      final store = await studyHistory(tester, repo);
      final handle = tester.ensureSemantics();
      await pumpPage(tester, repo, store);
      final share = quranShare(store.entries);
      final s = _en;
      expect(
        find.bySemanticsLabel(
          '${s.shareSpoken(s.percentOf(share.known))}\n${s.shareAll(s.percentOf(share.whole))}',
        ),
        findsOneWidget,
      );
      final weeks = LastWeeks.of(
        now: store.now,
        days: store.reviewDays(),
        firstDay: store.firstReviewDay,
      );
      expect(
        find.bySemanticsLabel(
          'You revised on ${weeks.days} of the last 28 days. ${weeks.total} reviews.',
        ),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel(RegExp(r'^Root, \d+ of \d+$')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp(r'^Settling, waits 1 or 2 weeks, ')), findsOneWidget);
      handle.dispose();
    });

    testWidgets('reduced motion: one pump shows the end', (tester) async {
      await load(tester);
      final store = await studyHistory(tester, repo);
      tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
        disableAnimations: true,
      );
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await tester.pumpWidget(AppFrame(repo: repo, store: store, child: const StatisticsPage()));
      await tester.pump();
      final squares = tester.widget<CustomPaint>(
        find.descendant(of: find.byType(QuranSquares), matching: find.byType(CustomPaint)),
      );
      final share = quranShare(store.entries);
      expect((squares.painter! as QuranSquaresPainter).shown, share.known);
      final bars = tester.widget<CustomPaint>(
        find.descendant(of: find.byType(DayBars), matching: find.byType(CustomPaint)),
      );
      expect((bars.painter! as DayBarsPainter).growth.value, 1);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('without reduced motion the charts grow once', (tester) async {
      await load(tester);
      final store = await studyHistory(tester, repo);
      await tester.pumpWidget(AppFrame(repo: repo, store: store, child: const StatisticsPage()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      QuranSquaresPainter painter() =>
          tester
                  .widget<CustomPaint>(
                    find.descendant(
                      of: find.byType(QuranSquares),
                      matching: find.byType(CustomPaint),
                    ),
                  )
                  .painter!
              as QuranSquaresPainter;
      final share = quranShare(store.entries);
      expect(painter().shown, lessThan(share.known));
      await tester.pump(const Duration(milliseconds: 400));
      expect(painter().shown, share.known);
    });
  });

  group('words on the page', () {
    for (final size in [ShotSize.phone, ShotSize.desktop]) {
      testWidgets('open hidden in the ${size.name == 'phone' ? 'sheet' : 'pane'}; back closes the '
          'word, back again the page', (tester) async {
        await load(tester);
        final store = await studyHistory(tester, repo);
        await openInApp(tester, repo, store, size);
        final entry = worthAnotherLook(store.entries).first;
        await tester.ensureVisible(find.byKey(ValueKey(entry.lemma.id)));
        await settle(tester);
        await tester.tap(find.byKey(ValueKey(entry.lemma.id)));
        await settle(tester);
        final panel = tester.widget<WordPanel>(find.byType(WordPanel));
        expect(panel.controller.lemma?.id, entry.lemma.id);
        expect(panel.controller.origin, WordOrigin.statistics);
        expect(panel.controller.isHidden(Flag.meaning), isTrue);
        expect(find.text(entry.lemma.gloss), findsNothing, reason: 'no answer given away');
        await tester.binding.handlePopRoute();
        await settle(tester);
        expect(find.byType(WordPanel), findsNothing);
        expect(find.byType(StatisticsPage), findsOneWidget);
        await tester.binding.handlePopRoute();
        await settle(tester);
        expect(find.byType(StatisticsPage), findsNothing);
        expect(find.byType(ReviseScreen), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('the end of the page clears the sheet', (tester) async {
      await load(tester);
      final store = await studyHistory(tester, repo);
      await openInApp(tester, repo, store, ShotSize.phone);
      final entry = worthAnotherLook(store.entries).last;
      await tester.ensureVisible(find.byKey(ValueKey(entry.lemma.id)));
      await settle(tester);
      await tester.tap(find.byKey(ValueKey(entry.lemma.id)));
      await settle(tester);
      expect(find.byType(WordPanel), findsOneWidget);
      final scroll = tester.state<ScrollableState>(_inPage(find.byType(Scrollable)).first);
      scroll.position.jumpTo(scroll.position.maxScrollExtent);
      await settle(tester);
      final end = tester.getRect(find.text('All of this comes from what you marked yourself.'));
      final sheet = tester.getRect(find.byType(WordPanel));
      expect(end.bottom, lessThanOrEqualTo(sheet.top), reason: '$end under $sheet');
    });

    testWidgets('the end of the page clears a standing message', (tester) async {
      await load(tester);
      final history = await studyHistory(tester, repo);
      final good = history.exportJson();
      final storage = MemoryStorage()
        ..data = good.substring(0, 60)
        ..previous = good;
      late UserStore store;
      await tester.runAsync(() async {
        store = await UserStore.open(
          repo: repo,
          storage: storage,
          clock: () => shotNow,
          autosave: false,
        );
      });
      const restored = 'Your words were restored from a backup copy.';
      for (final size in [const Size(320, 640), const Size(834, 1194), const Size(1440, 900)]) {
        await openInApp(tester, repo, store, ShotSize.phone);
        tester.view.physicalSize = size * tester.view.devicePixelRatio;
        await settle(tester);
        expect(find.text(restored), findsOneWidget, reason: '$size');
        final scroll = tester.state<ScrollableState>(_inPage(find.byType(Scrollable)).first);
        scroll.position.jumpTo(scroll.position.maxScrollExtent);
        await settle(tester);
        final bar = tester.getRect(
          find.ancestor(of: find.text(restored), matching: find.byType(Container)).first,
        );
        final end = tester.getRect(find.text('All of this comes from what you marked yourself.'));
        expect(end.overlaps(bar), isFalse, reason: '$end under $bar at $size');
      }
    });
  });

  group('empty and first days', () {
    const first = 'Revise once, and your days and answers show here.';

    testWidgets('no words: a sentence and the way to the reader', (tester) async {
      await load(tester);
      final store = await freshStore(tester, repo, words: 1);
      await openInApp(tester, repo, store, ShotSize.phone);
      expect(find.text('In the Quran'), findsOneWidget);
      store.remove(store.entries.single.lemma);
      await settle(tester);
      expect(
        find.text('Collect a word while reading. Your statistics start there.'),
        findsOneWidget,
      );
      expect(find.text('In the Quran'), findsNothing);
      await tester.tap(find.text('Open the reader'));
      await settle(tester);
      expect(find.byType(StatisticsPage), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('words, never a review: blocks 1 and 4, the first sentence', (tester) async {
      final handle = tester.ensureSemantics();
      await load(tester);
      final store = await freshStore(tester, repo);
      await pumpPage(tester, repo, store);
      expect(find.text('In the Quran'), findsOneWidget);
      expect(find.text('How firm your words are'), findsOneWidget);
      expect(find.text(first), findsOneWidget);
      expect(find.text('Last 4 weeks'), findsNothing);
      expect(find.text('What you know'), findsNothing);
      expect(find.text('Worth another look'), findsNothing);
      // Nothing known: the whole share, and its sentence alone.
      final whole = quranShare(store.entries).whole;
      expect(find.text(_en.percentOf(whole)), findsOneWidget);
      expect(find.text(_en.shareAll(_en.percentOf(whole))), findsOneWidget);
      expect(find.text(_en.share), findsNothing);
      expect(
        find.bySemanticsLabel(RegExp(r'^Starting, first review still ahead, 5 words$')),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('reviews from before the update, the log empty', (tester) async {
      await load(tester);
      final history = await studyHistory(tester, repo);
      final json = jsonDecode(history.exportJson()) as Map<String, dynamic>..remove('reviewLog');
      final store = await freshStore(tester, repo, words: 0);
      store.importJson(jsonEncode(json), merge: false);
      expect(store.firstReviewDay, isNull);
      await pumpPage(tester, repo, store);
      expect(find.text('Last 4 weeks'), findsOneWidget);
      expect(find.text('Your days are counted from your next revision.'), findsOneWidget);
      expect(find.byType(DayBars), findsNothing);
      expect(find.text('What you know'), findsOneWidget);
      expect(find.text('How firm your words are'), findsOneWidget);
      expect(find.text('Worth another look'), findsOneWidget);
      expect(find.text(first), findsNothing);
    });

    testWidgets('the log begins: "Counted since"', (tester) async {
      await load(tester);
      final store = await freshStore(tester, repo);
      store.grade(store.entries.first.lemma, root: true, family: true, meaning: true);
      await pumpPage(tester, repo, store);
      expect(find.byType(DayBars), findsOneWidget);
      expect(find.text('You revised on 1 day'), findsOneWidget);
      expect(find.text('1 review'), findsOneWidget);
      expect(find.text('Counted since 26 December.'), findsOneWidget);
      expect(find.textContaining('When a word came back'), findsNothing);
      expect(find.text('What you know'), findsOneWidget);
    });

    for (final language in AppLanguage.values) {
      testWidgets('back after a break of 40 days (${language.name}): when the days count again, '
          'no chart of nothing', (tester) async {
        final handle = tester.ensureSemantics();
        final env = await ShotEnv.load(tester, language: language);
        repo = env.repo;
        var now = shotNow.subtract(const Duration(days: 40));
        late UserStore store;
        await tester.runAsync(() async {
          store = await UserStore.open(
            repo: repo,
            storage: MemoryStorage(),
            clock: () => now,
            autosave: false,
          );
        });
        final common = [...repo.lemmas]..sort((a, b) => b.count.compareTo(a.count));
        store.collect(common.first);
        store.collect(common[1]);
        store.grade(common.first, root: true, family: true, meaning: true);
        now = shotNow;
        store.updateSettings((s) => s.copyWith(language: language));
        await pumpPage(tester, repo, store);
        expect(store.firstReviewDay, isNotNull);
        final s = L10n.of(language).statistics;
        expect(find.text(s.lastWeeks), findsOneWidget);
        expect(find.text(s.countsFromNext), findsOneWidget);
        expect(find.bySemanticsLabel(s.countsFromNext), findsOneWidget);
        expect(find.byType(DayBars), findsNothing);
        expect(find.text(s.revisedOn(0)), findsNothing);
        expect(find.text(L10n.of(language).common.reviews(0).text), findsNothing);
        expect(find.bySemanticsLabel(s.lastWeeksSpoken(0, 0)), findsNothing);
        // The rest of the page is there as after any revision.
        expect(find.text(L10n.of(language).word.whatYouKnow), findsOneWidget);
        expect(tester.takeException(), isNull);
        handle.dispose();
      });
    }

    testWidgets('all words remembered: no word worth another look', (tester) async {
      final handle = tester.ensureSemantics();
      await load(tester);
      final store = await studyHistory(tester, repo);
      for (final entry in [...store.entries]) {
        store.setRemembered(entry.lemma, true);
      }
      await pumpPage(tester, repo, store);
      expect(find.text('In the Quran'), findsOneWidget);
      expect(find.text('What you know'), findsOneWidget);
      expect(find.text('How firm your words are'), findsOneWidget);
      expect(find.byType(DayBars), findsOneWidget);
      expect(find.text('Worth another look'), findsNothing);
      expect(
        find.bySemanticsLabel(
          RegExp('^Remembered, not asked any more, ${store.collectedCount} words\$'),
        ),
        findsOneWidget,
      );
      handle.dispose();
    });
  });

  group('Bangla', () {
    testWidgets('no Latin text, nothing cut, at 320 and 360 and the larger sizes', (tester) async {
      final env = await ShotEnv.load(tester, language: AppLanguage.bn);
      repo = env.repo;
      final store = await studyHistory(tester, repo);
      store.updateSettings((s) => s.copyWith(language: AppLanguage.bn));
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      for (final scale in [1.0, 1.3]) {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        for (final width in [320.0, 360.0, 762.0, 1368.0]) {
          await pumpPage(tester, repo, store, size: Size(width, 2400));
          expect(tester.takeException(), isNull, reason: '$width at $scale');
          expectNothingCut(tester, within: find.byType(StatisticsPage));
          expect(latinTexts(tester, within: find.byType(StatisticsPage)), isEmpty);
          expect(find.text('পরিসংখ্যান'), findsOneWidget);
        }
      }
    });
  });
}

/// The statistics texts in English, for the finders.
StatisticsText get _en => L10n.en.statistics;
