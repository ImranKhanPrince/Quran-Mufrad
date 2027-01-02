import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/features/revise/card_answers.dart';
import 'package:mufradat/features/revise/edge_fades.dart';
import 'package:mufradat/features/revise/flashcard_view.dart';
import 'package:mufradat/features/revise/revise_session.dart';
import 'package:mufradat/features/revise/session_view.dart';
import 'package:mufradat/l10n/l10n.dart';
import 'package:mufradat/ui/ayah/ayah.dart';
import 'package:mufradat/ui/shell/shell.dart';
import 'package:mufradat/ui/widgets/widgets.dart';

import 'support/bangla.dart';
import 'support/shots.dart';

/// The flashcard and the bar of a session in Bangla, the meanings of harf and
/// pronouns on the card, and the pictures of a meaning. Look at the pictures in
/// `test/shots/out` (bn-card-…).
const _verb = WordLoc(2, 3, 2); // يُؤْمِنُونَ: root, family and meaning
const _noun = WordLoc(2, 2, 2); // ٱلْكِتَـٰبُ: no family
const _harf = WordLoc(2, 4, 8); // مِن: only a meaning, the main piece a harf
const _pronouns = WordLoc(2, 3, 7); // رَزَقْنَـٰهُمْ: verb and two pronouns
const _three = WordLoc(2, 3, 6); // وَمِمَّا: two harf before the main piece
const _stress = WordLoc(2, 8, 11); // بِمُؤْمِنِينَ: a harf that only adds stress
const _long = WordLoc(2, 282, 10); // in the longest ayah

/// A window of the shots: its size, the text size and the theme.
typedef _Window = ({String name, ShotSize size, Size? exact, double scale, Brightness theme});

const _small = Size(360, 800);

const List<_Window> _windows = [
  (name: '360', size: ShotSize.phone, exact: _small, scale: 1.3, theme: Brightness.light),
  (name: '360-dark', size: ShotSize.phone, exact: _small, scale: 1.3, theme: Brightness.dark),
  (name: 'tablet', size: ShotSize.tablet, exact: null, scale: 1, theme: Brightness.light),
  (name: 'tablet-dark', size: ShotSize.tablet, exact: null, scale: 1, theme: Brightness.dark),
  (name: 'desktop', size: ShotSize.desktop, exact: null, scale: 1, theme: Brightness.light),
  (name: 'desktop-dark', size: ShotSize.desktop, exact: null, scale: 1, theme: Brightness.dark),
];

