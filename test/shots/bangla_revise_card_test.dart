import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mufradat/core/core.dart';
import 'package:mufradat/features/revise/edge_fades.dart';
import 'package:mufradat/features/revise/revise_session.dart';
import 'package:mufradat/features/revise/session_view.dart';
import 'package:mufradat/l10n/l10n.dart';
import 'package:mufradat/ui/ayah/ayah.dart';
import 'package:mufradat/ui/shell/shell.dart';
import 'package:mufradat/ui/theme/theme.dart';

import '../support/bangla.dart';
import '../support/shots.dart';

/// The card of the revision round in Bangla (revise spec 2.1 to 2.4): the why
/// line and the prompt on the front, the step line and "প্রথমবার" on the
/// back, from the smallest phone to the desktop. Look at the pictures in
/// `test/shots/out` (bn-rev-card-…).
const _verb = WordLoc(2, 3, 2); // يُؤْمِنُونَ: last seen 3 days ago, on step 2
const _noun = WordLoc(2, 2, 2); // ٱلْكِتَـٰبُ: asked for the first time
const _long = WordLoc(2, 282, 10); // in the longest ayah, trying again

typedef _Window = ({String name, ShotSize size, Size? exact, double scale, Brightness theme});

const List<_Window> _windows = [
  (name: '320', size: ShotSize.phone, exact: Size(320, 568), scale: 1, theme: Brightness.light),
  (
    name: '320-large',
    size: ShotSize.phone,
    exact: Size(320, 568),
    scale: 1.3,
    theme: Brightness.light,
  ),
  (
    name: '320-large-dark',
    size: ShotSize.phone,
    exact: Size(320, 568),
    scale: 1.3,
    theme: Brightness.dark,
  ),
  (name: '360', size: ShotSize.phone, exact: Size(360, 800), scale: 1, theme: Brightness.light),
  (name: '360-dark', size: ShotSize.phone, exact: Size(360, 800), scale: 1, theme: Brightness.dark),
  (
    name: '360-large',
    size: ShotSize.phone,
    exact: Size(360, 800),
    scale: 1.3,
    theme: Brightness.light,
  ),
  (name: 'tablet', size: ShotSize.tablet, exact: null, scale: 1, theme: Brightness.light),
  (name: 'tablet-dark', size: ShotSize.tablet, exact: null, scale: 1, theme: Brightness.dark),
  (name: 'desktop', size: ShotSize.desktop, exact: null, scale: 1, theme: Brightness.light),
  (name: 'desktop-dark', size: ShotSize.desktop, exact: null, scale: 1, theme: Brightness.dark),
];

void main() {
  for (final window in _windows) {
    shotTest('the card of the round in Bangla, ${window.name}', (tester) async {
      final env = await _env(tester, [_verb, _noun, _long]);
      final session = await _open(tester, env, window);
      expect(session.prompts, isTrue);

      // A word seen before: the why line, the prompt, then the step line.
      expect(find.text('শেষবার দেখেছেন ৩ দিন আগে'), findsOneWidget);
      expect(find.text('আগে মনে মনে উত্তরটি বলুন।'), findsOneWidget);
      _expectBangla(tester, session);
      await snap(tester, 'bn-rev-card-front-${window.name}');
      final ayah = _ayahAt(tester);
      await _tap(tester, 'দেখুন');
      expect(find.text('আগে মনে মনে উত্তরটি বলুন।'), findsNothing);
      expect(find.text('শেষবার দেখেছেন ৩ দিন আগে'), findsOneWidget);
      expect(find.text('গতবার'), findsOneWidget);
      _expectMeaningShows(tester);
      if (_scroll(tester).maxScrollExtent == 0) expect(_ayahAt(tester), ayah);
      _expectBangla(tester, session);
      await snap(tester, 'bn-rev-card-neutral-${window.name}');
      await _tap(tester, 'সবগুলো');
      expect(find.text('৭ দিন পরে আবার আসবে'), findsOneWidget);
      if (_scroll(tester).maxScrollExtent == 0) expect(_ayahAt(tester), ayah);
      _expectBangla(tester, session);
      await snap(tester, 'bn-rev-card-step-${window.name}');

      // Asked for the first time: no last time.
      await _tap(tester, 'পরের শব্দ');
      // From 600 the back is there, unseen, from the start.
      expect(find.text('প্রথমবার').hitTestable(), findsOneWidget);
      await _tap(tester, 'দেখুন');
      expect(find.text('প্রথমবার'), findsNWidgets(2));
      expect(find.text('গতবার'), findsNothing);
      _expectMeaningShows(tester);
      _expectBangla(tester, session);
      await snap(tester, 'bn-rev-card-first-${window.name}');

      // The longest ayah, of which something was not known.
      await _tap(tester, 'পরের শব্দ');
      expect(find.text('আবার চেষ্টা'), findsOneWidget);
      expect(find.text('আগে মনে মনে উত্তরটি বলুন।'), findsOneWidget);
      _expectBangla(tester, session);
      await snap(tester, 'bn-rev-card-long-${window.name}');
      await _tap(tester, 'দেখুন');
      _expectMeaningShows(tester);
      _expectBangla(tester, session);
      await snap(tester, 'bn-rev-card-long-back-${window.name}');
      expect(tester.takeException(), isNull);
    });
  }
}

