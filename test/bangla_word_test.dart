import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/features/word/word_controller.dart';
import 'package:mufradat/features/word/word_panel.dart';
import 'package:mufradat/features/word/word_sections.dart';
import 'package:mufradat/features/word/word_sheet.dart';
import 'package:mufradat/l10n/l10n.dart';
import 'package:mufradat/ui/shell/shell.dart';
import 'package:mufradat/ui/widgets/widgets.dart';

import 'support/bangla.dart';
import 'support/shots.dart';

const _amana = WordLoc(2, 3, 2); // يُؤْمِنُونَ, a verb with its forms
const _yuqin = WordLoc(2, 4, 12); // يُوقِنُونَ, not collected, root met before
const _min = WordLoc(2, 4, 8); // مِن
const _bismi = WordLoc(1, 1, 1); // بِسْمِ
const _letters = WordLoc(2, 1, 1); // الٓمٓ
const _long = WordLoc(15, 22, 8); // فَأَسْقَيْنَـٰكُمُوهُ, five pieces

typedef _Panel = ({ShotEnv env, WordController words, RecordingAppNav nav});

/// The word panel in Bangla, the meanings of harf and pronouns in the
/// breakdown, and the pictures behind a meaning.
void main() {
  group('in Bangla', _inBangla);
  group('the language changes', _languageChanges);
  group('notes on harf and pronouns', _pieceNotes);
  group('pictures of a meaning', _pictures);
}

// ------------------------------------------------------------------- helpers

/// The panel in the window where it is: the sheet on a phone, [window] large
/// (360 wide and high enough for all of it, unless told otherwise), and the
/// pane at the right edge of a larger one.
Future<_Panel> _pump(
  WidgetTester tester, {
  WordLoc? loc,
  ShotSize size = ShotSize.phone,
  Size window = const Size(360, 1700),
  double textScale = 1,
  Brightness brightness = Brightness.light,
  AppLanguage language = AppLanguage.bn,
  WordOrigin origin = WordOrigin.reader,
  bool empty = false,
  bool notes = false,
  ArabicFont font = ArabicFont.madinah,
}) async {
  final env = await ShotEnv.load(tester, language: language, empty: empty, font: font);
  env.store.updateSettings((s) => s.copyWith(pieceMeanings: notes));
  final words = WordController(repo: env.repo, store: env.store);
  addTearDown(words.dispose);
  final nav = RecordingAppNav();
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final phone = size == ShotSize.phone;
  await pumpShot(
    tester,
    AppFrame(
      repo: env.repo,
      store: env.store,
      nav: nav,
      brightness: brightness,
      child: phone
          ? WordSheet(controller: words)
          : Builder(
              builder: (context) => Align(
                alignment: Alignment.centerRight,
                child: SizedBox(
                  width: WindowClass.forWidth(size.size.width).wordPaneWidth,
                  child: WordPanel(controller: words, onClose: words.close),
                ),
              ),
            ),
    ),
    size,
  );
  if (phone) {
    tester.view.physicalSize = window * size.pixelRatio;
    await settle(tester);
  }
  if (loc != null) {
    await _open(tester, env, words, loc, origin: origin);
    if (phone) {
      await tester.dragFrom(Offset(180, window.height / 2), Offset(0, -window.height));
      await settle(tester);
    }
  }
  return (env: env, words: words, nav: nav);
}

Future<void> _open(
  WidgetTester tester,
  ShotEnv env,
  WordController words,
  WordLoc loc, {
  WordOrigin origin = WordOrigin.reader,
}) async {
  await tester.runAsync(() async => words.open(await env.repo.wordAt(loc), origin: origin));
  await settle(tester);
}

Future<void> _tap(WidgetTester tester, FinderBase<Element> finder) async {
  await tester.tap(finder);
  await settle(tester);
}

/// Lets an undo bar run out: it has a timer.
Future<void> _endUndo(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 7));
  await settle(tester);
}

