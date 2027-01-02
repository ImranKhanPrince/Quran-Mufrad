import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/app.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/features/library/library_controls.dart';
import 'package:mufradat/features/library/library_filter.dart';
import 'package:mufradat/features/library/library_rows.dart';
import 'package:mufradat/features/library/library_screen.dart';
import 'package:mufradat/features/library/root_note.dart';
import 'package:mufradat/features/library/root_page.dart';
import 'package:mufradat/features/word/word_panel.dart';
import 'package:mufradat/l10n/l10n.dart';
import 'package:mufradat/ui/shell/shell.dart';
import 'package:mufradat/ui/theme/theme.dart';
import 'package:mufradat/ui/widgets/widgets.dart';

import 'support/bangla.dart';
import 'support/shots.dart';

/// The list of the Library, the root note, the key of the marks and the shared
/// controls in Bangla. Look at the pictures, `test/shots/out/bn-library-*`.

typedef _Screen = ({String name, Size size, ShotSize shot, double scale, bool dark});

const List<_Screen> _screens = [
  (name: '360', size: Size(360, 780), shot: ShotSize.phone, scale: 1.3, dark: false),
  (name: '360-dark', size: Size(360, 780), shot: ShotSize.phone, scale: 1.3, dark: true),
  (name: 'tablet', size: Size(834, 1194), shot: ShotSize.tablet, scale: 1, dark: false),
  (name: 'tablet-dark', size: Size(834, 1194), shot: ShotSize.tablet, scale: 1, dark: true),
  (name: 'desktop', size: Size(1440, 900), shot: ShotSize.desktop, scale: 1, dark: false),
  (name: 'desktop-dark', size: Size(1440, 900), shot: ShotSize.desktop, scale: 1, dark: true),
];

/// The seeded words with notes in Bangla, as somebody who reads Bangla writes
/// them.
void _banglaNotes(ShotEnv env) {
  env.store
    ..setRootNote(env.repo.rootByLetters('أمن')!, 'নিরাপত্তা, ভয় থেকে মুক্ত থাকা')
    ..setRootNote(env.repo.rootByLetters('قوم')!, 'দাঁড়ানো, ওঠা')
    ..setRootNote(env.repo.rootByLetters('نفق')!, 'দুই মুখওয়ালা সুড়ঙ্গ, ভেতর দিয়ে চলে যাওয়া');
}

/// [child] by itself on [screen], in Bangla.
Future<ShotEnv> _open(
  WidgetTester tester,
  _Screen screen, {
  Widget child = const LibraryScreen(),
  bool empty = false,
  AppLanguage language = AppLanguage.bn,
  RecordingAppNav? nav,
}) async {
  final env = await ShotEnv.load(tester, language: language, empty: empty);
  if (!empty) _banglaNotes(env);
  final phone = screen.shot == ShotSize.phone;
  if (phone) tester.view.padding = FakeViewPadding(top: 32 * screen.shot.pixelRatio);
  tester.platformDispatcher.textScaleFactorTestValue = screen.scale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await pumpShot(
    tester,
    AppFrame(
      repo: env.repo,
      store: env.store,
      nav: nav ?? RecordingAppNav(tab: AppTab.library),
      brightness: screen.dark ? Brightness.dark : Brightness.light,
      // The rail's place.
      child: Padding(
        padding: EdgeInsets.only(left: phone ? 0 : WindowClass.railWidth),
        child: child,
      ),
    ),
    screen.shot,
  );
  tester.view.physicalSize = screen.size * screen.shot.pixelRatio;
  await settle(tester);
  return env;
}

/// What is the Library's own: not the word panel beside it, which has its own
/// texts.
List<Finder> _parts() => [
  for (final part in [
    find.byType(LibraryHeader),
    find.byType(LibraryPane),
    find.byType(WordRow),
    find.byType(RootRow),
    find.byType(EmptyState),
  ])
    if (part.evaluate().isNotEmpty) part,
];

