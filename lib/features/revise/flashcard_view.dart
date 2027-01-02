import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../core/core.dart';
import '../../l10n/l10n.dart';
import '../../ui/ayah/ayah.dart';
import '../../ui/shell/shell.dart';
import '../../ui/theme/theme.dart';
import '../../ui/widgets/widgets.dart';
import '../word/word_controller.dart';
import 'card_actions.dart';
import 'card_answers.dart';
import 'card_grading.dart';
import 'card_place.dart';
import 'edge_fades.dart';
import 'revise_session.dart';

/// One flashcard: the ayah, then the answer and the grade buttons (design
/// spec 7.6). Revealing only adds to it; the ayah stays where it is. Only on
/// a screen too low for the whole card does it then scroll to the meaning.
class FlashcardView extends StatefulWidget {
  const FlashcardView({
    super.key,
    required this.card,
    required this.words,
    required this.isLast,
    required this.onReveal,
    required this.onNext,
    required this.onRemember,
    this.prompt = false,
  });

  final ReviseCard card;

  /// Whether the front asks the user to say the answer to himself first
  /// (`ReviseSession.prompts`).
  final bool prompt;

  /// Keeps track of the note being edited.
  final WordController words;
  final bool isLast;
  final VoidCallback onReveal;
  final VoidCallback onNext;
  final VoidCallback onRemember;

  @override
  State<FlashcardView> createState() => _FlashcardViewState();
}

