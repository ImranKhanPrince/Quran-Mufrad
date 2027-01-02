import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../core/core.dart';
import '../../l10n/l10n.dart';
import '../../ui/ayah/ayah.dart';
import '../../ui/shell/shell.dart';
import '../../ui/theme/theme.dart';
import '../../ui/widgets/widgets.dart';
import '../word/word_controller.dart';
import 'ayah_foot.dart';
import 'reader_metrics.dart';
import 'reader_rows.dart';
import 'row_sliver.dart';

/// Where the reader should be. A new object is a jump, even to the same
/// place.
class ReaderPlace {
  ReaderPlace(this.surah, {required this.ayah, this.word}) : _jump = Object();

  ReaderPlace._(this.surah, this.ayah, this.word, this._jump);

  /// The same place, and no jump, in [surah] as it is in another language.
  ReaderPlace inSurah(Surah surah) => ReaderPlace._(surah, ayah, word, _jump);

  bool isSameJump(ReaderPlace other) => other._jump == _jump;

  final Object _jump;

  final Surah surah;
  final int ayah;

  /// A word that must be in view.
  final int? word;
}

/// The text of one surah: the scrolling list, the words' gestures and the
/// keyboard (design spec 7.1).
///
/// It keeps its place when the width, the text size, the settings, the Arabic
/// font or the language change.
class ReaderText extends StatefulWidget {
  const ReaderText({
    super.key,
    required this.place,
    required this.settings,
    required this.words,
    required this.covered,
    required this.isCut,
    required this.onTap,
    required this.onHold,
    required this.onCollect,
    required this.onRest,
    this.onScroll,
  });

  final ReaderPlace place;
  final Settings settings;
  final WordController words;

  /// Height of the word sheet over the lower part of the page, 0 without one.
  final ValueListenable<double> covered;

  /// Set to whether the top edge cuts through the text.
  final ValueNotifier<bool> isCut;
  final ValueChanged<Word> onTap;
  final ValueChanged<Word> onHold;

  /// The key C.
  final ValueChanged<Word> onCollect;

  /// Called when scrolling stops and when the selection changes: [top] is
  /// the first ayah in the window, [current] the ayah of the selected word
  /// while that is on screen, otherwise [top].
  final void Function(int top, int current) onRest;

  /// Called while the user scrolls, but not when the text moves by itself to
  /// keep a word clear of the sheet.
  final VoidCallback? onScroll;

  @override
  State<ReaderText> createState() => ReaderTextState();
}

class ReaderTextState extends State<ReaderText> {
  static const Key _centre = ValueKey('anchor');

  /// Empty room after the last ayah.
  static const double _bottomSpace = 40;

  final FocusNode _focus = FocusNode(debugLabel: 'reader');

  /// The word with the keyboard outline, or null while it is not shown.
  final ValueNotifier<WordLoc?> _cursor = ValueNotifier(null);

  /// The word last used, where the keyboard goes on from.
  WordLoc? _last;
  bool _focusedQuietly = false;

  /// Whether this tab, and this page in it, is the one on screen.
  bool _onScreen = false;

  ReaderRows? _rows;
  ScrollController? _scroll;
  double _height = 0;
  late ReaderPlace _shown;

  /// What the last layout held on to, the scroll offset it came to, and the word
  /// that was selected then. While both are still the same, the next layout holds
  /// on to it again: the line at the top begins with an earlier word each time,
  /// so a new spot for every width of a window being resized would creep back.
  ({ReadingSpot spot, double offset, WordLoc? selected})? _kept;

  /// The list as it was last built, for as long as [_rows] stay the same. A
  /// new height, as when the bottom bar goes away for the word sheet, then
  /// costs a layout and builds no row again.
  Widget? _view;

  /// The ayah whose dividing line is left out, see [ReaderRows.undividedAt].
  ValueNotifier<int> _undivided = ValueNotifier(0);