/// What the panel shows but does not write itself: the transliteration, the
/// names of `lib/core/grammar.dart`, and the texts of the veil and of the key to
/// the marks.
Set<String> _notMine(WidgetTester tester, QuranRepo repo, Word word) {
  final lemma = repo.lemmaOf(word);
  final family = lemma == null ? null : familyInfo(lemma.formAt(word.loc));
  return {
    word.translit,
    noFamily,
    if (lemma != null) lemmaTextLabel(lemma),
    if (family != null) ...[family.title, family.short, family.meaning],
    for (var i = 0; i < word.segments.length; i++) ...[
      ...segmentLabelParts(word, i),
      '(${segmentMeaning(word, i)})',
    ],
    for (final (:label, :value, :remark) in Grammar.factsOf(word)) ...[
      label,
      value,
      if (remark != l10n.word.withArticle) remark,
    ],
    for (final type in [Veil, MarksKey])
      for (final element in find.byType(type).evaluate())
        for (final text
            in find
                .descendant(
                  of: find.byElementPredicate((e) => e == element),
                  matching: find.byType(RichText),
                )
                .evaluate())
          (text.widget as RichText).text.toPlainText(),
  };
}

/// [expectNothingCut] for the panel, but for two kinds of text. A note holds its
/// pencil, and text with a widget in it cannot be asked for its narrowest
/// width; an overflow there shows in the pictures. And the longest words are
/// wider in Latin letters than the room beside the word, in English as well.
void _expectNothingCut(WidgetTester tester, {required Finder within, String translit = ''}) {
  for (final element in find.descendant(of: within, matching: find.byType(RichText)).evaluate()) {
    final box = element.renderObject! as RenderParagraph;
    final text = box.text.toPlainText();
    expect(box.didExceedMaxLines, isFalse, reason: 'cut: "$text"');
    if (text == translit || text.contains('\uFFFC')) continue;
    final needed = box.softWrap ? box.getMinIntrinsicWidth(double.infinity) : box.textSize.width;
    expect(box.size.width, greaterThanOrEqualTo(needed - 1), reason: 'too wide: "$text"');
  }
}

/// The meaning in the panel, which is set larger than all around it.
Finder _meaning(Word word) => find.byWidgetPredicate(
  (w) => w is Text && w.data == word.gloss.trim() && w.style?.fontSize == 21,
);

void _expectBangla(WidgetTester tester, _Panel panel) {
  expect(tester.takeException(), isNull);
  final within = find.byType(WordPanel);
  _expectNothingCut(tester, within: within, translit: panel.words.word!.translit);
  expect(
    latinTexts(tester, within: within, except: _notMine(tester, panel.env.repo, panel.words.word!)),
    isEmpty,
  );
}

/// The texts of the breakdown that are not Arabic.
List<String> _breakdown(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(of: find.byType(Breakdown), matching: find.byType(Text)),
  ))
    if (text.data case final String data when data != '+' && !hasArabic(data)) data,
];

// ----------------------------------------------------------------- in Bangla