void main() {
  for (final window in _windows) {
    shotTest('the card in Bangla, ${window.name}', (tester) async {
      final env = await _env(tester, [_verb, _noun, _harf]);
      final session = await _open(tester, env, window);
      expect(_position('১ / ৩'), findsOneWidget);
      expect(find.text(l10n.card.endSession), findsOneWidget);
      expect(find.text('এড়িয়ে যান'), findsOneWidget);
      _expectBangla(tester, session);
      await snap(tester, 'bn-card-front-${window.name}');

      await _tap(tester, 'দেখুন');
      for (final label in ['মূল', 'বাব', 'অর্থ']) {
        expect(find.text(label), findsWidgets);
      }
      expect(find.text('কোনগুলো পেরেছেন?'), findsOneWidget);
      // Asked for the first time: the why line and, in place of "Last time",
      // the line of the marks (revise spec 2.3).
      expect(find.text('প্রথমবার'), findsNWidgets(2));
      expect(find.text('এবার'), findsOneWidget);
      expect(find.text('মুখস্থ হয়েছে'), findsOneWidget);
      expect(find.text('পরের শব্দ'), findsOneWidget);
      expect(find.textContaining('×'), findsOneWidget);
      expect(find.textContaining(RegExp('[0-9]+×')), findsNothing, reason: 'Bangla digits');
      _expectBangla(tester, session);
      await snap(tester, 'bn-card-neutral-${window.name}');

      await _grade(tester, Flag.root);
      expect(find.text('পেরেছি'), findsOneWidget);
      expect(find.text('এখনো না'), findsNWidgets(2));
      _expectBangla(tester, session);
      await snap(tester, 'bn-card-${window.name}');
      await _scrollToEnd(tester);
      await snap(tester, 'bn-card-end-${window.name}');
    });

    shotTest('one and two answers, and the last card, ${window.name}', (tester) async {
      final env = await _env(tester, [_noun, _harf]);
      final session = await _open(tester, env, window);
      await _tap(tester, 'দেখুন');
      expect(find.text('প্রযোজ্য নয়'), findsOneWidget);
      _expectBangla(tester, session);
      await snap(tester, 'bn-card-two-${window.name}');

      await _tap(tester, 'পরের শব্দ');
      await _tap(tester, 'দেখুন');
      expect(find.text('মূল নেই'), findsOneWidget);
      expect(find.text('প্রযোজ্য নয়'), findsNWidgets(2));
      expect(find.text('শেষ করুন'), findsNWidgets(2), reason: 'the bar, and the last card');
      _expectBangla(tester, session);
      await snap(tester, 'bn-card-one-${window.name}');
    });
  }

  shotTest('the hint beside the question, and no room for it', (tester) async {
    for (final (name, width, scale, hint) in [
      ('360', 360.0, 1.0, true),
      ('320-large', 320.0, 1.3, false),
    ]) {
      final env = await _env(tester, [_verb]);
      final window = (
        name: name,
        size: ShotSize.phone,
        exact: Size(width, 800),
        scale: scale,
        theme: Brightness.light,
      );
      final session = await _open(tester, env, window);
      await _tap(tester, 'দেখুন');
      expect(find.text('যেগুলো জানতেন, চাপুন'), hint ? findsOneWidget : findsNothing);
      _expectBangla(tester, session);
      await snap(tester, 'bn-card-hint-$name');
      await tester.pumpWidget(const SizedBox());
    }
  });

  shotTest('a long ayah, and the bar after "Mark remembered"', (tester) async {
    for (final window in [_windows[0], _windows[5]]) {
      final env = await _env(tester, [_long, _verb]);
      final session = await _open(tester, env, window);
      expect(find.text('পুরো আয়াত দেখুন'), findsOneWidget);
      expect(find.text('সূরা আল-বাকারা ২:২৮২'), findsNothing);
      expect(find.text('আল-বাকারা ২:২৮২'), findsOneWidget);
      _expectBangla(tester, session);
      await snap(tester, 'bn-card-long-${window.name}');
      await _tap(tester, 'দেখুন');
      await _tap(tester, 'মুখস্থ হয়েছে');
      expect(find.text('মুখস্থ বলে রাখা হলো'), findsOneWidget);
      expect(find.text('ফিরিয়ে নিন'), findsOneWidget);
      await snap(tester, 'bn-card-remembered-${window.name}');
      await tester.pump(const Duration(seconds: 7));
      await settle(tester);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('what a screen reader hears of the bar and the grading', (tester) async {
    final env = await _env(tester, [_verb, _noun, _harf]);
    final handle = tester.ensureSemantics();
    await _open(tester, env, _windows[2]);
    expect(find.bySemanticsLabel('৩টির মধ্যে ১ নম্বর শব্দ'), findsOneWidget);
    await _tap(tester, 'দেখুন');
    expect(find.bySemanticsLabel('মূল, এখনো না'), findsOneWidget);
    await _grade(tester, Flag.root);
    expect(find.bySemanticsLabel('মূল, পেরেছি'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('মূলের পাতা খুলুন, কুরআনে [০-৯,]+ বার')), findsOneWidget);
    handle.dispose();
  });

  shotTest('a dialog says in Bangla how to leave it', (tester) async {
    for (final window in [_windows[0], _windows[5]]) {
      final env = await _env(tester, [_verb]);
      await _open(tester, env, window);
      final context = tester.element(find.byType(SessionView));
      showAppDialog(
        context,
        title: 'শব্দটি বাদ দেবেন?',
        text: 'চিহ্ন ও নোট মুছে যাবে।',
        cancel: 'রেখে দিন',
        confirm: 'বাদ দিন',
        danger: true,
      );
      await settle(tester);
      expect(
        tester.widgetList<ModalBarrier>(find.byType(ModalBarrier)).last.semanticsLabel,
        'বন্ধ করুন',
      );
      expectNothingCut(tester, within: find.byType(AppDialog));
      await snap(tester, 'bn-card-dialog-${window.name}');
      await tester.tapAt(const Offset(4, 4));
      await settle(tester);
      await tester.pumpWidget(const SizedBox());
    }
  });

  group('meanings of harf and pronouns', () {
    for (final window in _windows) {
      shotTest('on the card, ${window.name}', (tester) async {
        _fakeNotes();
        for (final (name, loc) in [
          ('pronouns', _pronouns),
          ('harf', _harf),
          ('three', _three),
          ('stress', _stress),
        ]) {
          final env = await _env(tester, [loc]);
          env.store.updateSettings((s) => s.copyWith(pieceMeanings: true));
          final session = await _open(tester, env, window);
          // Where the ayah is in the card, wherever that has been scrolled to.
          double ayah() => tester.getTopLeft(find.byType(AyahBlock)).dy + _scroll(tester).pixels;
          final before = ayah();
          await _tap(tester, 'দেখুন');
          if (window.size != ShotSize.phone) {
            expect(ayah(), closeTo(before, 0.01), reason: name);
          }
          switch (name) {
            case 'pronouns':
              expect(find.text('(আমরা)'), findsOneWidget);
              expect(find.text('(তাদেরকে)'), findsOneWidget);
            case 'harf':
              expect(find.text('হারফে জার'), findsOneWidget);
              expect(find.text('(থেকে)'), findsOneWidget);
            case 'three':
              expect(find.text('(আর)'), findsOneWidget);
              expect(find.text('(থেকে)'), findsOneWidget);
              expect(find.text('(যা)'), findsOneWidget);
            case 'stress':
              // A remark stands without brackets.
              expect(find.text('শুধু জোর দিতে'), findsOneWidget);
          }
          _expectBangla(tester, session);
          await _scrollToEnd(tester);
          await snap(tester, 'bn-card-notes-$name-${window.name}');
          await tester.pumpWidget(const SizedBox());
        }
      });
    }

    testWidgets('are off unless asked for, and follow the setting at once', (tester) async {
      // A label that is not the plain one, to tell which is shown.
      debugPieceNotes = (word, index) =>
          const PieceNote(label: 'নমুনা হারফ', kind: '', meaning: 'থেকে');
      addTearDown(() => debugPieceNotes = null);
      final env = await _env(tester, [_harf]);
      await _open(tester, env, _windows[2]);
      await _tap(tester, 'দেখুন');
      final word = env.repo.surahIfLoaded(2)!.ayah(4).words[7];
      final plain = segmentLabelParts(word, 0).first;

      void expectPlain() {
        expect(find.text(plain), findsOneWidget);
        expect(find.text('নমুনা হারফ'), findsNothing);
        expect(find.text('(থেকে)'), findsNothing);
      }

      expectPlain();
      env.store.updateSettings((s) => s.copyWith(pieceMeanings: true));
      await tester.pump();
      expect(find.text('নমুনা হারফ'), findsOneWidget);
      expect(find.text('(থেকে)'), findsOneWidget);
      expect(find.text(plain), findsNothing);

      env.store.updateSettings((s) => s.copyWith(pieceMeanings: false));
      await tester.pump();
      expectPlain();
    });

    testWidgets('say nothing of the word before the card is revealed', (tester) async {
      _fakeNotes();
      final env = await _env(tester, [_three]);
      env.store.updateSettings((s) => s.copyWith(pieceMeanings: true));
      final handle = tester.ensureSemantics();
      // From 600 wide the card keeps the room of its answer on the front. The
      // main piece of وَمِمَّا is its مِن.
      await _open(tester, env, _windows[2]);
      expect(find.text('(থেকে)').hitTestable(), findsNothing);
      final answer = find.ancestor(of: find.byType(CardWord), matching: find.byType(Visibility));
      expect(tester.widget<Visibility>(answer.first).visible, isFalse);
      expect(find.bySemanticsLabel(RegExp('থেকে')), findsNothing);
      await _tap(tester, 'দেখুন');
      expect(find.text('(থেকে)'), findsOneWidget);
      expect(find.bySemanticsLabel('হারফে জার\n(থেকে)'), findsOneWidget);
      expect(find.bySemanticsLabel('ইসমে মাওসূল\n(যা)'), findsOneWidget);
      handle.dispose();
    });
  });

  group('pictures of a meaning', () {
    late List<Uri> opened;
    late List<Object?> haptics;

    setUp(() {
      opened = [];
      haptics = [];
      debugLinkOpener = (link) async {
        opened.add(link);
        return true;
      };
      addTearDown(() => debugLinkOpener = null);
    });

    void listenToHaptics(WidgetTester tester) {
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'HapticFeedback.vibrate') haptics.add(call.arguments);
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
    }

    testWidgets('a long press opens them after "Reveal" only, and taps stay', (tester) async {
      final env = await _env(tester, [_verb, _noun]);
      listenToHaptics(tester);
      await _open(tester, env, _windows[2]);
      final word = env.repo.surahIfLoaded(2)!.ayah(3).words[1];
      final lemma = env.repo.lemmaOf(word)!;
      final meaning = find.text(word.gloss.trim());

      // The card keeps the room of the answer on its front.
      await tester.longPressAt(tester.getCenter(meaning));
      await settle(tester);
      expect(opened, isEmpty, reason: 'not before the meaning is revealed');

      await _tap(tester, 'দেখুন');
      final rect = tester.getRect(meaning);
      // The upper edge, and the part that the note's target reaches over.
      for (final at in [
        rect.topLeft + const Offset(20, 3),
        rect.bottomLeft + const Offset(20, -6),
      ]) {
        opened.clear();
        haptics.clear();
        await tester.longPressAt(at);
        await settle(tester);
        expect(opened, [pictureSearch(lemma.glossEn)]);
        expect(haptics, ['HapticFeedbackType.lightImpact']);
        expect(find.byType(EditableText), findsNothing, reason: 'no note was opened');
      }

      // A long press on the note, below the meaning, is no long press on it.
      opened.clear();
      await tester.longPressAt(rect.bottomLeft + const Offset(20, 10));
      await settle(tester);
      expect(opened, isEmpty);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);

      // A tap where the note reaches over the meaning edits the note, as ever.
      await tester.tapAt(rect.bottomLeft + const Offset(20, -6));
      await settle(tester);
      expect(opened, isEmpty);
      expect(find.byType(EditableText), findsOneWidget);
    });

    testWidgets(
      'a screen reader is told of the long press and can do it',
      (tester) async {
        final env = await _env(tester, [_verb]);
        listenToHaptics(tester);
        final handle = tester.ensureSemantics();
        await _open(tester, env, _windows[0]);
        await _tap(tester, 'দেখুন');
        final word = env.repo.surahIfLoaded(2)!.ayah(3).words[1];
        final gloss = word.gloss.trim();
        // Android names the long press; elsewhere a sentence says it.
        final android = defaultTargetPlatform == TargetPlatform.android;
        expect(
          tester.getSemantics(find.text(gloss)),
          isSemantics(
            label: gloss,
            hint: android ? '' : 'অর্থে চেপে ধরলে গুগলে ছবি খুলবে',
            onLongPressHint: android ? 'ছবি দেখুন' : null,
            hasLongPressAction: true,
          ),
        );
        tester.semantics.longPress(find.semantics.byLabel(gloss));
        await settle(tester);
        expect(opened, [pictureSearch(env.repo.lemmaOf(word)!.glossEn)]);
        handle.dispose();
      },
      variant: const TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS}),
    );

    testWidgets('a browser that cannot be opened is told of', (tester) async {
      final env = await _env(tester, [_verb]);
      listenToHaptics(tester);
      debugLinkOpener = (link) async => false;
      await _open(tester, env, _windows[0]);
      await _tap(tester, 'দেখুন');
      final word = env.repo.surahIfLoaded(2)!.ayah(3).words[1];
      await tester.longPress(find.text(word.gloss.trim()));
      await settle(tester);
      expect(find.text('ব্রাউজার খোলা যায়নি'), findsOneWidget);
      await tester.pump(const Duration(seconds: 7));
      await settle(tester);
    });
  });

  testWidgets('a running card changes its language and keeps its place', (tester) async {
    final env = await _env(tester, [_verb, _long], language: AppLanguage.en);
    final repo = env.repo;
    final session = await _open(tester, env, (
      name: 'phone',
      size: ShotSize.phone,
      exact: null,
      scale: 1,
      theme: Brightness.light,
    ));

    // The second card: the whole ayah opened, revealed, one mark, scrolled.
    await _tap(tester, 'Skip');
    await _tap(tester, 'Show the whole ayah');
    await _tap(tester, 'Reveal');
    await _grade(tester, Flag.meaning);
    final scroll = _scroll(tester);
    scroll.jumpTo(300);
    await settle(tester);
    final card = tester.state(find.byType(FlashcardView));

    // Everything on the card that comes from the Quran data.
    Future<List<String>> data() async {
      late List<String> texts;
      await tester.runAsync(() async {
        final ayah = await repo.ayahAt(_long);
        texts = [
          '${repo.meta(2).name} ${l10n.common.place(2, 282)}',
          ayah.translation.trim(),
          ayah.words[_long.word - 1].gloss.trim(),
        ];
      });
      return texts;
    }

    void expectShown(List<String> texts) {
      for (final text in texts) {
        expect(find.text(text, skipOffstage: false), findsOneWidget, reason: text);
      }
    }

    void expectKept(String position) {
      expect(tester.state(find.byType(FlashcardView)), same(card));
      expect(_position(position), findsOneWidget);
      expect(session.card.revealed, isTrue);
      expect(Flag.values.where(session.card.got), [Flag.meaning]);
      expect(tester.widget<AyahBlock>(find.byType(AyahBlock)).maxLines, isNull);
      expect(scroll.pixels, 300);
    }

    final english = await data();
    expectShown(english);
    expectKept('2 of 2');

    // Another surah was read last, so that this card's has to be read again.
    await tester.runAsync(() => repo.surah(3));
    env.store.updateSettings((s) => s.copyWith(language: AppLanguage.bn));
    await tester.pump();
    await dataIn(tester, repo, AppLanguage.bn);
    await tester.runAsync(() => repo.surah(2));
    await settle(tester);
    final bangla = await data();
    for (var i = 0; i < bangla.length; i++) {
      expect(bangla[i], isNot(english[i]));
      expect(find.text(english[i], skipOffstage: false), findsNothing);
    }
    expectShown(bangla);
    expectKept('২ / ২');
    _expectBangla(tester, session);

    env.store.updateSettings((s) => s.copyWith(language: AppLanguage.en));
    await tester.pump();
    await dataIn(tester, repo, AppLanguage.en);
    await tester.runAsync(() => repo.surah(2));
    await settle(tester);
    expectShown(english);
    expectKept('2 of 2');
  });
}