/// The Latin that is left, without the names of families and kinds of words:
/// those are made by lib/core/grammar.dart, which is not part of the Library.
List<String> _latin(WidgetTester tester, Finder within, ShotEnv env) {
  final grammar = {
    for (final entry in env.store.entries) ...[
      ?familyInfo(entry.lemma.form)?.title,
      lemmaKindLabel(entry.lemma),
    ],
  };
  final latin = RegExp('[A-Za-z]');
  return [
    for (final text in latinTexts(tester, within: within))
      if (text.split(' · ').any((part) => latin.hasMatch(part) && !grammar.contains(part))) text,
  ];
}

/// Checks the screen and writes its picture. A meaning and a note that are too
/// long for their row end in an ellipsis by design, so of the rows only the
/// lines that the app itself writes must have their room.
Future<void> _check(WidgetTester tester, ShotEnv env, String name) async {
  expect(tester.takeException(), isNull);
  for (final part in _parts()) {
    expect(_latin(tester, part, env), isEmpty, reason: name);
  }
  for (final part in [LibraryHeader, LibraryPane, EmptyState]) {
    if (find.byType(part).evaluate().isNotEmpty) {
      expectNothingCut(tester, within: find.byType(part));
    }
  }
  await snap(tester, 'bn-library-$name');
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await settle(tester);
}

Finder _view(String label) =>
    find.descendant(of: find.byType(SegmentedControl<LibraryView>), matching: find.text(label));

/// The filter [label]: a chip, or on the desktop a row of the pane.
Finder _filter(String label) => find.byType(LibraryPane).evaluate().isEmpty
    ? find.widgetWithText(AppChip, label)
    : find.descendant(of: find.byType(LibraryPane), matching: find.text(label)).last;

/// A filter that a narrow row has pushed out is brought in first.
Future<void> _choose(WidgetTester tester, String label) async {
  await tester.ensureVisible(_filter(label));
  await settle(tester);
  await _tap(tester, _filter(label));
}

bool _hasBangla(String text) => BanglaText.isBangla(text);

