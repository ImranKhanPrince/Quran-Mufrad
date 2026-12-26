import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderAbstractViewport;

import '../../core/core.dart';
import '../../ui/shell/shell.dart';
import '../../ui/theme/theme.dart';
import '../../ui/widgets/widgets.dart';
import 'know_rows.dart';
import 'panel_metrics.dart';
import 'swap.dart';
import 'word_controller.dart';
import 'word_forms.dart';
import 'word_sections.dart';

/// Everything about the selected word, with its actions pinned to the bottom
/// (design spec 7.4).
///
/// One widget for the side pane and for the phone sheet. In a pane it fills
/// the room it gets, keeps clear of the status bar, and without a word
/// invites to tap one:
///
/// ```dart
/// SizedBox(width: window.wordPaneWidth, child: WordPanel(controller: words))
/// ```
///
/// A pane that comes and goes with its word also gets [onClose], and then has
/// a cross at the top right.
///
/// With a [scrollController] it is a sheet: it shows the grabber, which drags
/// the sheet along with the rest, and keeps the last word on show while the
/// sheet closes. `WordSheet` does all of that and the sheet around it.
///
/// The panel paints its `surface`; the line beside a pane, and the sheet's
/// corners, top line and shadow, belong to what holds it.
class WordPanel extends StatefulWidget {
  const WordPanel({super.key, required this.controller, this.scrollController, this.onClose})
    : assert(scrollController == null || onClose == null, 'A sheet has its grabber.');

  final WordController controller;

  /// Closes the pane. Leave it out where the pane always stays.
  final VoidCallback? onClose;

  /// The controller a `DraggableScrollableSheet` hands to its builder.
  final ScrollController? scrollController;

  /// Height of the strip with the grabber.
  static const double grabberHeight = 18;

  /// Height of the strip with the cross, as high as the bar of the root page.
  static const double closeHeight = 48;

  @override
  State<WordPanel> createState() => _WordPanelState();
}

class _WordPanelState extends State<WordPanel> {
  final ScrollController _ownScroll = ScrollController();
  late Listenable _changes;

  /// The word on show. In a sheet it outlives the selection.
  Word? _word;
  double _keyboard = 0;

  /// Where the content stood when a note was opened for editing.
  double? _scrollBeforeEditing;

  WordController get _controller => widget.controller;
  bool get _isSheet => widget.scrollController != null;
  ScrollController get _scroll => widget.scrollController ?? _ownScroll;

  @override
  void initState() {
    super.initState();
    _listen();
  }

  void _listen() {
    _controller.addListener(_onController);
    _changes = Listenable.merge([_controller, _controller.store.changes]);
    _word = _controller.word ?? _word;
  }