/// A store in which the words at [locs] are ready, in this order.
Future<ShotEnv> _env(
  WidgetTester tester,
  List<WordLoc> locs, {
  AppLanguage language = AppLanguage.bn,
}) async {
  final env = await ShotEnv.load(tester, empty: true, language: language);
  final repo = env.repo;
  final now = shotNow.millisecondsSinceEpoch;
  for (final (i, loc) in locs.indexed) {
    final word = repo.surahIfLoaded(loc.surah)!.ayah(loc.ayah).words[loc.word - 1];
    final lemma = repo.lemmaOf(word)!;
    env.store.restore(
      lemma,
      WordEntry(
        lemma: lemma,
        status: WordStatus.learning,
        root: false,
        family: false,
        meaning: false,
        note: loc == _verb ? 'নিরাপত্তা → ভরসা করা → বিশ্বাস করা' : '',
        sources: [loc],
        addedAt: now,
        updatedAt: now,
        sched: Sched(due: now - 1000 + i),
      ),
    );
  }
  final root = repo.rootByLetters('أمن');
  if (root != null) env.store.setRootNote(root, 'নিরাপত্তা, ভয় না থাকা');
  return env;
}

/// The running session by itself, in [window].
Future<ReviseSession> _open(WidgetTester tester, ShotEnv env, _Window window) async {
  tester.platformDispatcher.textScaleFactorTestValue = window.scale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final session = ReviseSession(env.store, limit: 20);
  addTearDown(session.dispose);
  await pumpShot(
    tester,
    AppFrame(
      repo: env.repo,
      store: env.store,
      brightness: window.theme,
      child: SessionView(session),
    ),
    window.size,
  );
  if (window.exact case final exact?) {
    tester.view.physicalSize = exact * window.size.pixelRatio;
    await settle(tester);
  }
  return session;
}