class _FlashcardViewState extends State<FlashcardView>
    with FollowsDataLanguage, SingleTickerProviderStateMixin {
  /// In a window lower than this the grade buttons scroll with the rest.
  static const double _lowWindow = 560;

  /// Runs once after "Reveal": the answers settle in with it, and while it
  /// runs "Next word" and "Mark remembered" take no tap, so that the second
  /// tap of a double tap on "Reveal" is lost rather than grading the word. It
  /// lasts as long as a double tap ([kDoubleTapTimeout]) and also runs while
  /// animations are off; it has a fixed duration for that reason.
  late final AnimationController _opening;

  /// The ayah as last built. The same widget is given again while nothing
  /// about it changes, so that revealing and grading do not build it anew.
  AyahBlock? _ayah;

  final GlobalKey _contentKey = GlobalKey();
  final GlobalKey _targetKey = GlobalKey();
  final GlobalKey _riseKey = GlobalKey();
  final GlobalKey _answerKey = GlobalKey();
  final GlobalKey _meaningKey = GlobalKey();
  CardPlace? _place;
  bool _whole = false;

  /// Set when the answers do not fit at their usual distances.
  bool _tight = false;
  bool _wasRevealed = false;

  UserStore get _store => widget.words.store;

  @override
  void initState() {
    super.initState();
    _opening = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: AppMotion.answers.milliseconds),
      value: widget.card.revealed ? 1 : 0,
      animationBehavior: AnimationBehavior.preserve,
    );
    _wasRevealed = widget.card.revealed;
    widget.card.addListener(_onCard);
    final WordController(:repo, :store) = widget.words;
    _place = cardPlaceIfLoaded(repo, store, widget.card.lemma);
    if (_place == null) unawaited(_load());
    if (_wasRevealed) _showAnswers();
  }

  @override
  void dispose() {
    widget.card.removeListener(_onCard);
    _opening.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final place = await loadCardPlace(widget.words.repo, _store, widget.card.lemma);
    if (!mounted) return;
    setState(() => _place = place);
    if (widget.card.revealed) _showAnswers();
  }

  /// The same place with the texts of the other language. What is revealed,
  /// opened and scrolled to stays.
  @override
  void onDataLanguage() {
    final place = _place;
    // If there is none yet, [_load] is still at it.
    if (place != null) unawaited(_readAgain(place.word.loc));
  }

  Future<void> _readAgain(WordLoc loc) async {
    final place = await readCardPlace(widget.words.repo, loc);
    if (mounted) setState(() => _place = place);
  }

  void _onCard() {
    if (widget.card.revealed == _wasRevealed) return;
    _wasRevealed = widget.card.revealed;
    if (_wasRevealed) {
      unawaited(_opening.forward(from: 0));
      _showAnswers();
    }
  }

  /// A tap on "Next word" or "Mark remembered". Lost just after "Reveal".
  void _unlessOpening(VoidCallback action) {
    if (!_opening.isAnimating) action();
  }

  void _reveal() {
    Haptics.touch();
    widget.onReveal();
  }

  AyahBlock _ayahOf(CardPlace place, AyahMetrics metrics, {required bool windowed}) {
    final maxLines = windowed ? 3 : null;
    if (_ayah case final ayah?
        when identical(ayah.ayah, place.ayah) &&
            ayah.selected == place.word.loc &&
            ayah.metrics == metrics &&
            ayah.maxLines == maxLines) {
      return ayah;
    }
    return _ayah = AyahBlock(
      ayah: place.ayah,
      metrics: metrics,
      selected: place.word.loc,
      selectedLineKey: _targetKey,
      maxLines: maxLines,
    );
  }

  /// Makes sure that the user sees the meaning before he says what he knew.
  /// If the answers do not fit they first move closer together (this comes
  /// before they have faded in), and then the card scrolls as far as it must.
  void _showAnswers() => WidgetsBinding.instance.addPostFrameCallback((_) {
    final meaning = _meaningKey.currentContext;
    if (!mounted || meaning == null) return;
    final position = Scrollable.of(meaning).position;
    if (position.maxScrollExtent <= 0) return;
    if (!_tight && WindowClass.of(context).isCompact) {
      setState(() => _tight = true);
      _showAnswers();
      return;
    }
    final offset = _offsetFor(position);
    if (offset <= position.pixels) return;
    final duration = AppMotion.cardReveal.of(context);
    if (duration == Duration.zero) {
      position.jumpTo(offset);
    } else {
      unawaited(position.animateTo(offset, duration: duration, curve: AppMotion.cardReveal.curve));
    }
  });

  /// Where to scroll to: nowhere if the meaning shows. Otherwise far enough
  /// for the whole answer, but not past the line of the word that is asked if
  /// the meaning shows with it.
  double _offsetFor(ScrollPosition position) {
    RenderBox box(GlobalKey key) => key.currentContext!.findRenderObject()! as RenderBox;
    double top(RenderBox inner, RenderBox outer) =>
        inner.localToGlobal(Offset.zero, ancestor: outer).dy;
    final content = box(_contentKey);
    final answer = box(_answerKey);
    final meaning = box(_meaningKey);
    // The answer is still rising: measure inside it and outside it.
    final answerTop = top(box(_riseKey), content);
    final meaningTop = answerTop + top(meaning, answer);
    final view = position.viewportDimension;
    const clear = EdgeFades.height;

    final target = top(box(_targetKey), content);
    final whole = answerTop + answer.size.height - view;
    final least = meaningTop + meaning.size.height + clear - view;
    if (least <= 0) return 0;
    final offset = least <= target ? math.max(least, math.min(whole, target - clear)) : whole;
    return math.min(offset, meaningTop - clear).clamp(0.0, position.maxScrollExtent);
  }

  @override
  Widget build(BuildContext context) {
    final place = _place;
    if (place == null) return const SizedBox.expand();
    return ListenableBuilder(
      listenable: Listenable.merge([widget.card, widget.words, _store.changes, _store.settings]),
      builder: (context, _) => LayoutBuilder(
        builder: (context, constraints) => _build(context, place, constraints.maxWidth),
      ),
    );
  }

  Widget _build(BuildContext context, CardPlace place, double available) {
    final card = widget.card;
    final compact = WindowClass.of(context).isCompact;
    final low = MediaQuery.heightOf(context) < _lowWindow;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final typing = widget.words.isEditing && keyboard > 0;

    /// Whether the answer keeps its room on the front, so that the centred
    /// block does not move.
    final reserve = !compact && !low;
    final tight = _tight && compact;

    final width = (available - 2 * cardGutter(context)).clamp(0.0, cardMaxWidth);
    final metrics = AyahMetrics.flashcardOf(context, _store.settings.value);
    final windowed =
        !_whole && AyahBlock.isLong(context, place.ayah, metrics: metrics, width: width);

    final t3 = AppColors.of(context).t3;
    final front = CardColumn(
      child: Column(
        crossAxisAlignment: compact ? CrossAxisAlignment.start : CrossAxisAlignment.center,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true, // the button says it
            onTap: card.revealed ? null : _reveal,
            child: Column(
              crossAxisAlignment: compact ? CrossAxisAlignment.start : CrossAxisAlignment.center,
              children: [
                // The place, and why the word is here; the reason goes to a
                // second line where both do not fit.
                Wrap(
                  spacing: 10,
                  alignment: compact ? WrapAlignment.start : WrapAlignment.center,
                  children: [
                    Text(
                      '${widget.words.repo.meta(place.ayah.surah).name} '
                      '${l10n.common.place(place.ayah.surah, place.ayah.number)}',
                      style: AppType.gloss.weight(500).on(t3),
                    ),
                    Text(l10n.card.why(card.why), style: AppType.gloss.weight(400).on(t3)),
                  ],
                ),
                if (!compact) const SizedBox(height: 2),
                _ayahOf(place, metrics, windowed: windowed),
              ],
            ),
          ),
          if (windowed)
            Padding(
              padding: EdgeInsets.only(top: 4, bottom: compact ? 10 : 12),
              child: TextLink(l10n.card.wholeAyah, onTap: () => setState(() => _whole = true)),
            ),
        ],
      ),
    );

    final answer = CardColumn(
      child: Column(
        key: _answerKey,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!windowed) ...[
            SizedBox(height: compact ? 2 : 6),
            _Translation(place.ayah.translation),
          ],
          if (compact) ...[
            SizedBox(
              height: windowed
                  ? 0
                  : tight
                  ? 6
                  : 10,
            ),
            const Hairline(),
          ] else
            SizedBox(height: windowed ? 14 : 26),
          CardWord(place.word, tight: tight, notes: _store.settings.value.pieceMeanings),
          CardAnswers(
            card: card,
            word: place.word,
            words: widget.words,
            tight: tight,
            meaningKey: _meaningKey,
            opening: MediaQuery.disableAnimationsOf(context) ? kAlwaysCompleteAnimation : _opening,
          ),
        ],
      ),
    );
    final grading = CardColumn(child: CardGrading(card));
    final reveal = CardActions(
      right: AppButton.primary(l10n.card.reveal, height: 48, keyCap: 'Space', onTap: _reveal),
    );
    final actions = CardActions(
      left: AppButton.outlined(
        l10n.common.markRemembered,
        height: 48,
        keyCap: 'R',
        onTap: () => _unlessOpening(() {
          Haptics.done();
          widget.onRemember();
        }),
      ),
      right: AppButton.primary(
        widget.isLast ? l10n.card.finish : l10n.card.nextWord,
        height: 48,
        keyCap: 'Enter',
        onTap: () => _unlessOpening(widget.onNext),
      ),
    );

    final revealed = card.revealed;
    final showButtons = !typing;
    final buttonsScroll = low && revealed;
    final rise = _Rise(key: _riseKey, shown: revealed, reserve: reserve, child: answer);
    final prompt = widget.prompt && !revealed;
    final scroll = EdgeFades(
      // The room of a hidden answer is not something to scroll to.
      bottom: revealed || !reserve || _whole,
      child: SingleChildScrollView(
        child: Column(
          key: _contentKey,
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: compact ? 12 : 20),
            front,
            // From 600 the prompt lies over the room of the hidden answer, so
            // that nothing is laid out anew when it goes.
            if (reserve)
              Stack(
                fit: StackFit.passthrough,
                children: [
                  rise,
                  if (prompt)
                    const Positioned(
                      top: 14,
                      left: 0,
                      right: 0,
                      child: _Prompt(centred: true, over: true),
                    ),
                ],
              )
            else ...[
              // Under the ayah, aligned as it is: centred from 600, also in
              // a low window.
              if (prompt) _Prompt(centred: !compact),
              rise,
            ],
            if (buttonsScroll && showButtons) ...[grading, actions],
          ],
        ),
      ),
    );

    final Widget body;
    if (reserve) {
      body = Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(child: scroll),
            if (showButtons) ...[
              UndoBarObstacle(
                enabled: revealed,
                child: _Rise(shown: revealed, reserve: true, child: grading),
              ),
              _UndoRegion(child: UndoBarObstacle(child: revealed ? actions : reveal)),
            ],
          ],
        ),
      );
    } else {
      final fixed = showButtons && !buttonsScroll;
      body = CustomMultiChildLayout(
        delegate: _PhoneCardLayout(),
        children: [
          LayoutId(id: _Part.content, child: scroll),
          if (fixed) ...[
            LayoutId(
              id: _Part.grading,
              child: _Rise(shown: revealed, reserve: false, child: grading),
            ),
            LayoutId(id: _Part.actions, child: revealed ? actions : reveal),
            LayoutId(
              id: _Part.obstacle,
              child: const IgnorePointer(child: UndoBarObstacle(child: SizedBox.expand())),
            ),
          ],
        ],
      );
    }
    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: body,
    );
  }
}