void _inBangla() {
  const words = {
    'verb': _amana,
    'noun': WordLoc(2, 7, 11), // عَذَابٌ
    'participle': WordLoc(2, 2, 7), // لِّلْمُتَّقِينَ
    'particle': _min,
    'no-root': WordLoc(2, 3, 1), // ٱلَّذِينَ
    'long': _long,
    'six-forms': WordLoc(2, 257, 5), // يُخْرِجُهُم
    'outside': WordLoc(39, 45, 5), // ٱشْمَأَزَّتْ
    'letters': _letters,
  };
  for (final MapEntry(key: name, value: loc) in words.entries) {
    for (final (at, size, textScale, brightness) in [
      ('360', ShotSize.phone, 1.0, Brightness.dark),
      ('360-large', ShotSize.phone, 1.3, Brightness.light),
      ('tablet', ShotSize.tablet, 1.0, Brightness.light),
      ('landscape', ShotSize.tabletLandscape, 1.0, Brightness.dark),
      ('desktop', ShotSize.desktop, 1.0, Brightness.light),
      ('desktop-large', ShotSize.desktop, 1.3, Brightness.dark),
    ]) {
      shotTest('$name, $at', (tester) async {
        final panel = await _pump(
          tester,
          loc: loc,
          size: size,
          textScale: textScale,
          brightness: brightness,
        );
        final (:env, :words, nav: _) = panel;
        if (words.lemma case final lemma?) {
          // Notes of the seeded store are in English.
          if (env.store.entryOf(lemma)?.note.isNotEmpty ?? false) {
            env.store.setNote(lemma, 'নিরাপত্তা → ভরসা করা → বিশ্বাস করা');
          }
          if (env.repo.rootOf(lemma) case final root?) {
            if (env.store.rootNote(root).isNotEmpty) {
              env.store.setRootNote(root, 'নিরাপত্তা, ভয় থেকে মুক্ত থাকা');
            }
          }
          await settle(tester);
          _expectBangla(tester, panel);
          await snap(tester, 'bn-word-$name-$at-hidden');
          words.revealAll();
          await settle(tester);
        }
        _expectBangla(tester, panel);
        await snap(tester, 'bn-word-$name-$at');
      });
    }
  }

  shotTest('an ordinary phone, as the sheet opens', (tester) async {
    final panel = await _pump(tester, loc: _yuqin, window: const Size(360, 740));
    _expectBangla(tester, panel);
    await snap(tester, 'bn-word-sheet');
  });

  shotTest('the pane without a word', (tester) async {
    final (:env, words: _, nav: _) = await _pump(tester, size: ShotSize.tablet, empty: true);
    expect(find.text('দেখতে ও সংগ্রহে রাখতে শব্দে চাপুন।'), findsOneWidget);
    await snap(tester, 'bn-word-none');
    env.store.updateSettings((s) => s.copyWith(collectOnTap: false));
    await tester.pump();
    expect(find.text('দেখতে শব্দে চাপুন। সংগ্রহে রাখতে চেপে ধরুন।'), findsOneWidget);
  });

  shotTest('collecting, remembering, removing', (tester) async {
    final panel = await _pump(tester, loc: _yuqin, textScale: 1.3, window: const Size(360, 900));
    final (:env, :words, nav: _) = panel;
    Finder message(String text) => find.byWidgetPredicate(
      (w) => w is Text && (w.textSpan?.toPlainText().startsWith(text) ?? false),
    );
    void whole(Finder text) => expect(
      tester
          .renderObject<RenderParagraph>(
            find.descendant(of: text, matching: find.byType(RichText)).first,
          )
          .didExceedMaxLines,
      isFalse,
    );

    await _tap(tester, find.text('সংগ্রহে রাখুন'));
    expect(message('সংগ্রহে রাখা হলো:'), findsOneWidget);
    whole(message('সংগ্রহে রাখা হলো:'));
    _expectBangla(tester, panel);
    await snap(tester, 'bn-word-collected');

    await _tap(tester, find.text('মুখস্থ হয়েছে'));
    expect(message('মুখস্থ বলে রাখা হলো'), findsOneWidget);
    expect(find.text('আবার শিখব'), findsOneWidget);
    await snap(tester, 'bn-word-remembered');
    words.revealAll();
    await settle(tester);
    await _tap(tester, find.bySemanticsLabel('মূল জানা'));
    expect(message('আবার শিখছি'), findsOneWidget);
    await _endUndo(tester);

    await _tap(tester, find.text('সংগ্রহে আছে'));
    expect(tester.takeException(), isNull);
    expectNothingCut(tester, within: find.byType(AppDialog));
    expect(latinTexts(tester, within: find.byType(AppDialog)), isEmpty);
    await snap(tester, 'bn-word-remove');
    await _tap(tester, find.text('বাদ দিন'));
    expect(env.store.markOf(words.lemma!).collected, isFalse);
    await snap(tester, 'bn-word-removed');
    // The undo bar keeps to one line (lib/ui/shell/undo_bar.dart): at 1.3 on
    // the smallest phone this message is cut there, at the normal size it is not.
    tester.platformDispatcher.textScaleFactorTestValue = 1;
    await tester.pump();
    whole(message('সংগ্রহ থেকে বাদ দেওয়া হলো'));
    await _endUndo(tester);
  });

  testWidgets('what is heard is in whole phrases', (tester) async {
    final semantics = tester.ensureSemantics();
    final (:env, :words, nav: _) = await _pump(
      tester,
      loc: _yuqin,
      size: ShotSize.tablet,
      origin: WordOrigin.form,
    );
    void heard(Pattern label) => expect(find.bySemanticsLabel(label), findsOneWidget);
    heard('শব্দটি বন্ধ করুন');
    heard('মূল দেখুন, আগে দেখা');
    heard('বাব দেখুন');
    heard('অর্থ দেখুন');
    heard('ব্যাকরণ দেখুন');
    heard('${words.word!.translit}। ফে’ল। কুরআনে খুলুন: ২:৪, ১২ নম্বর শব্দ');
    words.revealAll();
    await settle(tester);
    for (final name in ['মূল জানা', 'বাব জানা', 'অর্থ জানা']) {
      heard(name);
    }
    final root = env.repo.rootOf(words.lemma)!;
    heard('${root.spaced}। মূলের পাতা খুলুন, কুরআনে ${l10n.common.number(root.count)} বার');
    heard('কুরআনের ${l10n.common.number(words.lemma!.count)}টি জায়গাই দেখুন');
    env.store.setRootNote(root, 'নিশ্চিত হওয়া');
    await settle(tester);
    heard('মূলের নোট: নিশ্চিত হওয়া। বদলাতে চাপুন');
    env.store.setRootNote(root, 'নিশ্চিত হওয়া।');
    await settle(tester);
    heard('মূলের নোট: নিশ্চিত হওয়া। বদলাতে চাপুন');
    await _tap(tester, find.text(familyInfo(4)!.short));
    expect(find.bySemanticsLabel('নোট লিখুন'), findsOneWidget);
    semantics.dispose();
  });
}