  /// Whether [showWord] is moving the text.
  bool _moving = false;

  int get _surah => widget.place.surah.meta.number;

  double get _offset {
    final scroll = _scroll!;
    return scroll.hasClients ? scroll.offset : scroll.initialScrollOffset;
  }

  /// Clear of the word sheet, or of what the bottom inset stands for.
  double get _visibleHeight =>
      math.max(0, _height - math.max(widget.covered.value, MediaQuery.paddingOf(context).bottom));

  double _spaceBelow(BuildContext context) =>
      math.max(_bottomSpace + MediaQuery.paddingOf(context).bottom, widget.covered.value);

  /// The selected word, if it is in this surah.
  WordLoc? get _selected {
    final loc = widget.words.word?.loc;
    return loc?.surah == _surah ? loc : null;
  }

  @override
  void initState() {
    super.initState();
    _shown = widget.place;
    widget.words.addListener(_onWords);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Another tab or page had the keyboard in the meantime. Escape closes the
    // open word again without a click in the text first.
    final onScreen = TickerMode.valuesOf(context).enabled;
    if (onScreen && !_onScreen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _onScreen && widget.words.word != null) _focusQuietly();
      });
    }
    _onScreen = onScreen;
  }

  @override
  void didUpdateWidget(ReaderText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.words != widget.words) {
      oldWidget.words.removeListener(_onWords);
      widget.words.addListener(_onWords);
      _view = null;
    }
    if (oldWidget.covered != widget.covered) _view = null;
  }

  @override
  void dispose() {
    widget.words.removeListener(_onWords);
    _scroll?.dispose();
    _undivided.dispose();
    _focus.dispose();
    _cursor.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------------- place

  /// Makes the rows for this size if the ones there are do not fit any more,
  /// and decides where they start.
  void _prepare(ReaderMetrics metrics, Size size) {
    final old = _rows;
    final script = AppScope.of(context).script;
    final jump = old == null || !_shown.isSameJump(widget.place);
    final sameLayout =
        !jump &&
        old.blocks.surah == widget.place.surah &&
        old.blocks.metrics == metrics &&
        old.blocks.width == size.width &&
        old.blocks.script == script;
    final oldHeight = _height;
    _height = size.height;
    if (sameLayout &&
        (size.height <= oldHeight || old.anchor == 1 || !old.endsWithin(size.height))) {
      return;
    }

    final blocks =
        old != null &&
            old.blocks.surah == widget.place.surah &&
            old.blocks.metrics == metrics &&
            old.blocks.width == size.width &&
            old.blocks.script == script
        ? old.blocks
        : ReaderBlocks(
            surah: widget.place.surah,
            metrics: metrics,
            width: size.width,
            script: script,
          );
    final ReaderRows rows;
    final double offset;
    ReadingSpot? spot;
    if (jump) {
      final place = _shown = widget.place;
      _last = place.word == null ? null : WordLoc(_surah, place.ayah, place.word!);
      _cursor.value = null;
      rows = ReaderRows.around(blocks, place.ayah, height: size.height);
      offset = rows.offsetToShow(place.ayah, word: place.word, visibleHeight: _visibleHeight);
    } else {
      final kept = _kept;
      spot = kept != null && kept.offset == _offset && kept.selected == _selected
          ? kept.spot
          : old.spotAt(
              _offset,
              height: math.max(0, oldHeight - widget.covered.value),
              selected: _selected,
            );
      rows = ReaderRows.around(blocks, math.max(1, spot.ayah), height: size.height);
      offset = rows.offsetOfSpot(spot);
    }
    final start = rows.clamp(offset, height: size.height, bottomSpace: _spaceBelow(context));
    _kept = spot == null ? null : (spot: spot, offset: start, selected: _selected);
    final before = _scroll;
    final undividedBefore = _undivided;
    _rows = rows;
    _scroll = ScrollController(initialScrollOffset: start, keepScrollOffset: false);
    _undivided = ValueNotifier(rows.undividedAt(start));
    _view = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      before?.dispose();
      undividedBefore.dispose();
      if (mounted) _rest();
    });
  }

  /// Scrolls as the sheet opens: the ayah of [loc] starts at the top, and the
  /// word stays clear of the sheet, which will cover [covered]. With [always]
  /// false it does so only if the word is not in plain view already.
  ///
  /// With [resized] the sheet is there because the window changed: the text
  /// moves at once, and only if the word is behind the sheet. A word the user
  /// had scrolled away stays away.
  void showWord(WordLoc loc, {required double covered, bool always = true, bool resized = false}) {
    final rows = _rows;
    final scroll = _scroll;
    if (rows == null || scroll == null || !scroll.hasClients || loc.surah != _surah) return;
    final height = scroll.position.viewportDimension;
    final visible = math.max(0.0, height - covered);
    if (resized && !rows.shows(loc, scroll.offset, height)) return;
    if (!always && rows.shows(loc, scroll.offset, visible, wholly: true)) return;
    final target = rows.offsetToShow(loc.ayah, word: loc.word, visibleHeight: visible);
    if ((target - scroll.offset).abs() < 1) return;
    final duration = resized ? Duration.zero : AppMotion.sheetOpen.of(context);
    _moving = true;
    if (duration == Duration.zero) {
      scroll.jumpTo(target);
      _moving = false;
    } else {
      scroll
          .animateTo(target, duration: duration, curve: AppMotion.sheetOpen.curve)
          .whenComplete(() => _moving = false);
    }
  }

  bool _onScroll(ScrollNotification notification) {
    if (notification.depth != 0) return false;
    if (notification is ScrollUpdateNotification) {
      // Passing the space between two ayahs does not make the line flicker.
      if (_rows!.cutsText(_offset)) widget.isCut.value = true;
      _undivided.value = _rows!.undividedAt(_offset);
      if (!_moving) widget.onScroll?.call();
    } else if (notification is ScrollEndNotification) {
      _rest();
    }
    return false;
  }

  void _onWords() {
    if (_rows != null) _rest();
  }

  void _rest() {
    final rows = _rows!;
    final offset = _offset;
    widget.isCut.value = rows.cutsText(offset);
    final top = rows.topAyah(offset);
    final selected = _selected;
    final seen = selected != null && rows.shows(selected, offset, _height);
    widget.onRest(top, seen ? selected.ayah : top);
  }

  // ---------------------------------------------------------------- keyboard

  void _tap(Word word) {
    _last = word.loc;
    _cursor.value = null;
    _focusQuietly();
    widget.onTap(word);
  }

  /// Takes the keyboard without outlining a word and without scrolling to it.
  void _focusQuietly() {
    if (_focus.hasFocus || !_focus.canRequestFocus) return;
    _focusedQuietly = true;
    _focus.requestFocus();
  }

  void _onFocus(bool focused) {
    final quietly = _focusedQuietly;
    _focusedQuietly = false;
    if (!focused) {
      _cursor.value = null;
    } else if (!quietly && FocusManager.instance.highlightMode == FocusHighlightMode.traditional) {
      _moveTo(_selected ?? _rows!.firstWordFrom(_offset));
    }
  }

  Word _wordAt(WordLoc loc) => widget.place.surah.ayah(loc.ayah).words[loc.word - 1];

  /// Where a movement starts: the outlined word, else the selected or the
  /// last used one if it can be seen.
  WordLoc? get _start {
    if (_cursor.value != null) return _cursor.value;
    for (final loc in [_selected, _last]) {
      if (loc != null && _rows!.shows(loc, _offset, _visibleHeight)) return loc;
    }
    return null;
  }

  void _moveTo(WordLoc loc) {
    _cursor.value = _last = loc;
    final range = _rows!.rangeOf(loc);
    final offset = _offset;
    // Room for the outline, which stands 4 outside the word's area.
    const margin = 8.0;
    if (range.top - margin < offset) {
      _jumpTo(range.top - margin);
    } else if (range.bottom + margin > offset + _visibleHeight) {
      _jumpTo(range.bottom + margin - _visibleHeight);
    }
  }

  Future<void> _openTafsir(int ayah) async {
    final opened = await openLink(tafsirOf(_surah, ayah, appLanguage.value));
    if (!opened && mounted) UndoBar.tell(context, () => l10n.links.noBrowser);
  }

  void _jumpTo(double offset) {
    final position = _scroll!.position;
    position.jumpTo(offset.clamp(position.minScrollExtent, position.maxScrollExtent));
  }

  /// The word [step] places on in reading order, or null at the ends.
  WordLoc? _neighbour(WordLoc from, int step) {
    final ayahs = widget.place.surah.ayahs;
    final word = from.word + step;
    if (word < 1) {
      if (from.ayah == 1) return null;
      return ayahs[from.ayah - 2].words.last.loc;
    }
    if (word <= ayahs[from.ayah - 1].words.length) return WordLoc(_surah, from.ayah, word);
    return from.ayah == ayahs.length ? null : WordLoc(_surah, from.ayah + 1, 1);
  }

  /// The nearest word one line up (-1) or down (1).
  WordLoc? _across(WordLoc from, int step) {
    final blocks = _rows!.blocks;
    final layout = blocks.layoutOf(from.ayah);
    final line = layout.lines[layout.lineOf(from.word)];
    final x = line.cellOf(from)!.centre;
    final index = line.index + step;
    final AyahLine next;
    if (index >= 0 && index < layout.lines.length) {
      next = layout.lines[index];
    } else {
      final ayah = from.ayah + step;
      if (ayah < 1 || ayah > blocks.last) return null;
      final lines = blocks.layoutOf(ayah).lines;
      next = step > 0 ? lines.first : lines.last;
    }
    return next.nearestTo(x).word.loc;
  }

  void _page(int direction) {
    final position = _scroll!.position;
    final target = position.pixels + direction * (_visibleHeight - 60);
    _jumpTo(target);
    _cursor.value = null;
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent || _rows == null) return KeyEventResult.ignored;
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isControlPressed || keyboard.isMetaPressed || keyboard.isAltPressed) {
      return KeyEventResult.ignored;
    }
    void move(WordLoc? Function(WordLoc from) next) {
      final from = _start;
      final to = from == null ? _rows!.firstWordFrom(_offset) : next(from) ?? from;
      _moveTo(to);
    }

    switch (event.logicalKey) {
      case LogicalKeyboardKey.arrowLeft:
        move((from) => _neighbour(from, 1));
      case LogicalKeyboardKey.arrowRight:
        move((from) => _neighbour(from, -1));
      case LogicalKeyboardKey.arrowUp:
        move((from) => _across(from, -1));
      case LogicalKeyboardKey.arrowDown:
        move((from) => _across(from, 1));
      case LogicalKeyboardKey.pageDown:
        _page(1);
      case LogicalKeyboardKey.pageUp:
        _page(-1);
      case LogicalKeyboardKey.enter || LogicalKeyboardKey.numpadEnter:
        final loc = _start;
        if (event is KeyDownEvent && loc != null && loc != _selected) widget.onTap(_wordAt(loc));
      case LogicalKeyboardKey.keyC:
        final loc = _start;
        if (event is KeyDownEvent && loc != null) widget.onCollect(_wordAt(loc));
      case LogicalKeyboardKey.keyT:
        if (event is KeyDownEvent) _openTafsir(_start?.ayah ?? _rows!.topAyah(_offset));
      case LogicalKeyboardKey.escape when widget.words.word != null:
        widget.words.close();
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  // ---------------------------------------------------------------- building

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: _focus,
      onFocusChange: _onFocus,
      onKeyEvent: _onKey,
      // One tab stop. What a veil does, the word panel offers as well, and the
      // key T is the link to the tafsir.
      descendantsAreFocusable: false,
      child: NotificationListener<ScrollNotification>(
        onNotification: _onScroll,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final size = constraints.biggest;
            _prepare(ReaderMetrics.of(context, widget.settings, width: size.width), size);
            return _view ??= _list(_rows!);
          },
        ),
      ),
    );
  }

  Widget _list(ReaderRows rows) {
    final metrics = rows.blocks.metrics;
    Widget row(BuildContext context, ReaderRow row) => _row(row, metrics);
    return CustomScrollView(
      key: ObjectKey(rows),
      controller: _scroll,
      center: _centre,
      slivers: [
        RowSliver(run: rows.above, builder: row),
        RowSliver(key: _centre, run: rows.below, builder: row),
        SliverToBoxAdapter(
          child: ValueListenableBuilder(
            valueListenable: widget.covered,
            // With its own context: it follows the insets by itself.
            builder: (context, _, _) => SizedBox(height: _spaceBelow(context)),
          ),
        ),
      ],
    );
  }

  Widget _row(ReaderRow row, ReaderMetrics metrics) => switch (row) {
    LeadRow() => _Lead(row, metrics),
    NumberRow() => Padding(
      padding: EdgeInsets.only(left: metrics.gutter, top: metrics.top),
      child: _Number(_surah, row.ayah),
    ),
    LineRow() => _line(row, metrics),
    FootRow() => ListenableBuilder(
      listenable: Listenable.merge([widget.words, _undivided]),
      builder: (context, _) => AyahFoot(
        row,
        metrics: metrics,
        hidden: widget.words.hidesTranslationOf(widget.place.surah.ayah(row.ayah)),
        hasDivider: row.hasDivider && row.ayah != _undivided.value,
        onShow: widget.words.showTranslations,
        onTafsir: () => _openTafsir(row.ayah),
      ),
    ),
  };

  Widget _line(LineRow row, ReaderMetrics metrics) {
    final line = Positioned(
      left: metrics.textLeft,
      top: row.inset,
      child: ListenableBuilder(
        listenable: Listenable.merge([widget.words, _cursor]),
        builder: (context, _) => AyahLineView(
          row.line,
          selected: widget.words.word?.loc,
          focused: _cursor.value,
          hidesGloss: widget.words.hidesGlossOf,
          onTap: _tap,
          onLongPress: widget.onHold,
        ),
      ),
    );
    return Stack(
      clipBehavior: Clip.none,
      children: [
        if (row.hangsNumber)
          Positioned(
            left: metrics.gutter,
            top: 0,
            child: Baseline(
              baseline: row.inset + row.line.baseline,
              baselineType: TextBaseline.alphabetic,
              child: _Number(_surah, row.ayah),
            ),
          ),
        line,
      ],
    );
  }
}

class _Number extends StatelessWidget {
  const _Number(this.surah, this.ayah);

  final int surah;
  final int ayah;

  @override
  Widget build(BuildContext context) => Text(
    l10n.common.place(surah, ayah),
    softWrap: false,
    style: AppType.gloss.weight(500).on(AppColors.of(context).t3),
  );
}

class _Lead extends StatelessWidget {
  const _Lead(this.row, this.metrics);

  final LeadRow row;
  final ReaderMetrics metrics;

  @override
  Widget build(BuildContext context) {
    if (!row.hasBasmala) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.fromLTRB(
        metrics.gutter,
        metrics.leadTop + ReaderBlocks.basmalaTop,
        metrics.gutter,
        0,
      ),
      child: Align(
        alignment: Alignment.topCenter,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: ArabicText.quran(AppScope.of(context).script.basmala, size: metrics.ayah.q),
        ),
      ),
    );
  }
}