/// `expectNothingCut` of support/bangla.dart, which cannot measure a text with
/// a widget inside (the pencil behind a note): of those only a line limit can
/// cut anything.
void _expectWhole(WidgetTester tester, {required Finder within}) {
  final texts = find.descendant(of: within, matching: find.byType(RichText));
  expect(texts, findsWidgets);
  for (final element in texts.evaluate()) {
    final box = element.renderObject! as RenderParagraph;
    final text = box.text.toPlainText();
    expect(box.didExceedMaxLines, isFalse, reason: 'cut: "$text"');
    if (!box.text.visitChildren((span) => span is! PlaceholderSpan)) continue;
    expect(
      box.size.width,
      greaterThanOrEqualTo(
        box.softWrap ? box.getMinIntrinsicWidth(double.infinity) - 1 : box.textSize.width - 1,
      ),
      reason: 'too wide: "$text"',
    );
  }
}

/// Nothing of the card is cut, and what is still in Latin letters is the
/// transliteration, a key, or a text that is not the card's own: what the
/// session says.
void _expectBangla(WidgetTester tester, ReviseSession session) {
  _expectWhole(tester, within: find.byType(SessionView));
  final repo = AppScope.of(tester.element(find.byType(SessionView))).repo;
  final card = session.card;
  final locs = tester.widget<AyahBlock>(find.byType(AyahBlock)).selected;
  final word = repo.surahIfLoaded(locs!.surah)!.ayah(locs.ayah).words[locs.word - 1];
  expect(
    latinTexts(
      tester,
      within: find.byType(SessionView),
      except: {'Space', 'R', 'Enter', word.translit, card.comesBack, ?card.allLabel},
    ),
    isEmpty,
  );
}