// ------------------------------------------------------------ another language

void _languageChanges() {
  /// Changes the setting, waits for the data and for [surah], which the
  /// controller may have to read again.
  Future<void> change(WidgetTester tester, ShotEnv env, AppLanguage language, int surah) async {
    env.store.updateSettings((s) => s.copyWith(language: language));
    await tester.pump();
    await dataIn(tester, env.repo, language);
    await tester.runAsync(() => env.repo.surah(surah));
    await tester.pump();
  }

  for (final (name, loc) in [
    ('in the surah used last', _amana),
    ('in a surah that is not in memory', const WordLoc(59, 2, 12)),
  ]) {
    testWidgets('the same word stays open, as far revealed as it was, $name', (tester) async {
      final (:env, :words, nav: _) = await _pump(
        tester,
        loc: loc,
        size: ShotSize.tablet,
        language: AppLanguage.en,
      );
      final repo = env.repo;
      late final Map<AppLanguage, String> gloss;
      final english = words.word!.gloss;
      words
        ..reveal(Flag.root)
        ..reveal(Flag.meaning);
      if (words.lemma!.hasFamily) expect(words.isHidden(Flag.family), isTrue);
      await settle(tester);
      // So that there is something to lose.
      await tester.drag(find.byType(WordPanel), const Offset(0, -60));
      await settle(tester);
      ScrollPosition scroll() => tester
          .state<ScrollableState>(
            find.descendant(of: find.byType(WordPanel), matching: find.byType(Scrollable)).first,
          )
          .position;
      final at = scroll().pixels;
      final panel = tester.state(find.byType(WordPanel));
      final hidden = [for (final flag in Flag.values) words.isHidden(flag)];
      expect(_meaning(words.word!), findsOneWidget);

      await change(tester, env, AppLanguage.bn, loc.surah);
      await settle(tester);
      gloss = {AppLanguage.bn: words.word!.gloss, AppLanguage.en: english};
      expect(gloss[AppLanguage.bn], isNot(english));
      expect(gloss[AppLanguage.bn], matches('[\u0980-\u09FF]'));

      for (final language in [AppLanguage.bn, AppLanguage.en, AppLanguage.bn]) {
        await change(tester, env, language, loc.surah);
        await settle(tester);
        expect(words.word!.loc, loc);
        expect(words.word!.gloss, gloss[language]);
        expect(_meaning(words.word!), findsOneWidget);
        expect([for (final flag in Flag.values) words.isHidden(flag)], hidden);
        expect(tester.state(find.byType(WordPanel)), same(panel));
        if (scroll().maxScrollExtent >= at) expect(scroll().pixels, closeTo(at, 0.1));
        expect(find.text(L10n.of(language).word.breakdown), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
      expect(
        latinTexts(
          tester,
          within: find.byType(WordPanel),
          except: {
            ..._notMine(tester, repo, words.word!),
            // His own notes.
            for (final element
                in find
                    .descendant(of: find.byType(WordPanel), matching: find.byType(RichText))
                    .evaluate())
              if ((element.widget as RichText).text.toPlainText() case final text
                  when text.contains('safety') || text == 'fear' || text == 'believe')
                text,
          },
        ),
        isEmpty,
      );
    });
  }

  testWidgets('a word that is closed or left meanwhile does not come back', (tester) async {
    final (:env, :words, nav: _) = await _pump(
      tester,
      loc: const WordLoc(59, 2, 12),
      size: ShotSize.tablet,
      language: AppLanguage.en,
    );
    env.store.updateSettings((s) => s.copyWith(language: AppLanguage.bn));
    await dataIn(tester, env.repo, AppLanguage.bn);
    words.close();
    await tester.runAsync(() => env.repo.surah(59));
    await settle(tester);
    expect(words.word, isNull);
  });
}

// ------------------------------------------------------------ harf and pronouns

/// Notes as the app will have them, for the pieces these tests open.
PieceNote? _fakeNote(Word word, int index) {
  final bangla = appLanguage.value == AppLanguage.bn;
  final tags = word.segments[index].tags;
  if (tags.has('EMPH')) {
    return bangla
        ? const PieceNote(
            label: 'নূনে তা’কীদ',
            kind: 'নূনে তা’কীদ মুযারে ও আমরের শেষে বসে কথাটিতে জোর দেয়।',
            remark: 'শুধু জোর দিতে',
          )
        : const PieceNote(
            label: 'heavy nūn',
            kind: 'The nūn of emphasis stands at the end of a verb and stresses it.',
            remark: 'only for stress',
          );
  }
  if (tags.has('PRON')) {
    return bangla
        ? const PieceNote(
            label: 'কর্ম-যমীর',
            kind: 'ফে’লের সঙ্গে জুড়ে থাকা যমীর, যার ওপর কাজটি হয়।',
            term: 'ضمير',
            meaning: 'তাদের',
          )
        : const PieceNote(
            label: 'pronoun · object',
            kind: 'A pronoun joined to a verb: the one it is done to.',
            term: 'ضمير',
            meaning: 'them',
          );
  }
  if (tags.pos == 'P' && !tags.has('DET')) {
    return bangla
        ? const PieceNote(
            label: 'হারফে জার',
            kind: 'হারফে জার তার পরের ইসমকে মাজরূর করে।',
            term: 'حرف جر',
            meaning: 'থেকে, মধ্যে',
          )
        : const PieceNote(
            label: 'harf of jarr',
            kind: 'A harf of jarr puts the noun after it in jarr.',
            term: 'حرف جر',
            meaning: 'from, of',
          );
  }
  return null;
}

void _pieceNotes() {
  const kind = 'A harf of jarr puts the noun after it in jarr.';

  /// Puts the fake notes in place for one test.
  void fake() {
    debugPieceNotes = _fakeNote;
    addTearDown(() => debugPieceNotes = null);
  }

  testWidgets('off is as it was, and the setting works at once', (tester) async {
    fake();
    final (:env, words: _, nav: _) = await _pump(
      tester,
      loc: _bismi,
      size: ShotSize.tablet,
      language: AppLanguage.en,
    );
    final off = ['Breakdown', 'preposition', '(with, by, in)', 'noun'];
    expect(_breakdown(tester), off);
    expect(
      find.descendant(of: find.byType(Breakdown), matching: find.byType(Tappable)),
      findsNothing,
    );
    final height = tester.getSize(find.byType(Breakdown)).height;

    env.store.updateSettings((s) => s.copyWith(pieceMeanings: true));
    await settle(tester);
    expect(_breakdown(tester), ['Breakdown', 'harf of jarr', '(from, of)', 'noun']);
    expect(tester.getSize(find.byType(Breakdown)).height, height, reason: 'nothing is open');

    await _tap(tester, find.text('harf of jarr'));
    expect(find.text(kind), findsOneWidget);
    env.store.updateSettings((s) => s.copyWith(pieceMeanings: false));
    await settle(tester);
    expect(_breakdown(tester), off);
    expect(tester.getSize(find.byType(Breakdown)).height, height);
    env.store.updateSettings((s) => s.copyWith(pieceMeanings: true));
    await settle(tester);
    expect(find.text(kind), findsNothing, reason: 'it starts closed again');
  });

  testWidgets('the word itself says its meaning only after "Guess first"', (tester) async {
    fake();
    final (:env, :words, nav: _) = await _pump(
      tester,
      loc: _min,
      size: ShotSize.tablet,
      language: AppLanguage.en,
      notes: true,
    );
    expect(words.isHidden(Flag.meaning), isTrue);
    expect(_breakdown(tester), ['Breakdown', 'harf of jarr']);
    // What the kind does gives nothing away.
    await _tap(tester, find.text('harf of jarr'));
    expect(find.text(kind), findsOneWidget);
    expect(_breakdown(tester), isNot(contains('(from, of)')));
    words.reveal(Flag.meaning);
    await settle(tester);
    expect(_breakdown(tester), containsAll(['harf of jarr', '(from, of)', kind]));

    words.close();
    await settle(tester);
    env.store.updateSettings((s) => s.copyWith(selfTest: false));
    await _open(tester, env, words, _min);
    expect(_breakdown(tester), ['Breakdown', 'harf of jarr', '(from, of)']);

    // What is attached to the word says its meaning at once; a remark has no
    // brackets.
    env.store.updateSettings((s) => s.copyWith(selfTest: true));
    await _open(tester, env, words, const WordLoc(29, 10, 21)); // لَيَقُولُنَّ
    expect(words.isHidden(Flag.meaning), isTrue);
    expect(_breakdown(tester), containsAll(['heavy nūn', 'only for stress', 'verb', 'imperfect']));
  });

  testWidgets('a tap opens the line, moves it, and closes it', (tester) async {
    fake();
    final semantics = tester.ensureSemantics();
    final (:env, words: _, nav: _) = await _pump(
      tester,
      loc: const WordLoc(2, 257, 5), // يُخْرِجُهُم
      size: ShotSize.tablet,
      language: AppLanguage.en,
      notes: true,
    );
    const pronoun = 'A pronoun joined to a verb: the one it is done to.';
    final closed = tester.getSize(find.byType(Breakdown)).height;
    Finder piece(String label) =>
        find.ancestor(of: find.text(label), matching: find.byType(Tappable));
    SemanticsNode node(String label) => tester.getSemantics(
      find.bySemanticsLabel(RegExp('^(.*\n)?${RegExp.escape(label)}(\n.*)?\$')),
    );

    expect(
      find.descendant(of: find.byType(Breakdown), matching: find.byType(Tappable)),
      findsOneWidget,
      reason: 'the verb has no note',
    );
    expect(
      node('pronoun · object'),
      isSemantics(hasTapAction: true, isButton: true, hasExpandedState: true, isExpanded: false),
    );
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));

    // By keyboard.
    final focus = Focus.of(tester.element(find.text('pronoun · object')));
    focus.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await settle(tester);
    expect(find.text(pronoun), findsOneWidget);
    expect(find.text('ضمير'), findsOneWidget);
    expect(
      tester.getSemantics(find.text(pronoun)),
      // The Arabic is embedded right to left.
      isSemantics(label: '$pronoun\n\u202Bضمير\u202C', isLiveRegion: true),
    );
    expect(node('pronoun · object'), isSemantics(isExpanded: true));
    expect(tester.getSize(find.byType(Breakdown)).height, greaterThan(closed));
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await settle(tester);
    expect(find.text(pronoun), findsNothing);
    expect(tester.getSize(find.byType(Breakdown)).height, closed);

    // From one piece to another: فَأَسْقَيْنَـٰكُمُوهُ has several.
    final words = tester.widget<WordPanel>(find.byType(WordPanel)).controller;
    await _open(tester, env, words, _long);
    await _tap(tester, piece('pronoun · object').last);
    expect(find.text(pronoun), findsOneWidget);
    await _tap(tester, piece('harf of jarr').first);
    expect(find.text(pronoun), findsNothing);
    expect(find.text(kind), findsOneWidget);
    await _tap(tester, piece('harf of jarr').first);
    expect(find.text(kind), findsNothing);
    semantics.dispose();
  });

  for (final language in AppLanguage.values) {
    for (final (name, loc) in [
      ('min', _min),
      ('long', _long),
      ('bismi', _bismi),
      ('yaqulunna', const WordLoc(29, 10, 21)),
      ('yukhrijuhum', const WordLoc(2, 257, 5)),
    ]) {
      for (final (at, size, textScale, brightness) in [
        ('360-large', ShotSize.phone, 1.3, Brightness.light),
        ('tablet', ShotSize.tablet, 1.0, Brightness.dark),
        ('desktop', ShotSize.desktop, 1.0, Brightness.light),
      ]) {
        shotTest('$name, $at, ${language.name}', (tester) async {
          fake();
          final panel = await _pump(
            tester,
            loc: loc,
            size: size,
            textScale: textScale,
            brightness: brightness,
            language: language,
            notes: true,
          );
          panel.words.revealAll();
          await settle(tester);
          final pieces = find.descendant(
            of: find.byType(Breakdown),
            matching: find.byType(Tappable),
          );
          await _tap(tester, pieces.last);
          expect(tester.takeException(), isNull);
          expectNothingCut(tester, within: find.byType(Breakdown));
          final box = tester.getRect(find.byType(Breakdown));
          for (final element
              in find
                  .descendant(of: find.byType(Breakdown), matching: find.byType(RichText))
                  .evaluate()) {
            final text = tester.getRect(find.byElementPredicate((e) => e == element));
            expect(text.left, greaterThanOrEqualTo(box.left - 0.1));
            expect(text.right, lessThanOrEqualTo(box.right + 0.1));
          }
          if (language == AppLanguage.bn) {
            expect(
              latinTexts(
                tester,
                within: find.byType(Breakdown),
                except: _notMine(tester, panel.env.repo, panel.words.word!),
              ),
              isEmpty,
            );
          }
          await snap(tester, '${language.name}-word-notes-$name-$at');
        });
      }
    }
  }
}