/// The words at [locs] are ready, in this order; eight reviews in all.
Future<ShotEnv> _env(WidgetTester tester, List<WordLoc> locs) async {
  final env = await ShotEnv.load(tester, empty: true, language: AppLanguage.bn);
  final repo = env.repo;
  final now = shotNow.millisecondsSinceEpoch;
  for (final (i, loc) in locs.indexed) {
    final word = repo.surahIfLoaded(loc.surah)!.ayah(loc.ayah).words[loc.word - 1];
    final lemma = repo.lemmaOf(word)!;
    final first = loc == _noun;
    final retry = loc == _long;
    env.store.restore(
      lemma,
      WordEntry(
        lemma: lemma,
        status: WordStatus.learning,
        root: !first && lemma.hasRoot,
        family: !first && lemma.hasFamily,
        meaning: !first && !retry,
        note: '',
        sources: [loc],
        addedAt: first ? now : now - const Duration(days: 20).inMilliseconds,
        updatedAt: now,
        sched: Sched(
          box: first ? 0 : 2,
          due: now - 1000 + i,
          reviews: first ? 0 : 4,
          lapses: retry ? 1 : 0,
          last: first ? 0 : now - const Duration(days: 3).inMilliseconds,
        ),
      ),
    );
  }
  return env;
}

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

Future<void> _tap(WidgetTester tester, String label) async {
  await tester.ensureVisible(find.text(label).last);
  await tester.tap(find.text(label).last);
  await settle(tester);
}

/// Where the ayah is in the card, wherever that has been scrolled to.
Offset _ayahAt(WidgetTester tester) =>
    tester.getTopLeft(find.byType(AyahBlock)) + Offset(0, _scroll(tester).pixels);

ScrollPosition _scroll(WidgetTester tester) => tester
    .state<ScrollableState>(
      find.descendant(of: find.byType(EdgeFades), matching: find.byType(Scrollable)).first,
    )
    .position;

/// The user sees the meaning before he says what he knew.
void _expectMeaningShows(WidgetTester tester) {
  final view = tester.getRect(find.byType(EdgeFades));
  final position = _scroll(tester);
  final meaning = tester.getRect(
    // The meaning is the only text of its size that is not Arabic.
    find.byWidgetPredicate(
      (w) =>
          w is Text &&
          w.style?.fontSize == AppType.answer.fontSize &&
          w.style?.fontFamily == AppType.answer.fontFamily,
    ),
  );
  final clear = position.extentAfter > 1 ? EdgeFades.height : 0;
  expect(meaning.bottom, lessThanOrEqualTo(view.bottom - clear + 0.01));
  expect(meaning.top, greaterThanOrEqualTo(view.top));
}

/// Nothing of the card is cut, and what is in Latin letters is the
/// transliteration or a key.
void _expectBangla(WidgetTester tester, ReviseSession session) {
  final card = find.byType(SessionView);
  final texts = find.descendant(of: card, matching: find.byType(RichText));
  for (final element in texts.evaluate()) {
    final box = element.renderObject! as RenderParagraph;
    final text = box.text.toPlainText();
    expect(box.didExceedMaxLines, isFalse, reason: 'cut: "$text"');
    // A text with a widget in it (the pencil behind a note) cannot be measured.
    if (!box.text.visitChildren((span) => span is! PlaceholderSpan)) continue;
    expect(
      box.size.width,
      greaterThanOrEqualTo(
        box.softWrap ? box.getMinIntrinsicWidth(double.infinity) - 1 : box.textSize.width - 1,
      ),
      reason: 'too wide: "$text"',
    );
  }
  final locs = tester.widget<AyahBlock>(find.byType(AyahBlock).last).selected!;
  final repo = AppScope.of(tester.element(card)).repo;
  final word = repo.surahIfLoaded(locs.surah)!.ayah(locs.ayah).words[locs.word - 1];
  expect(latinTexts(tester, within: card, except: {'Space', 'R', 'Enter', word.translit}), isEmpty);
  expect(l10n.card.why(session.card.why), isNot(matches(RegExp('[A-Za-z]'))));
}
