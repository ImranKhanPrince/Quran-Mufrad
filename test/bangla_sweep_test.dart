import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/app.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/features/dictionary/dictionary_screen.dart';
import 'package:mufradat/features/dictionary/occurrences_page.dart';
import 'package:mufradat/features/library/library_rows.dart';
import 'package:mufradat/features/library/library_screen.dart';
import 'package:mufradat/features/library/root_page.dart';
import 'package:mufradat/features/reader/reader_screen.dart';
import 'package:mufradat/features/revise/flashcard_view.dart';
import 'package:mufradat/features/revise/start_view.dart';
import 'package:mufradat/features/revise/summary_view.dart';
import 'package:mufradat/features/settings/backup_section.dart';
import 'package:mufradat/features/settings/settings_screen.dart';
import 'package:mufradat/features/statistics/statistics_charts.dart';
import 'package:mufradat/features/statistics/statistics_page.dart';
import 'package:mufradat/features/word/word_panel.dart';
import 'package:mufradat/features/word/word_sections.dart';
import 'package:mufradat/l10n/l10n.dart';
import 'package:mufradat/ui/shell/shell.dart';
import 'package:mufradat/ui/widgets/widgets.dart';

import 'support/bangla.dart';
import 'support/shots.dart';

/// Every screen and sheet of the app in Bangla, walked as the user would: no
/// text and no label for screen readers may hold a Latin letter, except the
/// names that stay Latin (docs/design/l10n.md, "Never translated") and the
/// transliteration of the words of the Quran, which is data.

/// Names written in Latin letters in Bangla too: those of tool/check_l10n.py.
const _names = [
  'King Fahd Glorious Quran Printing Complex', 'KFGQPC Uthmanic Script HAFS', //
  'Quranic Arabic Corpus', 'Saheeh International', 'Mufradat Bangla Serif',
  'Mufradat Bangla Sans', 'Noto Serif Bengali', 'Noto Sans Bengali', 'Documents/Mufradat',
  'mufradat-backup', 'quran-morphology', 'Source Serif 4', 'Source Sans 3', 'Mufradat Serif',
  'Mufradat Sans', 'CC BY-SA 4.0', 'Amiri Quran', 'kaikki.org', 'Wiktionary', 'Quran.com',
  'Documents', 'QPC Hafs', 'English', 'Qutrub', 'Google', 'Space', 'Enter', 'Esc', 'GPL',
  'SIL OFL 1.1',
];

/// The path of the backup of the tests' storage, shown as a path is.
const _testPath = 'memory';

final _latin = RegExp('[A-Za-z]');

/// The transliterations of every surah that is loaded: all that a screen can
/// show.
Set<String> _transliterations(QuranRepo repo) => {
  for (var n = 1; n <= 114; n++)
    if (repo.surahIfLoaded(n) case final surah?)
      for (final ayah in surah.ayahs)
        for (final word in ayah.words)
          if (word.translit.isNotEmpty) word.translit,
};

/// What holds a Latin letter on screen: texts, and what screen readers say.
List<String> _latinOnScreen(WidgetTester tester, QuranRepo repo) {
  final allowed = _transliterations(repo).toList()..sort((a, b) => b.length.compareTo(a.length));
  bool isLatin(String text) {
    var rest = text;
    for (final name in [..._names, _testPath]) {
      rest = rest.replaceAll(name, ' ');
    }
    if (!_latin.hasMatch(rest)) return false;
    for (final word in allowed) {
      if (rest.contains(word)) rest = rest.replaceAll(word, ' ');
    }
    return _latin.hasMatch(rest);
  }

  final found = <String>{};
  for (final element in find.byType(RichText).evaluate()) {
    final text = (element.widget as RichText).text.toPlainText();
    if (isLatin(text)) found.add('text: $text');
  }
  final root = tester.binding.renderViews.first.owner?.semanticsOwner?.rootSemanticsNode;
  void visit(SemanticsNode node) {
    final data = node.getSemanticsData();
    for (final (kind, said) in [
      ('label', data.label),
      ('hint', data.hint),
      ('value', data.value),
      ('tooltip', data.tooltip),
    ]) {
      if (isLatin(said)) found.add('$kind: $said');
    }
    node.visitChildren((child) {
      visit(child);
      return true;
    });
  }

  if (root != null) visit(root);
  return found.toList();
}

/// Collects what [_latinOnScreen] finds on each screen, by its name.
class _Sweep {
  _Sweep(this.tester, this.repo);

  final WidgetTester tester;
  final QuranRepo repo;
  final Map<String, List<String>> found = {};

  Future<void> look(String screen) async {
    await settle(tester);
    final latin = _latinOnScreen(tester, repo);
    if (latin.isNotEmpty) found[screen] = latin;
    await snap(tester, 'bn-sweep-$screen');
  }