void main() {
  group('the texts', () {
    test('counts, titles and lines', () {
      setAppLanguage(AppLanguage.bn);
      expect(librarySummary(14, 11), '১১টি মূলের ১৪টি শব্দ');
      expect(librarySummary(1, 1), '১টি মূলের ১টি শব্দ');
      expect(librarySummary(2, 0), '২টি শব্দ');
      expect(l10n.library.collectedOfRoot(3, 8), '৮টি শব্দের ৩টি সংগ্রহে');
      expect(l10n.library.filterCount(1200), '১,২০০');
      expect(StatusFilter.values.map((s) => s.label), ['সব', 'শিখছি', 'মুখস্থ']);
      expect(l10n.library.listTitle(status: null, missing: []), 'সব শব্দ');
      expect(
        l10n.library.listTitle(status: 'শিখছি', missing: [Flag.root, Flag.meaning]),
        'শিখছি · মূল ও অর্থ এখনো অজানা',
      );
      expect(
        l10n.library.listTitle(status: null, missing: Flag.values),
        'সব শব্দ · মূল, বাব ও অর্থ এখনো অজানা',
      );

      setAppLanguage(AppLanguage.en);
      expect(l10n.library.filterCount(1200), '1200');
      expect(l10n.library.collectedOfRoot(1, 1), '1 of 1 word collected');
      expect(StatusFilter.values.map((s) => s.label), ['All', 'Learning', 'Remembered']);
      expect(
        l10n.library.listTitle(status: 'Learning', missing: [Flag.root, Flag.meaning]),
        'Learning · missing root, meaning',
      );
    });

    test('what is only spoken', () {
      setAppLanguage(AppLanguage.bn);
      const learning = WordMark(
        status: WordStatus.learning,
        root: true,
        rootApplicable: true,
        familyApplicable: true,
      );
      expect(describeMark(learning), 'শিখছি। মূল জানা, বাব এখনো অজানা, অর্থ এখনো অজানা।');
      expect(describeMark(const WordMark(status: WordStatus.remembered)), 'মুখস্থ।');
      expect(describeMark(const WordMark()), 'সংগ্রহে নেই।');
      expect(
        describeMark(const WordMark(rootApplicable: true, familiarRoot: true)),
        'সংগ্রহে নেই। এর মূল আগে দেখেছেন।',
      );
      expect(l10n.library.spokenRootNote('ওঠা'), 'মূলের নোট: ওঠা। বদলাতে চাপুন');
      for (final end in ['।', '.', '?']) {
        expect(l10n.library.spokenRootNote('ওঠা$end'), 'মূলের নোট: ওঠা$end বদলাতে চাপুন');
      }

      setAppLanguage(AppLanguage.en);
      expect(describeMark(learning), 'Learning. Root known, family not yet, meaning not yet.');
      expect(l10n.library.spokenRootNote('to rise.'), 'Root note: to rise.. Edit');
    });
  });

  for (final screen in _screens) {
    final at = screen.name;

    shotTest('words, roots and filters, $at', (tester) async {
      final env = await _open(tester, screen);
      await _check(tester, env, 'words-$at');

      await _choose(tester, 'শিখছি');
      await _check(tester, env, 'learning-$at');
      await _choose(tester, 'মুখস্থ');
      await _check(tester, env, 'remembered-$at');
      await _choose(tester, 'সব');
      for (final label in ['মূল', 'বাব', 'অর্থ']) {
        await _choose(tester, label);
        await _check(tester, env, 'missing-${['মূল', 'বাব', 'অর্থ'].indexOf(label)}-$at');
        await _choose(tester, label);
      }
      // The longest title over the list.
      await _choose(tester, 'শিখছি');
      for (final label in ['মূল', 'বাব', 'অর্থ']) {
        await _choose(tester, label);
      }
      await _check(tester, env, 'missing-all-$at');

      await _tap(tester, _view('মূল'));
      await _check(tester, env, 'roots-$at');
    });

    shotTest('search, $at', (tester) async {
      final env = await _open(tester, screen);
      await tester.enterText(find.byType(TextField), 'বিশ্বাস');
      await settle(tester);
      expect(find.byType(WordRow), findsWidgets, reason: 'found by its Bangla meaning');
      // What he types is shown in the Bangla font.
      final field = tester.widget<EditableText>(find.byType(EditableText));
      expect(field.style.fontFamily, AppType.sans);
      expect(field.style.fontFamilyFallback, contains(AppType.banglaSans));
      await _check(tester, env, 'search-$at');

      await tester.enterText(find.byType(TextField), 'জিরাফ');
      await settle(tester);
      expect(find.text('কোনো শব্দ মেলেনি।'), findsOneWidget);
      expect(find.text('ফিল্টার তুলে দিন'), findsOneWidget);
      await _check(tester, env, 'no-match-$at');
    });

    shotTest('an empty library, $at', (tester) async {
      final env = await _open(tester, screen, empty: true);
      expect(find.text('পড়ার সময় যে শব্দ সংগ্রহে রাখবেন, তা এখানে থাকবে।'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('^আগে ইকরা ব্যবহার করেছেন')), findsOneWidget);
      await _check(tester, env, 'empty-$at');
      await _tap(tester, _view('মূল'));
      expect(find.text('একটি শব্দ সংগ্রহে রাখলে তার মূল এখানে থাকবে।'), findsOneWidget);
      await _check(tester, env, 'empty-roots-$at');
    });

    shotTest('a word beside or over the list, $at', (tester) async {
      await _open(tester, screen);
      await _tap(tester, find.byType(WordRow).first);
      expect(find.byType(WordPanel), findsOneWidget);
      // The panel's own texts are not the Library's: only the picture.
      tester.takeException();
      await snap(tester, 'bn-library-word-$at');
    });

    shotTest('the root note, $at', (tester) async {
      var note = 'নিরাপত্তা, ভয় থেকে মুক্ত থাকা আর অন্যকে নিরাপদ রাখা';
      await _open(
        tester,
        screen,
        child: StatefulBuilder(
          builder: (context, setState) => ListView(
            padding: const EdgeInsets.fromLTRB(28, 48, 28, 24),
            children: [
              for (final text in ['', note])
                Padding(
                  padding: const EdgeInsets.only(bottom: 24),
                  child: RootMeaningNote(
                    text: text,
                    style: AppType.rootNoteCompact,
                    arabicSize: 24,
                    onSave: (saved) => setState(() => note = saved),
                  ),
                ),
              RootMeaningNote(
                text: 'أمن থেকে ঈমান',
                style: AppType.rootNote,
                arabicSize: 30,
                onSave: (_) {},
              ),
            ],
          ),
        ),
      );
      expect(find.bySemanticsLabel('মূলটির অর্থ লিখুন'), findsOneWidget);
      expect(find.bySemanticsLabel('মূলের নোট: $note। বদলাতে চাপুন'), findsOneWidget);
      // The note ends in a widget on the baseline, which `expectNothingCut` cannot
      // measure. It wraps and is never cut; an overflow would have failed by now.
      expect(latinTexts(tester, within: find.byType(ListView)), isEmpty);
      await snap(tester, 'bn-library-note-$at');

      await _tap(tester, find.byType(RootMeaningNote).at(1));
      expect(find.bySemanticsLabel(RegExp('^মূলের নোট')), findsWidgets);
      await snap(tester, 'bn-library-note-editing-$at');
      await _tap(tester, find.byType(RootMeaningNote).first);
      // The empty field shows its hint.
      expect(find.text('মূলটির অর্থ লিখুন'), findsOneWidget);
      await snap(tester, 'bn-library-note-new-$at');
    });

    shotTest('the veils, the field and the way back, $at', (tester) async {
      final typed = TextEditingController(text: 'অন্তরে বিশ্বাস قلب');
      addTearDown(typed.dispose);
      await _open(
        tester,
        screen,
        // Built when the language is on, not with the test.
        child: Builder(
          builder: (context) => ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const Align(alignment: Alignment.centerLeft, child: BackLink.plain()),
              Align(alignment: Alignment.centerLeft, child: BackLink(l10n.library.rootsView)),
              Veil(onTap: () {}),
              const SizedBox(height: 8),
              Veil(onTap: () {}, metBefore: true),
              const SizedBox(height: 8),
              SearchField(hint: l10n.library.searchHint),
              const SizedBox(height: 8),
              SearchField(hint: '', controller: typed, onClear: typed.clear),
              const SizedBox(height: 8),
              const SearchField(hint: 'চাঁদ ঐক্য র্কী ক্ষুদ্র স্ফূর্তি'),
            ],
          ),
        ),
      );
      expect(find.text('দেখতে চাপুন'), findsNWidgets(2));
      expect(find.text('আগে দেখা'), findsOneWidget);
      expect(find.bySemanticsLabel('লেখা মুছুন'), findsOneWidget);
      expect(latinTexts(tester, within: find.byType(ListView)), isEmpty);
      expectNothingCut(tester, within: find.byType(ListView));
      // Mixed with Arabic the field is in the Arabic font, and Bangla still has
      // its own behind it.
      final field = tester.widget<EditableText>(find.byType(EditableText).at(1));
      expect(field.style.fontFamily, AppType.arabicFamily);
      expect(field.style.fontFamilyFallback, contains(AppType.banglaSans));
      await snap(tester, 'bn-library-controls-$at');
    });

    shotTest('the key of the marks, $at', (tester) async {
      final env = await ShotEnv.load(tester, language: AppLanguage.bn);
      env.store.updateSettings(
        (s) => s.copyWith(theme: screen.dark ? AppTheme.dark : AppTheme.light),
      );
      tester.platformDispatcher.textScaleFactorTestValue = screen.scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpShot(tester, MufradatApp(repo: env.repo, store: env.store), screen.shot);
      tester.view.physicalSize = screen.size * screen.shot.pixelRatio;
      await settle(tester);
      await _tap(tester, find.text('সংগ্রহ').last);
      AppNav.of(tester.element(find.byType(LibraryScreen))).showMarksKey();
      await settle(tester);
      expect(find.text('চিহ্নের ক্রম: মূল, বাব, অর্থ'), findsWidgets);
      expect(latinTexts(tester, within: find.byType(MarksKey).last), isEmpty);
      expectNothingCut(tester, within: find.byType(MarksKey).last);
      expect(tester.takeException(), isNull);
      await snap(tester, 'bn-library-marks-$at');
    });
  }

  shotTest('the root page with its note being edited', (tester) async {
    const screen = (
      name: '360',
      size: Size(360, 780),
      shot: ShotSize.phone,
      scale: 1.0,
      dark: false,
    );
    final env = await ShotEnv.load(tester, language: AppLanguage.bn);
    await _open(tester, screen, child: RootPage(root: env.repo.rootByLetters('أمن')!));
    await _tap(tester, find.byType(RootMeaningNote));
    await snap(tester, 'bn-library-root-note-page');
  });

  // The data-language switch.
  for (final screen in [_screens[4], _screens[0]]) {
    shotTest('the meanings follow the language, and nothing is lost, ${screen.name}', (
      tester,
    ) async {
      final env = await _open(tester, screen, language: AppLanguage.en);
      final repo = env.repo;
      final desktop = screen.shot == ShotSize.desktop;

      // A filter, a search, a scrolled list, and on the desktop a word.
      await _choose(tester, 'Learning');
      await tester.enterText(find.byType(TextField), 'a');
      await settle(tester);
      final state = tester.state(find.byType(LibraryScreen));
      final list = tester.widget<CustomScrollView>(
        find
            .descendant(of: find.byType(LibraryScreen), matching: find.byType(CustomScrollView))
            .first,
      );
      final scroll = list.controller!;
      Word? open() =>
          desktop ? tester.widget<WordPanel>(find.byType(WordPanel)).controller.word : null;
      if (desktop) await _tap(tester, find.byType(WordRow).at(1));
      scroll.jumpTo(40);
      await settle(tester);
      final offset = scroll.offset;
      final word = open()?.loc;
      List<int> rows() => [
        for (final row in tester.widgetList<WordRow>(find.byType(WordRow))) row.entry.lemma.id,
      ];
      final shown = rows();
      expect(shown, isNotEmpty);
      final english = [for (final id in shown) repo.lemmas[id].gloss.trim()];

      Future<void> speaks(AppLanguage language) async {
        env.store.updateSettings((s) => s.copyWith(language: language));
        await dataIn(tester, repo, language);
        await settle(tester);
        expect(tester.state(find.byType(LibraryScreen)), same(state));
        expect(rows(), shown, reason: 'the same rows');
        expect(scroll.offset, offset);
        expect(open()?.loc, word, reason: 'the word stays open');
        expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, 'a');
        tester.takeException(); // the word panel has its own layout to mind
      }

      await speaks(AppLanguage.bn);
      for (final (i, id) in shown.indexed) {
        final gloss = repo.lemmas[id].gloss.trim();
        expect(_hasBangla(gloss), isTrue, reason: gloss);
        expect(find.widgetWithText(WordRow, gloss), findsWidgets);
        expect(find.widgetWithText(WordRow, english[i]), findsNothing);
      }
      expect(find.text('আমার শব্দ'), findsOneWidget);
      await snap(tester, 'bn-library-switched-${screen.name}');

      await speaks(AppLanguage.en);
      for (final text in english) {
        expect(find.widgetWithText(WordRow, text), findsWidgets);
      }
      expect(find.text('My words'), findsOneWidget);
    });
  }

  shotTest('the way back from a root is named in the language that is on', (tester) async {
    final env = await ShotEnv.load(tester);
    tester.view.padding = FakeViewPadding(top: 32 * ShotSize.phone.pixelRatio);
    await pumpShot(tester, MufradatApp(repo: env.repo, store: env.store), ShotSize.phone);
    await _tap(tester, find.text('Library').last);
    await _tap(tester, _view('Roots'));
    await _tap(tester, find.byType(RootRow).first);
    expect(find.widgetWithText(BackLink, 'Roots').hitTestable(), findsOneWidget);
    for (final (language, name) in [(AppLanguage.bn, 'মূল'), (AppLanguage.en, 'Roots')]) {
      env.store.updateSettings((s) => s.copyWith(language: language));
      await dataIn(tester, env.repo, language);
      await settle(tester);
      expect(find.widgetWithText(BackLink, name).hitTestable(), findsOneWidget);
      tester.takeException(); // the root page has its own layout to mind
    }
  });
}