  @override
  void didUpdateWidget(WordPanel old) {
    super.didUpdateWidget(old);
    if (old.controller == widget.controller) return;
    old.controller.removeListener(_onController);
    _word = null;
    _listen();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // On Android, back closes the keyboard without telling the app. That ends
    // editing as well.
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    if (_keyboard > 0 && keyboard == 0 && _controller.isEditing) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _controller.endEditing());
    }
    _keyboard = keyboard;
  }

  @override
  void dispose() {
    _controller.removeListener(_onController);
    _ownScroll.dispose();
    super.dispose();
  }

  void _onController() {
    if (!_controller.isEditing) {
      _scrollBeforeEditing = null;
    } else if (_scroll.hasClients) {
      _scrollBeforeEditing ??= _scroll.offset;
    }
    final next = _controller.word;
    if (next == null && _isSheet || next?.loc == _word?.loc) return;
    _word = next;
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  /// Keeps a note that is being edited 16 above the keyboard, or under the
  /// top edge if it is taller than the room. Moves the content no further
  /// than that takes, also when the sheet has meanwhile grown.
  bool _onMetrics(ScrollMetricsNotification notification) {
    if (_controller.isEditing) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _showField());
    }
    return false;
  }

  void _showField() {
    final field = FocusManager.instance.primaryFocus?.context?.findRenderObject();
    if (!mounted || !_controller.isEditing || !_scroll.hasClients || field == null) return;
    final viewport = RenderAbstractViewport.maybeOf(field);
    if (viewport == null) return;
    // The focused text sits 12 inside its field.
    const margin = 16.0 + 12;
    final position = _scroll.position;
    final lowest = viewport.getOffsetToReveal(field, 1).offset + margin;
    final highest = viewport.getOffsetToReveal(field, 0).offset - margin;
    final start = _scrollBeforeEditing ?? position.pixels;
    final target = math.min(math.max(start, lowest), math.max(highest, 0.0));
    if ((target - position.pixels).abs() > 0.5) {
      position.jumpTo(target.clamp(position.minScrollExtent, position.maxScrollExtent));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return ColoredBox(
      color: c.surface,
      child: FocusTraversalGroup(
        child: ListenableBuilder(listenable: _changes, builder: (context, _) => _build(context)),
      ),
    );
  }

  Widget _build(BuildContext context) {
    final metrics = PanelMetrics.of(context);
    final word = _word;
    final lemma = word == null ? null : _controller.repo.lemmaOf(word);
    final topInset = _isSheet ? 0.0 : MediaQuery.paddingOf(context).top;
    if (word == null) return _isSheet ? const SizedBox.expand() : _NoWord(controller: _controller);

    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final actions = lemma == null || keyboard > 0
        ? null
        : _Actions(controller: _controller, word: word, lemma: lemma);
    final pinned = MediaQuery.heightOf(context) >= 480;
    // The strip is there whatever the word and the notes do, so that nothing
    // below it moves.
    final onClose = widget.onClose;
    final close = onClose == null ? null : _CloseStrip(onClose: onClose, side: metrics.side);

    final content = CustomScrollView(
      controller: _scroll,
      slivers: [
        if (_isSheet)
          SliverPersistentHeader(
            pinned: true,
            delegate: _Grabber(
              onClose: _controller.close,
              brightness: Theme.of(context).brightness,
            ),
          ),
        if (!pinned && close != null) SliverToBoxAdapter(child: close),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(
            metrics.side,
            _isSheet || close != null ? 0 : metrics.top + topInset,
            metrics.side,
            actions == null && keyboard == 0
                ? metrics.bottom + MediaQuery.paddingOf(context).bottom
                : metrics.bottom,
          ),
          sliver: SliverToBoxAdapter(
            child: CrossFade(
              motion: AppMotion.swapWord,
              child: _WordContent(
                key: ValueKey(word.loc),
                controller: _controller,
                word: word,
                lemma: lemma,
              ),
            ),
          ),
        ),
        if (!pinned && actions != null) SliverToBoxAdapter(child: actions),
      ],
    );

    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: CustomMultiChildLayout(
        delegate: _PinnedAround(),
        children: [
          LayoutId(
            id: _Slot.content,
            child: NotificationListener<ScrollMetricsNotification>(
              onNotification: _onMetrics,
              child: content,
            ),
          ),
          if (pinned && actions != null)
            LayoutId(
              id: _Slot.actions,
              child: UndoBarObstacle(child: actions),
            ),
          if (pinned && close != null) LayoutId(id: _Slot.close, child: close),
        ],
      ),
    );
  }
}

enum _Slot { content, actions, close }

/// The cross at the top and the actions at the bottom at their own height, the
/// content in the rest.
/// Unlike a column it copes with a sheet that is dragged almost shut.
class _PinnedAround extends MultiChildLayoutDelegate {
  @override
  void performLayout(Size size) {
    var close = 0.0;
    var actions = 0.0;
    if (hasChild(_Slot.close)) {
      close = layoutChild(_Slot.close, BoxConstraints.tightFor(width: size.width)).height;
      positionChild(_Slot.close, Offset.zero);
    }
    if (hasChild(_Slot.actions)) {
      actions = layoutChild(_Slot.actions, BoxConstraints.tightFor(width: size.width)).height;
      positionChild(_Slot.actions, Offset(0, size.height - actions));
    }
    layoutChild(
      _Slot.content,
      BoxConstraints.tight(Size(size.width, math.max(0, size.height - close - actions))),
    );
    positionChild(_Slot.content, Offset(0, close));
  }