  Future<void> tap(Finder finder) async {
    await tester.ensureVisible(finder);
    await settle(tester, frames: 3);
    await tester.tap(finder);
    await settle(tester);
  }

  Future<void> back() async {
    await tester.binding.handlePopRoute();
    await settle(tester);
  }

  AppNav get nav => AppNav.of(tester.element(find.byType(ReaderScreen, skipOffstage: false)));
}

/// The user's own notes, as somebody who reads Bangla writes them.
Future<void> _banglaNotes(ShotEnv env) async {
  final repo = env.repo;
  for (final entry in env.store.entries.toList()) {
    if (entry.note.isNotEmpty) env.store.setNote(entry.lemma, 'দাঁড়ানো থেকে কায়েম করা');
  }
  for (final letters in ['أمن', 'قوم', 'نفق']) {
    env.store.setRootNote(repo.rootByLetters(letters)!, 'নিরাপত্তা, ভয় থেকে মুক্ত থাকা');
  }
}

void main() {
  group('on a phone', _phone);
  group('statistics', _statistics);
  group('on the desktop', _desktop);
  group('backup and import', _backup);
}

void _phone() {
  shotTest('no screen of the app shows English in Bangla', (tester) async {
    final semantics = tester.ensureSemantics();
    final env = await ShotEnv.load(tester, language: AppLanguage.bn);
    await _banglaNotes(env);
    // The meanings of harf and pronouns, as the app reads them at the start.
    await tester.runAsync(env.repo.loadPieceNotes);
    env.store.updateSettings((s) => s.copyWith(pieceMeanings: true));
    tester.view.padding = tester.view.viewPadding = FakeViewPadding(
      top: 32 * ShotSize.phone.pixelRatio,
      bottom: 20 * ShotSize.phone.pixelRatio,
    );
    await pumpShot(tester, MufradatApp(repo: env.repo, store: env.store), ShotSize.phone);
    final sweep = _Sweep(tester, env.repo);
    final bn = L10n.bn;

    // The reader with its list of surahs, and the word panel of a verb, a noun
    // and a harf.
    await sweep.look('reader');
    final surah = env.repo.surahs[1].name;
    await sweep.tap(find.bySemanticsLabel(bn.reader.chooseSurah(2, surah)).first);
    await sweep.look('surahs');
    await sweep.back();
    for (final (name, loc) in [
      ('verb', const WordLoc(2, 3, 2)),
      ('noun', const WordLoc(2, 2, 2)),
      ('harf', const WordLoc(2, 2, 3)),
      ('harf-pronoun', const WordLoc(2, 2, 5)),
    ]) {
      // A visit: its own page over the reader, with the word open.
      sweep.nav.openInReader(loc);
      await settle(tester);
      expect(find.byType(WordPanel), findsOneWidget, reason: name);
      await sweep.look('word-$name');
      for (var i = 0; i < 2; i++) {
        await tester.drag(find.byType(WordPanel), const Offset(0, -600));
        await settle(tester);
      }
      await sweep.look('word-$name-end');
      if (name.startsWith('harf')) {
        // The line about what the kind of a piece does, and the undo bar.
        final pieces = find.descendant(of: find.byType(Breakdown), matching: find.byType(Tappable));
        await sweep.tap(pieces.last);
        await sweep.look('word-$name-note');
        await sweep.tap(find.text(bn.word.collect).last);
        await sweep.look('word-$name-collected');
        await tester.pump(const Duration(seconds: 7));
      }
      await sweep.back();
      await sweep.back();
    }

    // The library, with a word open.
    await sweep.tap(find.text(bn.common.library).last);
    expect(find.byType(LibraryScreen), findsOneWidget);
    await sweep.look('library');
    await sweep.tap(find.byType(WordRow).first);
    await sweep.look('library-word');
    await sweep.back();

    // The dictionary, a root page and the places of a word.
    await sweep.tap(find.text(bn.common.dictionary).last);
    expect(find.byType(DictionaryScreen), findsOneWidget);
    await sweep.look('dictionary');
    final amana = env.repo.lemmaOf(await env.repo.wordAt(const WordLoc(2, 3, 2)))!;
    sweep.nav.openRoot(env.repo.rootOf(amana)!);
    await settle(tester);
    expect(find.byType(RootPage), findsOneWidget);
    await sweep.look('root');
    await sweep.back();
    sweep.nav.openOccurrences(amana);
    await settle(tester);
    expect(find.byType(OccurrencesPage), findsOneWidget);
    await sweep.look('occurrences');
    await sweep.back();

    // Revise: the start, a card before and after it is revealed, the summary.
    await sweep.tap(find.text(bn.common.revise).last);
    expect(find.byType(StartView), findsOneWidget);
    await sweep.look('revise-start');
    await sweep.tap(find.text(bn.revise.start).last);
    expect(find.byType(FlashcardView), findsOneWidget);
    await sweep.look('card');
    for (var card = 0; find.byType(SummaryView).evaluate().isEmpty; card++) {
      expect(card, lessThan(40), reason: 'the summary comes');
      await sweep.tap(find.text(bn.card.reveal).hitTestable().last);
      if (card == 0) {
        // Nothing known yet: the step line of a miss. Then all of it known:
        // the step line of a word that moves up.
        await sweep.look('card-revealed');
        expect(find.byType(StepLine), findsOneWidget);
        await sweep.tap(find.text(bn.revise.allThree).hitTestable().last);
        expect(find.byType(StepLine), findsOneWidget);
        await sweep.look('card-got-it');
      }
      final next = find.text(bn.card.nextWord).hitTestable();
      await sweep.tap(next.evaluate().isNotEmpty ? next.last : find.text(bn.card.finish).last);
    }
    expect(find.text(bn.revise.movedUp(1)), findsOneWidget);
    await sweep.look('summary');
    await sweep.tap(find.text(bn.revise.done).last);

    // Statistics, with weeks of answers now; a day chosen on the chart.
    await sweep.tap(find.text(bn.statistics.title).last);
    expect(find.byType(StatisticsPage), findsOneWidget);
    expect(find.byType(DayBars), findsOneWidget);
    await sweep.look('statistics');
    await sweep.tap(find.byType(DayBars));
    await sweep.look('statistics-day');
    await tester.drag(find.byType(StatisticsPage), const Offset(0, -2000));
    await sweep.look('statistics-end');
    await sweep.back();

    // Settings, down to the backup.
    await sweep.tap(find.text(bn.common.settings).last);
    expect(find.byType(SettingsScreen), findsOneWidget);
    await sweep.look('settings');
    await tester.drag(find.byType(SettingsScreen), const Offset(0, -2000));
    await sweep.look('settings-backup');

    expect(sweep.found, isEmpty);
    semantics.dispose();
  });
}