enum _Part { content, grading, actions, obstacle }

/// The card from the top down: what scrolls, the grade buttons right under
/// it, and the actions at the bottom edge. The content gets what the other
/// two leave. From the grade buttons down the undo bar must keep clear.
class _PhoneCardLayout extends MultiChildLayoutDelegate {
  @override
  void performLayout(Size size) {
    final loose = BoxConstraints(minWidth: size.width, maxWidth: size.width);
    final fixed = hasChild(_Part.actions);
    final actions = fixed ? layoutChild(_Part.actions, loose).height : 0.0;
    final grading = fixed ? layoutChild(_Part.grading, loose).height : 0.0;
    final room = math.max(0.0, size.height - actions - grading);
    final content = layoutChild(_Part.content, loose.copyWith(maxHeight: room)).height;
    positionChild(_Part.content, Offset.zero);
    if (!fixed) return;
    positionChild(_Part.grading, Offset(0, content));
    positionChild(_Part.actions, Offset(0, size.height - actions));
    final top = grading > 0 ? content : size.height - actions;
    layoutChild(_Part.obstacle, BoxConstraints.tight(Size(size.width, size.height - top)));
    positionChild(_Part.obstacle, Offset(0, top));
  }

  @override
  bool shouldRelayout(_PhoneCardLayout old) => false;
}