// ------------------------------------------------------------------ pictures

void _pictures() {
  late List<Uri> opened;
  late List<String> felt;

  void fakeBrowser(WidgetTester tester, {bool opens = true}) {
    opened = [];
    felt = [];
    debugLinkOpener = (link) async {
      opened.add(link);
      return opens;
    };
    addTearDown(() => debugLinkOpener = null);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (
      call,
    ) async {
      if (call.method == 'HapticFeedback.vibrate') felt.add('${call.arguments}');
      return null;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
  }

  for (final language in AppLanguage.values) {
    testWidgets('a long press on the meaning searches for the English, ${language.name}', (
      tester,
    ) async {
      fakeBrowser(tester);
      final (:env, :words, nav: _) = await _pump(
        tester,
        loc: _amana,
        size: ShotSize.tablet,
        language: language,
      );
      // Hidden, it is not there to be pressed.
      for (final element in find.byType(Veil).evaluate().toList()) {
        await tester.longPress(find.byElementPredicate((e) => e == element));
        await settle(tester);
      }
      expect(opened, isEmpty);
      words.revealAll();
      await settle(tester);

      final meaning = _meaning(words.word!);
      await tester.longPressAt(tester.getTopLeft(meaning) + const Offset(20, 2));
      await settle(tester);
      expect(opened, [pictureSearch(words.lemma!.glossEn)]);
      expect(felt, ['HapticFeedbackType.lightImpact']);
      expect(words.isEditing, isFalse);

      // The lower part, where a tap is for the note, and the tap is still.
      final low = tester.getBottomLeft(meaning) + const Offset(20, -3);
      await tester.longPressAt(low);
      await settle(tester);
      expect(opened, hasLength(2));
      expect(words.isEditing, isFalse);
      await tester.tapAt(low);
      await settle(tester);
      expect(words.isEditing, isTrue);
      expect(opened, hasLength(2));
      words.endEditing();
      await settle(tester);

      // On the note itself a long press is nothing.
      await tester.longPress(find.bySemanticsLabel(RegExp('^${l10n.common.morphNote}')));
      await settle(tester);
      expect(opened, hasLength(2));
      words.endEditing();
      await settle(tester);
      expect(env.store.entryOf(words.lemma!)!.note, isNotEmpty);
    });
  }

  testWidgets('a word without a dictionary entry: the gloss of its place', (tester) async {
    fakeBrowser(tester);
    final (env: _, :words, nav: _) = await _pump(
      tester,
      loc: _letters,
      size: ShotSize.tablet,
      language: AppLanguage.en,
    );
    await tester.longPress(_meaning(words.word!));
    await settle(tester);
    expect(opened, [pictureSearch(words.word!.gloss)]);
  });

  testWidgets('a browser that does not open is told', (tester) async {
    fakeBrowser(tester, opens: false);
    final (env: _, :words, nav: _) = await _pump(tester, loc: _amana, size: ShotSize.tablet);
    words.revealAll();
    await settle(tester);
    await tester.longPressAt(tester.getTopLeft(_meaning(words.word!)) + const Offset(20, 2));
    await settle(tester);
    expect(
      find.byWidgetPredicate(
        (w) => w is Text && w.textSpan?.toPlainText() == 'ব্রাউজার খোলা যায়নি',
      ),
      findsOneWidget,
    );
    expect(find.text('ফিরিয়ে নিন'), findsNothing);
    await _endUndo(tester);
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.macOS]) {
    testWidgets('a screen reader can do it and is told, ${platform.name}', (tester) async {
      debugDefaultTargetPlatformOverride = platform;
      try {
        fakeBrowser(tester);
        final semantics = tester.ensureSemantics();
        final (env: _, :words, nav: _) = await _pump(
          tester,
          loc: _amana,
          size: ShotSize.tablet,
          language: AppLanguage.en,
        );
        words.revealAll();
        await settle(tester);
        final node = tester.getSemantics(_meaning(words.word!));
        expect(
          node,
          platform == TargetPlatform.android
              ? isSemantics(
                  label: words.word!.gloss.trim(),
                  hasLongPressAction: true,
                  onLongPressHint: 'see pictures of this meaning',
                )
              : isSemantics(
                  label: words.word!.gloss.trim(),
                  hasLongPressAction: true,
                  hint: 'Long press for pictures of this meaning',
                ),
        );
        await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
        tester.semantics.longPress(find.semantics.byLabel(words.word!.gloss.trim()));
        await settle(tester);
        expect(opened, [pictureSearch(words.lemma!.glossEn)]);
        semantics.dispose();
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  }
}