  @override
  bool shouldRelayout(_PinnedAround old) => false;
}

/// The strip at the top of a pane that can be closed, with the cross at its
/// right end. It has a line of its own, because the word below it reaches as
/// far to the right.
class _CloseStrip extends StatelessWidget {
  const _CloseStrip({required this.onClose, required this.side});

  static const String _label = 'Close word';

  /// From the edge of the target to the strokes of the cross.
  static const double _air = 18;

  final VoidCallback onClose;

  /// Side padding of the panel. The cross ends where the text does.
  final double side;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Padding(
      padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top, right: side - _air),
      child: SizedBox(
        height: WordPanel.closeHeight,
        child: Align(
          alignment: Alignment.centerRight,
          // For the mouse only. The label below is for screen readers.
          child: Tooltip(
            message: _label,
            triggerMode: TooltipTriggerMode.manual,
            excludeFromSemantics: true,
            waitDuration: const Duration(milliseconds: 500),
            decoration: BoxDecoration(
              color: c.accent,
              borderRadius: BorderRadius.circular(AppRadius.row),
            ),
            textStyle: AppType.meta.on(c.onAccent),
            child: Tappable(
              onTap: onClose,
              radius: AppRadius.control,
              focusOffset: -2,
              semanticLabel: _label,
              child: SizedBox.square(
                dimension: AppSpace.minTarget,
                child: Center(child: AppIcon(AppIcons.cross, color: c.t2)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The strip at the top of the sheet. It is part of the scroll view, so that
/// dragging it moves the sheet.
class _Grabber extends SliverPersistentHeaderDelegate {
  const _Grabber({required this.onClose, required this.brightness});

  final VoidCallback onClose;
  final Brightness brightness;

  @override
  double get minExtent => WordPanel.grabberHeight;

  @override
  double get maxExtent => WordPanel.grabberHeight;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    final c = AppColors.of(context);
    return Semantics(
      container: true,
      button: true,
      label: 'Close word',
      onTap: onClose,
      child: ColoredBox(
        color: c.surface,
        child: Center(
          child: Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(color: c.border, borderRadius: BorderRadius.circular(2)),
          ),
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(_Grabber old) => old.brightness != brightness || old.onClose != onClose;
}

/// The side pane before a word is chosen (design spec 9.3).
class _NoWord extends StatelessWidget {
  const _NoWord({required this.controller});

  final WordController controller;

  @override
  Widget build(BuildContext context) {
    final metrics = PanelMetrics.of(context);
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: metrics.side, vertical: 24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ValueListenableBuilder(
                  valueListenable: controller.store.settings,
                  builder: (context, settings, _) => BalancedText(
                    settings.collectOnTap
                        ? 'Tap a word to look at it and collect it.'
                        : 'Tap a word to look at it. Hold it to collect it.',
                    style: AppType.rowTitle.on(AppColors.of(context).t2),
                  ),
                ),
                const SizedBox(height: 28),
                const MarksKey(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The scrolling part for one word.
class _WordContent extends StatefulWidget {
  const _WordContent({
    super.key,
    required this.controller,
    required this.word,
    required this.lemma,
  });

  /// "The marks" are explained until this many words are collected.
  static const int _marksUntil = 5;

  final WordController controller;
  final Word word;
  final Lemma? lemma;

  @override
  State<_WordContent> createState() => _WordContentState();
}

class _WordContentState extends State<_WordContent> {
  /// The tapped form while its word is being loaded.
  WordForm? _opening;

  Future<void> _openForm(WordForm form) async {
    final controller = widget.controller;
    var found = firstWordIfReady(controller.repo, form);
    if (found == null) {
      setState(() => _opening = form);
      try {
        found = await firstWordOf(controller.repo, form);
        // The user may have moved on meanwhile.
        if (!mounted || _opening != form) return;
      } finally {
        if (mounted && _opening == form) setState(() => _opening = null);
      }
    }
    // The word itself may be the first one; opening it again would hide what
    // he has revealed.
    final open = controller.word?.loc;
    if (open != widget.word.loc || open == found.loc) return;
    controller.open(found, origin: WordOrigin.form);
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final word = widget.word;
    final store = controller.store;
    final lemma = widget.lemma;
    if (lemma == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Heading(word: word, mark: WordMark.empty),
          PlainGloss(word.gloss),
          Breakdown(word),
        ],
      );
    }
    final mark = store.markOf(lemma);
    final forms = attestedForms(controller.repo, lemma);
    // In the reader the word is already in front of him, unless a form led
    // away from it.
    final toReader = controller.origin == WordOrigin.reader
        ? null
        : () => AppNav.of(context).openInReader(word.loc);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Heading(word: word, mark: mark, onOpen: toReader),
        KnowRows(controller: controller, word: word, lemma: lemma),
        Breakdown(word),
        RevealSwitch(
          shown: controller.showsGrammar,
          hidden: ClosedGrammar(onShow: controller.showGrammar),
          child: Grammar(word),
        ),
        RevealSwitch(
          shown: controller.showsForms,
          hidden: const LockedSection('Dictionary word'),
          child: DictionaryWord(
            lemma,
            linked: !controller.isHidden(Flag.meaning),
            onOpenOnly: toReader,
          ),
        ),
        if (forms.isNotEmpty)
          RevealSwitch(
            shown: controller.showsForms,
            hidden: const LockedSection('Forms in the Quran'),
            child: Forms(
              forms,
              current: currentForm(controller.repo, forms, word),
              opening: _opening,
              onTap: _openForm,
            ),
          ),
        if (!mark.collected) AlreadyKnown(onRemember: () => _markRemembered(context, controller)),
        if (store.collectedCount < _WordContent._marksUntil) const MarksSection(),
      ],
    );
  }
}

/// Retires the word and offers the way back.
void _markRemembered(BuildContext context, WordController controller) {
  final undo = controller.markRemembered();
  UndoBar.show(context, 'Marked remembered', onUndo: undo);
}

/// Transliteration and place on the left, the word with its mark on the
/// right. [onOpen], if any, leads to the word's ayah.
class _Heading extends StatelessWidget {
  const _Heading({required this.word, required this.mark, this.onOpen});

  final Word word;
  final WordMark mark;
  final VoidCallback? onOpen;

  String get _kind => word.tags.has('INL')
      ? 'Disconnected letters'
      : switch (word.tags.pos) {
          'V' => 'Verb',
          'N' => 'Noun',
          _ => 'Particle',
        };

  String get _place => '${word.loc.ayahLabel}, word ${word.loc.word}';

  /// The two lines on the left. As a link, the place is underlined.
  Widget _facts(AppColors c, TapState state) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(word.translit, style: AppType.translit),
      const SizedBox(height: 1),
      if (onOpen == null)
        Text('$_kind · $_place', style: AppType.meta.on(c.t3))
      else
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('$_kind · ', style: AppType.meta.on(c.t3)),
            Underlined(
              color: state.active ? c.t1 : c.outline,
              child: Text(_place, softWrap: false, style: AppType.action.on(c.t1)),
            ),
          ],
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final metrics = PanelMetrics.of(context);
    // A pause sign belongs to the ayah, and would reach over the top edge.
    final text = wordWithoutPause(word);
    return LayoutBuilder(
      builder: (context, constraints) {
        // A very long word gets smaller and leaves the left side a third.
        final full = textWidth(
          context,
          text,
          AppType.arabic(metrics.wordSize),
          scaler: TextScaler.noScaling,
        );
        final room = (constraints.maxWidth - 12) * 0.66;
        final size = full <= room ? metrics.wordSize : metrics.wordSize * room / full;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(bottom: metrics.belowMeta),
                child: onOpen == null
                    ? _facts(c, const TapState())
                    // Both lines, so that the target is high enough.
                    : Align(
                        alignment: Alignment.bottomLeft,
                        heightFactor: 1,
                        child: Tappable.builder(
                          onTap: onOpen,
                          radius: 4,
                          semanticLabel:
                              '${word.translit}. $_kind. Open $_place in the reader',
                          builder: (context, state) => _facts(c, state),
                        ),
                      ),
              ),
            ),
            const SizedBox(width: 12),
            Column(
              children: [
                ConstrainedBox(
                  constraints: BoxConstraints(minHeight: metrics.wordSize * AppType.arabicHeight),
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    widthFactor: 1,
                    heightFactor: 1,
                    child: ArabicText(text, size: size),
                  ),
                ),
                SizedBox(height: metrics.aboveMark),
                FlagMark(mark, size: MarkSize.lg),
                SizedBox(height: metrics.belowMark),
              ],
            ),
          ],
        );
      },
    );
  }
}

/// The buttons at the bottom, in their three states.
class _Actions extends StatelessWidget {
  const _Actions({required this.controller, required this.word, required this.lemma});