/// The place in the session, as the bar shows it.
Finder _position(String text) =>
    find.byWidgetPredicate((w) => w is RichText && w.text.toPlainText() == text);

Future<void> _tap(WidgetTester tester, String label) async {
  await tester.ensureVisible(find.text(label).last);
  await tester.tap(find.text(label).last);
  await settle(tester);
}

Future<void> _grade(WidgetTester tester, Flag flag) async {
  final button = find.bySemanticsLabel(l10n.card.gradeButton(flag, got: false));
  await tester.ensureVisible(button);
  await tester.tap(button);
  await settle(tester);
}

/// What scrolls the card.
ScrollPosition _scroll(WidgetTester tester) => tester
    .state<ScrollableState>(
      find.descendant(of: find.byType(EdgeFades), matching: find.byType(Scrollable)).first,
    )
    .position;

Future<void> _scrollToEnd(WidgetTester tester) async {
  final position = _scroll(tester);
  position.jumpTo(position.maxScrollExtent);
  await settle(tester);
}

/// What the notes of the harf and pronouns could say, in the test's language.
void _fakeNotes() {
  debugPieceNotes = (word, index) {
    PieceNote note(String label, {String meaning = '', String remark = ''}) =>
        PieceNote(label: label, kind: '', meaning: meaning, remark: remark);
    final at = (word.loc, index);
    return switch (at) {
      (_pronouns, 1) => note('কর্তা-যমীর', meaning: 'আমরা'),
      (_pronouns, 2) => note('কর্ম-যমীর', meaning: 'তাদেরকে'),
      (_harf, 0) => note('হারফে জার', meaning: 'থেকে'),
      (_three, 0) => note('হারফে আতফ', meaning: 'আর'),
      (_three, 1) => note('হারফে জার', meaning: 'থেকে'),
      (_three, 2) => note('ইসমে মাওসূল', meaning: 'যা'),
      (_stress, 0) => note('হারফে জার', remark: 'শুধু জোর দিতে'),
      _ => null,
    };
  };
  addTearDown(() => debugPieceNotes = null);
}