void _statistics() {
  shotTest('the Statistics page with no word, and in its first days', (tester) async {
    final semantics = tester.ensureSemantics();
    final env = await ShotEnv.load(tester, language: AppLanguage.bn, empty: true);
    final repo = env.repo;
    final common = [...repo.lemmas]..sort((a, b) => b.count.compareTo(a.count));
    for (final lemma in common.take(5)) {
      env.store.collect(lemma);
    }
    await pumpShot(tester, MufradatApp(repo: repo, store: env.store), ShotSize.phone);
    final sweep = _Sweep(tester, repo);
    final bn = L10n.bn;
    await sweep.tap(find.text(bn.common.revise).last);
    await sweep.tap(find.text(bn.statistics.title).last);
    expect(find.byType(StatisticsPage), findsOneWidget);
    expect(find.text(bn.statistics.statsFirst), findsOneWidget);
    await sweep.look('statistics-first');

    // The first answer: one day counted, and since when.
    env.store.grade(common.first, root: true, family: true, meaning: true);
    await settle(tester);
    expect(find.byType(DayBars), findsOneWidget);
    await sweep.look('statistics-one');

    for (final lemma in common.take(5)) {
      env.store.remove(lemma);
    }
    await settle(tester);
    expect(find.text(bn.statistics.statsEmpty), findsOneWidget);
    await sweep.look('statistics-empty');
    expect(sweep.found, isEmpty);
    semantics.dispose();
  });
}

void _desktop() {
  shotTest('on the desktop, the library pane and the reader say nothing in English', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final env = await ShotEnv.load(tester, language: AppLanguage.bn);
    await _banglaNotes(env);
    await pumpShot(tester, MufradatApp(repo: env.repo, store: env.store), ShotSize.desktop);
    final sweep = _Sweep(tester, env.repo);
    final bn = L10n.bn;
    sweep.nav.openInReader(const WordLoc(2, 3, 4));
    await settle(tester);
    await sweep.look('desktop-reader');
    await sweep.back();
    await sweep.tap(find.text(bn.common.library).last);
    await sweep.tap(find.byType(WordRow).first);
    expect(find.byType(WordPanel), findsOneWidget);
    await sweep.look('desktop-library');
    await sweep.tap(find.text(bn.common.dictionary).last);
    await sweep.look('desktop-dictionary');
    expect(sweep.found, isEmpty);
    semantics.dispose();
  });
}

