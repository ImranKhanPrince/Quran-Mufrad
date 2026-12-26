import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import 'package:flutter/services.dart';

import '../../core/core.dart';
import '../../ui/shell/shell.dart';
import '../../ui/theme/theme.dart';
import '../../ui/widgets/widgets.dart';
import '../word/word_controller.dart';
import '../word/word_panel.dart';
import '../word/word_sheet.dart';

/// What the Library and the root page share: a scrolling column of words, and
/// the word panel beside it (from 760 wide) or over it as a sheet.
mixin WordHost<T extends StatefulWidget> on State<T> {
  final ScrollController scroll = ScrollController();

  /// How much of the page the word sheet covers.
  final ValueNotifier<double> _covered = ValueNotifier(0);

  WordController? _words;
  WordController get words => _words!;

  late QuranRepo repo;
  late UserStore store;

  /// Counts taps, so that a word that took long to load does not replace one
  /// tapped after it.
  int _request = 0;

  /// The word that was tapped and is still loading.
  Lemma? _pending;

  /// Has the focus while a word is open and nothing in the page has it, as after
  /// a tap, so that Escape is heard.
  final FocusNode _page = FocusNode(debugLabel: 'page with words', skipTraversal: true);

  /// Whether this tab, and this page in it, is the one on screen.
  bool _onScreen = false;

  /// The word whose row was tapped last. The panel may have gone on to another
  /// word since, through a form.
  Lemma? _openedFrom;

  final ValueNotifier<int?> _selected = ValueNotifier(null);

  /// [Lemma.id] of the row to show as selected: the word that is open, or the
  /// one just tapped while it loads.
  ValueListenable<int?> get selected => _selected;

  void _showSelected() => _selected.value = (_pending ?? words.lemma)?.id;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = AppScope.of(context);
    repo = scope.repo;
    store = scope.store;
    _words ??= WordController(repo: repo, store: store)..addListener(_showSelected);
    final onScreen = TickerMode.valuesOf(context).enabled;
    if (onScreen && !_onScreen) _takeFocusBack();
    _onScreen = onScreen;
  }

  /// After a visit to another tab or page, which had the focus. It may still have
  /// it at this moment, so [_onPageFocus] cannot do this.
  void _takeFocusBack() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted && _onScreen && _selected.value != null && !_page.hasFocus) _page.requestFocus();
  });

  @override
  void dispose() {
    _words?.dispose();
    _page.dispose();
    _covered.dispose();
    _selected.dispose();
    scroll.dispose();
    super.dispose();
  }

  /// Opens [lemma], or closes it if it is the one that is open. The word is
  /// [ready], or comes from [load]; its row shows as selected at once either
  /// way. [row] is the row that was tapped; it is kept clear of the sheet.
  Future<void> toggleWord(
    Lemma lemma, {
    required Word? ready,
    required Future<Word> Function() load,
    required WordOrigin origin,
    required BuildContext row,
  }) async {
    if (_selected.value == lemma.id) {
      closeWord();
      return;
    }
    final request = ++_request;
    _openedFrom = lemma;
    if (!_page.hasFocus) _page.requestFocus();
    // Back to the open word before another one was there.
    if (words.lemma?.id == lemma.id) return _wait(null);
    var word = ready;
    if (word == null) {
      _wait(lemma);
      try {
        word = await load();
      } on Object {
        if (mounted && request == _request) _wait(null);
        rethrow;
      }
      if (!mounted || request != _request) return;
    }
    _pending = null; // the row follows the open word from here
    words.open(word, origin: origin);
    if (row.mounted && !WindowClass.of(context).hasWordPane) {
      unawaited(_keepClearOfSheet(row, lemma));
    }
  }

  void _wait(Lemma? lemma) {
    _pending = lemma;
    _showSelected();
  }

  /// Closes the open word, and drops one that is still loading. If the focus
  /// was in the panel it goes to the row that opened the word.
  void closeWord() {
    final row = _isInPanel(FocusManager.instance.primaryFocus) ? _openedFrom : null;
    _request++;
    _wait(null);
    words.close();
    if (row == null) return;
    _page.requestFocus();
    unawaited(_focusRow(row));
  }

  static bool _isInPanel(FocusNode? node) =>
      node?.context?.findAncestorWidgetOfExactType<WordPanel>() != null;

  /// Takes the focus back when something in the page has let go of it, such as
  /// a note that was edited, and nothing else has taken it.
  void _onPageFocus(bool focused) {
    if (focused || !mounted || _selected.value == null) return;
    final now = FocusManager.instance.primaryFocus;
    if (now == null || _page.ancestors.contains(now)) _page.requestFocus();
  }

  /// Where the row of [lemma] is in [scroll], for a list that builds only the
  /// rows on screen. Null if it has none.
  ({double offset, double extent})? placeOfRow(Lemma lemma) => null;

  /// Gives the focus to the row of [lemma] and brings it into view, unless
  /// something else in the page has taken the focus in the meantime.
  Future<void> _focusRow(Lemma lemma) async {
    // The column has its new width after a frame.
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted || !_page.hasPrimaryFocus) return;
    var row = _rowNode(lemma);
    if (row == null) {
      final place = placeOfRow(lemma);
      if (place == null || !scroll.hasClients) return;
      final position = scroll.position;
      scroll.jumpTo(
        (place.offset - (position.viewportDimension - place.extent) / 2).clamp(
          0.0,
          position.maxScrollExtent,
        ),
      );
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted || !_page.hasPrimaryFocus) return;
      row = _rowNode(lemma);
    }
    final box = row?.context?.findRenderObject();
    if (row == null || box == null) return;
    row.requestFocus();
    for (final policy in [
      ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      ScrollPositionAlignmentPolicy.keepVisibleAtStart,
    ]) {
      unawaited(scroll.position.ensureVisible(box, alignmentPolicy: policy));
    }
  }

  /// The focus node of the row of [lemma], whose key is its id.
  FocusNode? _rowNode(Lemma lemma) {
    final key = ValueKey(lemma.id);
    bool isInRow(FocusNode node) {
      var found = false;
      node.context?.visitAncestorElements((element) => !(found = element.widget.key == key));
      return found;
    }

    return _page.traversalDescendants.where(isInRow).firstOrNull;
  }

  Future<void> _keepClearOfSheet(BuildContext row, Lemma lemma) async {
    // The sheet reports its height after a frame, the list then makes room.
    for (var i = 0; i < 3; i++) {
      await WidgetsBinding.instance.endOfFrame;
    }
    if (row.mounted && mounted && words.lemma?.id == lemma.id) _keepClear(row);
  }

  void _keepClear(BuildContext row) {
    final box = row.findRenderObject();
    final viewport = RenderAbstractViewport.maybeOf(box);
    if (box == null || viewport == null || !scroll.hasClients) return;
    final position = scroll.position;
    final target = math.min(
      viewport.getOffsetToReveal(box, 1).offset + _covered.value,
      position.maxScrollExtent,
    );
    if (target <= position.pixels + 0.5) return;
    final duration = AppMotion.sheetOpen.of(context);
    if (duration == Duration.zero) {
      scroll.jumpTo(target);
    } else {
      scroll.animateTo(target, duration: duration, curve: AppMotion.sheetOpen.curve);
    }
  }

  /// Calls [builder] with the room a scroll view needs at its end, so that its
  /// last row can be scrolled clear of the sheet, the keyboard and the system
  /// bar. It changes with every frame while the sheet is dragged, so keep to
  /// what depends on it.
  Widget withRoomBelow(Widget Function(BuildContext context, double room) builder) =>
      ValueListenableBuilder(
        valueListenable: _covered,
        builder: (context, covered, _) => builder(
          context,
          [
            WindowClass.of(context).hasWordPane ? 0.0 : covered,
            MediaQuery.viewInsetsOf(context).bottom,
            MediaQuery.paddingOf(context).bottom,
          ].reduce(math.max),
        ),
      );

  /// That room as the last thing in a scroll view.
  Widget roomBelow() => withRoomBelow((_, room) => SizedBox(height: room));

  /// Back ends editing, then closes the pane, as it does with the sheet.
  void _onBack(bool didPop, Object? result) {
    if (!didPop && !words.endEditing()) closeWord();
  }

  /// The page: [listPane] (if any), [main], and the word panel. The side pane
  /// is there while a word is open and has a cross to close it, or all the time
  /// with [paneStays].
  Widget withPanel(
    BuildContext context, {
    required Widget main,
    Widget? listPane,
    bool paneStays = false,
  }) {
    final window = WindowClass.of(context);
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): closeWord},
      child: Focus(
        focusNode: _page,
        includeSemantics: false,
        onFocusChange: _onPageFocus,
        child: ListenableBuilder(
          listenable: Listenable.merge([words, _selected]),
          builder: (context, child) => PopScope(
            // The sheet has a scope of its own, and the pane that stays is not
            // something to go back from.
            canPop: _pending == null && (words.word == null || paneStays || !window.hasWordPane),
            onPopInvokedWithResult: _onBack,
            child: child!,
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              ListenableBuilder(
                listenable: words,
                child: FocusTraversalGroup(child: main),
                builder: (context, main) => Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (listPane != null)
                      SizedBox(
                        key: const ValueKey('list pane'),
                        width: WindowClass.listPaneWidth,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(child: FocusTraversalGroup(child: listPane)),
                            const Hairline.vertical(),
                          ],
                        ),
                      ),
                    Expanded(key: const ValueKey('main'), child: main!),
                    if (window.hasWordPane && (paneStays || words.word != null))
                      SizedBox(
                        key: const ValueKey('word pane'),
                        width: window.wordPaneWidth,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Hairline.vertical(),
                            Expanded(
                              child: WordPanel(
                                controller: words,
                                onClose: paneStays ? null : closeWord,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              if (!window.hasWordPane)
                WordSheet(controller: words, onHeight: (height) => _covered.value = height),
            ],
          ),
        ),
      ),
    );
  }
}

/// A dictionary word at the right end of a list row, placed by its baseline,
/// with its mark right aligned under it (design spec 7.8 and 7.9). The mark
/// starts 0.80em below the baseline.
class LemmaColumn extends StatelessWidget {
  const LemmaColumn(
    this.lemma, {
    super.key,
    required this.size,
    required this.baseline,
    required this.markTop,
    required this.mark,
    this.color,
  });

  final Lemma lemma;
  final double size;

  /// From the top of the row.
  final double baseline;
  final double markTop;
  final WordMark mark;
  final Color? color;

  @override
  Widget build(BuildContext context) => Stack(
    alignment: Alignment.topRight,
    clipBehavior: Clip.none,
    children: [
      Transform.translate(
        offset: Offset(0, baseline - ArabicText.baselineOf(size)),
        child: ArabicWord(lemma.text, size: size, color: color),
      ),
      Padding(
        padding: EdgeInsets.only(top: markTop),
        child: FlagMark(mark, listRow: true),
      ),
    ],
  );
}