/// Tells the undo bar from 600 wide that the card's column is its gutter.
class _UndoRegion extends StatelessWidget {
  const _UndoRegion({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      const Positioned.fill(
        child: CardColumn(child: UndoBarRegion(gutter: 0, child: SizedBox(height: 1))),
      ),
      child,
    ],
  );
}

/// "Say the answer to yourself first.", under the ayah of the first sessions.
class _Prompt extends StatelessWidget {
  const _Prompt({required this.centred, this.over = false});

  final bool centred;

  /// Whether it lies over the room of the hidden answer, rather than above it.
  final bool over;

  @override
  Widget build(BuildContext context) => CardColumn(
    child: Padding(
      padding: EdgeInsets.only(top: over ? 0 : 12),
      child: Text(
        l10n.card.prompt,
        textAlign: centred ? TextAlign.center : TextAlign.start,
        style: AppType.meta.on(AppColors.of(context).t3),
      ),
    ),
  );
}

class _Translation extends StatelessWidget {
  const _Translation(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final color = AppColors.of(context).t2;
    if (WindowClass.of(context).isCompact) {
      return Text(text.trim(), style: AppType.translationCardCompact.on(color));
    }
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600),
        child: BalancedText(text.trim(), style: AppType.translationWide.on(color)),
      ),
    );
  }
}

/// The part of the card that comes with "Reveal": it fades in and rises a
/// little. With [reserve] it keeps its room while hidden.
class _Rise extends StatefulWidget {
  const _Rise({super.key, required this.shown, required this.reserve, required this.child});

  final bool shown;
  final bool reserve;
  final Widget child;

  @override
  State<_Rise> createState() => _RiseState();
}

class _RiseState extends State<_Rise> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    value: widget.shown ? 1 : 0,
  );
  late final CurvedAnimation _progress = CurvedAnimation(
    parent: _controller,
    curve: AppMotion.cardReveal.curve,
  );

  @override
  void didUpdateWidget(_Rise old) {
    super.didUpdateWidget(old);
    if (widget.shown == old.shown) return;
    if (widget.shown) {
      _controller.duration = AppMotion.cardReveal.of(context);
      _controller.forward(from: 0);
    } else {
      _controller.value = 0;
    }
  }

  @override
  void dispose() {
    _progress.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Visibility(
    visible: widget.shown,
    maintainState: widget.reserve,
    maintainAnimation: widget.reserve,
    maintainSize: widget.reserve,
    child: FadeTransition(
      opacity: _progress,
      child: AnimatedBuilder(
        animation: _progress,
        builder: (context, child) => Transform.translate(
          offset: Offset(0, AppMotion.cardRise * (1 - _progress.value)),
          child: child,
        ),
        child: widget.child,
      ),
    ),
  );
}