void _backup() {
  test('every message after a damaged start', () {
    setAppLanguage(AppLanguage.bn);
    addTearDown(() => setAppLanguage(AppLanguage.en));
    final notices = [
      for (final from in [...DataCopy.values, null])
        for (final records in [0, 1, 1234])
          for (final unread in [false, true]) ...[
            RecoveryNotice(from: from, records: records, backupUnread: unread),
            RecoveryNotice(
              from: from,
              records: records,
              backupUnread: unread,
            ).withBackupAt('Documents/Mufradat/mufradat-backup-kept.json'),
          ],
      for (final merged in [1, 12])
        for (final copy in [null, 'a.json'])
          RecoveryNotice(from: DataCopy.primary, merged: merged, mergedCopy: copy),
    ];
    for (final notice in notices) {
      final (:title, :text) = recoveryText(notice);
      for (final said in [title, text]) {
        expect(said, isNot(matches(_latin)), reason: said);
        expect(said, isNot(contains('  ')), reason: said);
      }
      expect(title, isNot(endsWith('।')));
      expect(text, endsWith('।'), reason: text);
    }
    expect(
      recoveryText(const RecoveryNotice(from: DataCopy.previous, records: 1234)).text,
      'শেষ সেভটি খোলা যায়নি, তাই তার আগেরটি খোলা হয়েছে। শেষ কিছু পরিবর্তন না-ও থাকতে পারে। '
      '১,২৩৪টি তথ্য পড়া যায়নি। সেগুলো ফাইলে যেমন ছিল তেমনই আছে।',
    );
    final now = DateTime(2027, 1, 2, 12);
    expect(savedAgo(now, now), 'এইমাত্র সেভ হয়েছে');
    expect(savedAgo(now.subtract(const Duration(minutes: 5)), now), '৫ মিনিট আগে সেভ হয়েছে');
    expect(savedAgo(now.subtract(const Duration(hours: 2)), now), '২ ঘণ্টা আগে সেভ হয়েছে');
    expect(savedAgo(now.subtract(const Duration(days: 12)), now), '১২ দিন আগে সেভ হয়েছে');
    final backupBn = L10n.bn.backup;
    for (final problem in [
      backupBn.backupInAppFolder,
      backupBn.backupFolderSlow,
      backupBn.backupNotWritten,
    ]) {
      expect(problem, endsWith('।'));
    }
    expect(
      L10n.en.backup.backupFolderSlow,
      'The backup folder does not answer. Use Export to save a copy.',
    );
  });

  for (final (width, scale) in [(320.0, 1.3), (360.0, 1.0)]) {
    shotTest('import, from the first start, ${width.toInt()} wide, text scale $scale', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final seeded = await ShotEnv.load(tester, language: AppLanguage.bn);
      final file = seeded.store.exportJson();
      final count = seeded.store.collectedCount;
      final env = await ShotEnv.load(tester, language: AppLanguage.bn, empty: true);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpShot(
        tester,
        AppFrame(
          repo: env.repo,
          store: env.store,
          child: SettingsScreen(
            pick: () async => PickedBackup(file, UserStore.inspectBackup(file)),
            export: (_, {shareOrigin}) async => true,
            clock: () => shotNow,
          ),
        ),
        ShotSize.phone,
      );
      tester.view.physicalSize = Size(width, 780) * tester.view.devicePixelRatio;
      await settle(tester);
      final sweep = _Sweep(tester, env.repo);
      final at = '${width.toInt()}-$scale';
      final backup = L10n.bn.backup;
      await tester.scrollUntilVisible(find.text(backup.section), 200);
      await tester.drag(find.byType(SettingsScreen), const Offset(0, -100));
      await sweep.look('import-$at');
      expect(find.text(backup.nothingToSave), findsOneWidget);
      expectNothingCut(tester, within: find.byType(SettingsScreen));
      // The two buttons side by side: Export is not shrunk to look smaller
      // than Import (at 320 and 1.3 its box makes it 7% smaller, no more).
      expect(
        tester.getRect(find.text(backup.exportCopy)).height,
        greaterThan(tester.getRect(find.text(backup.import)).height * 0.9),
      );

      await sweep.tap(find.text(backup.import));
      expect(find.text(backup.importTitle(count)), findsOneWidget);
      expectNothingCut(tester, within: find.byType(AppDialog));
      await sweep.look('import-dialog-$at');
      await sweep.tap(find.text(backup.replaceInstead));
      expect(find.text(backup.replaceTitle), findsOneWidget);
      expectNothingCut(tester, within: find.byType(AppDialog));
      await sweep.look('import-replace-$at');
      await sweep.tap(find.text(L10n.bn.common.cancel));

      await sweep.tap(find.text(backup.import));
      await sweep.tap(find.text(backup.import).last);
      expect(find.text(backup.imported(count)), findsOneWidget);
      await sweep.look('imported-$at');
      expect(sweep.found, isEmpty);
      await tester.pump(const Duration(seconds: 7));
      await settle(tester);
      semantics.dispose();
    });
  }
}
