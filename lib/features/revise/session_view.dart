import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../core/core.dart';
import '../../l10n/l10n.dart';
import '../../ui/shell/shell.dart';
import '../../ui/theme/theme.dart';
import '../../ui/widgets/widgets.dart';
import '../word/word_controller.dart';
import 'card_place.dart';
import 'flashcard_view.dart';
import 'revise_session.dart';

/// A running session: the bar, the card on screen, and the keyboard.
class SessionView extends StatefulWidget {
  const SessionView(this.session, {super.key});

  final ReviseSession session;

  @override
  State<SessionView> createState() => _SessionViewState();
}

class _SessionViewState extends State<SessionView> with FollowsDataLanguage {
  final FocusNode _keys = FocusNode(debugLabel: 'flashcard');
  late final WordController _words;
  bool _started = false;
  bool _onScreen = true;

  /// The card on screen at the last build, and which way cards move: 1 to
  /// the next card, -1 back to an earlier one (undo).
  ReviseCard? _shown;
  int _shownAt = 0;
  int _way = 1;

  ReviseSession get _session => widget.session;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      final scope = AppScope.of(context);
      _words = WordController(repo: scope.repo, store: scope.store)..addListener(_onWords);
      _session.addListener(_onSession);
      _loadNext();
      _takeKeyboard();
    }
    // Another tab may have taken the keyboard in the meantime.
    final onScreen = TickerMode.valuesOf(context).enabled;
    if (onScreen && !_onScreen) {
      _takeKeyboard();
      if (!_session.isFinished && _session.card.revealed) _hideUndo();
    }
    _onScreen = onScreen;
  }

  @override
  void dispose() {
    _session.removeListener(_onSession);
    _words.dispose();
    _keys.dispose();
    super.dispose();
  }

  /// The surah of the card after this one was read in the other language.
  @override
  void onDataLanguage() {
    if (!_session.isFinished) _loadNext();
  }

  void _onSession() {
    _words.endEditing(); // an undo can bring another card at any time
    if (_session.isFinished) return;
    _loadNext();
    _takeKeyboard();
  }

  void _onWords() {
    if (!_words.isEditing) _takeKeyboard();
  }

  void _takeKeyboard() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _onScreen && !_words.isEditing) _keys.requestFocus();
    });
  }

  void _loadNext() {
    final next = _session.nextCard;
    if (next == null || cardPlaceIfLoaded(_words.repo, _words.store, next.lemma) != null) return;
    unawaited(loadCardPlace(_words.repo, _words.store, next.lemma));
  }

  /// The undo bar would lie on the answers. Going on accepts the change.
  void _reveal() {
    UndoBar.hide(context);
    _session.card.reveal();
    _takeKeyboard();
  }

  /// Takes away a bar from the page that lay on top of a revealed card.
  void _hideUndo() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) UndoBar.hide(context);
  });

  /// Every action first saves a note that is still being edited.
  void _next() {
    _words.endEditing();
    _session.grade();
  }

  void _skip() {
    _words.endEditing();
    _session.skip();
  }

  void _end() {
    _words.endEditing();
    _session.end();
  }

  void _remember() {
    _words.endEditing();
    final undo = _session.markRemembered();
    UndoBar.tell(context, () => l10n.common.markedRemembered, onUndo: undo);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final keyboard = HardwareKeyboard.instance;
    if (event is! KeyDownEvent ||
        _words.isEditing ||
        keyboard.isControlPressed ||
        keyboard.isMetaPressed ||
        keyboard.isAltPressed) {
      return KeyEventResult.ignored;
    }
    final card = _session.card;
    // A button reached with Tab keeps Space and Enter for itself.
    final free = _keys.hasPrimaryFocus;
    final VoidCallback? action = switch (event.logicalKey) {
      LogicalKeyboardKey.escape => _end,
      LogicalKeyboardKey.space when free && !card.revealed => _reveal,
      _ when !card.revealed => null,
      LogicalKeyboardKey.enter || LogicalKeyboardKey.numpadEnter when free => _next,
      LogicalKeyboardKey.digit1 || LogicalKeyboardKey.numpad1 => () => card.toggle(Flag.root),
      LogicalKeyboardKey.digit2 || LogicalKeyboardKey.numpad2 => () => card.toggle(Flag.family),
      LogicalKeyboardKey.digit3 || LogicalKeyboardKey.numpad3 => () => card.toggle(Flag.meaning),
      LogicalKeyboardKey.keyA => card.toggleAll,
      LogicalKeyboardKey.keyR => _remember,
      _ => null,
    };
    if (action == null) return KeyEventResult.ignored;
    action();
    return KeyEventResult.handled;
  }

  void _onBack(bool didPop, Object? result) {
    if (!didPop && !_words.endEditing()) _end();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: _onBack,
    child: Focus(
      focusNode: _keys,
      onKeyEvent: _onKey,
      child: SafeArea(
        bottom: false,
        child: ListenableBuilder(
          listenable: _session,
          builder: (context, _) {
            if (_session.isFinished) return const SizedBox.shrink();
            _follow();
            return Column(
              children: [
                _SessionBar(session: _session, onEnd: _end, onSkip: _skip),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: AppMotion.nextCard.of(context),
                    switchInCurve: AppMotion.nextCard.curve,
                    switchOutCurve: AppMotion.nextCard.curve.flipped,
                    layoutBuilder: _stackCards,
                    transitionBuilder: _moveOn,
                    child: FlashcardView(
                      key: ObjectKey(_session.card),
                      card: _session.card,
                      words: _words,
                      isLast: _session.isLast,
                      prompt: _session.prompts,
                      onReveal: _reveal,
                      onNext: _next,
                      onRemember: _remember,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    ),
  );

  /// Notes which way the cards go when another one comes up.
  void _follow() {
    final card = _session.card;
    if (identical(card, _shown)) return;
    final at = _session.position;
    if (_shown != null) _way = at < _shownAt ? -1 : 1;
    _shown = card;
    _shownAt = at;
  }

  /// The new card fades in and comes from the right, the old one fades out and
  /// goes to the left; back to an earlier card the other way. Which of the two
  /// a card is, is asked in every frame: a card that came in goes out with
  /// the same transition.
  Widget _moveOn(Widget child, Animation<double> shown) {
    final key = child.key;
    return FadeTransition(
      opacity: shown,
      child: AnimatedBuilder(
        animation: shown,
        builder: (context, child) {
          final side = key == ObjectKey(_session.isFinished ? null : _session.card) ? 1 : -1;
          return Transform.translate(
            offset: Offset(side * _way * AppMotion.cardShift * (1 - shown.value), 0),
            child: child,
          );
        },
        child: RepaintBoundary(child: child),
      ),
    );
  }

  /// All cards are wrapped alike, so that a card keeps its state while it
  /// fades out.
  static Widget _stackCards(Widget? current, List<Widget> previous) => Stack(
    fit: StackFit.expand,
    children: [
      for (final card in [...previous, ?current])
        IgnorePointer(
          key: card.key,
          ignoring: card != current,
          child: ExcludeFocus(
            excluding: card != current,
            child: ExcludeSemantics(excluding: card != current, child: card),
          ),
        ),
    ],
  );
}

/// "End session", "4 of 9", "Skip", and how far the session has come.
class _SessionBar extends StatelessWidget {
  const _SessionBar({required this.session, required this.onEnd, required this.onSkip});

  final ReviseSession session;
  final VoidCallback onEnd;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final compact = WindowClass.of(context).isCompact;
    final side = compact ? 20.0 : 28.0;
    final line = compact ? side : 0.0;
    final count = AppType.action.weight(400).on(c.t2);
    final position = l10n.common.ofTotal(session.position, session.total);
    return SizedBox(
      height: scaled(context, compact ? 48 : 56),
      child: Stack(
        children: [
          Positioned(
            left: line,
            right: line,
            bottom: 0,
            height: compact ? 2 : 1,
            child: ColoredBox(color: c.divider),
          ),
          Positioned(
            left: line,
            right: line,
            bottom: 0,
            height: 2,
            // Glides to its new width, also back on undo.
            child: RepaintBoundary(
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: session.progress),
                duration: AppMotion.progress.of(context),
                curve: AppMotion.progress.curve,
                builder: (context, share, child) => FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: share,
                  child: child,
                ),
                child: ColoredBox(color: c.gold),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: side),
            child: Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: _BarAction(l10n.card.endSession, onTap: onEnd),
                  ),
                ),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: position.number, style: count.weight(600).on(c.t1)),
                      TextSpan(text: position.rest),
                    ],
                  ),
                  style: count,
                  semanticsLabel: l10n.card.wordOfSession(session.position, session.total),
                ),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: _BarAction(l10n.card.skip, onTap: onSkip),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BarAction extends StatelessWidget {
  const _BarAction(this.label, {required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Tappable.builder(
      onTap: onTap,
      radius: 4,
      builder: (context, state) =>
          Text(label, softWrap: false, style: AppType.barAction.on(state.active ? c.t1 : c.t2)),
    );
  }
}