  final WordController controller;
  final Word word;
  final Lemma lemma;

  void _collect(BuildContext context) {
    final undo = controller.collect();
    UndoBar.show(context, 'Collected ${wordWithoutPause(word)}', onUndo: undo);
  }

  Future<void> _askToRemove(BuildContext context) async {
    final answer = await showAppDialog(
      context,
      title: 'Remove this word?',
      text: 'Its flags and your note on how it morphed will be deleted. The root note stays.',
      cancel: 'Keep',
      confirm: 'Remove',
      danger: true,
    );
    if (answer != DialogAnswer.confirmed || !context.mounted) return;
    if (controller.word?.loc != word.loc) return;
    final undo = controller.remove();
    UndoBar.show(context, 'Removed from your words', onUndo: undo);
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final metrics = PanelMetrics.of(context);
    final mark = controller.store.markOf(lemma);
    // In the mockups the gesture bar's strip of 20 leaves 6 above it.
    final inset = MediaQuery.paddingOf(context).bottom;
    return Container(
      padding: EdgeInsets.fromLTRB(
        metrics.side,
        metrics.actionsTop,
        metrics.side,
        math.max(metrics.actionsTop, inset + 6),
      ),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(top: BorderSide(color: c.divider)),
      ),
      child: Row(
        spacing: 10,
        children: [
          if (!mark.collected)
            Expanded(child: AppButton.primary('Collect word', onTap: () => _collect(context)))
          else ...[
            Expanded(
              child: AppButton.quiet(
                mark.remembered ? 'Remembered' : 'Collected',
                icon: AppIcons.check,
                onTap: () => _askToRemove(context),
              ),
            ),
            Expanded(
              child: mark.remembered
                  ? AppButton.outlined('Back to learning', onTap: controller.backToLearning)
                  : AppButton.outlined(
                      'Mark remembered',
                      onTap: () => _markRemembered(context, controller),
                    ),
            ),
          ],
        ],
      ),
    );
  }
}

/// The text of [word] without the signs of the ayah around it: a pause or
/// sajda sign at its end, the ۞ of a new part before it. A sign inside the
/// word is part of its spelling and stays, such as the small sīn of وَيَبْصُۜطُ.
String wordWithoutPause(Word word) => word.text.replaceAll(_ayahSigns, '').trim();

final RegExp _ayahSigns = RegExp(
  '^\u06DE\\s*|\\s+[\u06D6-\u06DC\u06E9\u200F\\s]+\$|[\u06D6-\u06DB]+\$',
);
