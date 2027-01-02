import 'dart:math' as math;

import 'package:flutter/rendering.dart' show RenderSliverFixedExtentList;
import 'package:flutter/widgets.dart';

import '../../core/core.dart';
import '../../l10n/l10n.dart';
import '../../ui/shell/shell.dart';
import '../../ui/theme/theme.dart';
import '../../ui/widgets/widgets.dart';
import '../revise/card_place.dart';
import '../word/know_rows.dart' show textWidth;
import '../word/word_controller.dart';
import 'library_controls.dart';
import 'library_filter.dart';
import 'library_rows.dart';
import 'word_host.dart';

/// Library: the user's words and roots, newest first (design spec 7.8, 9.2).
class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> with WordHost {
  /// Below this height the header scrolls away with the list.
  static const double _pinnedFrom = 480;

  /// The widest the list gets, as on the root page and in the Dictionary.
  static const double _maxWidth = 760;

  final TextEditingController _search = TextEditingController();
  final FocusNode _searchFocus = FocusNode(debugLabel: 'library search');

  LibraryView _view = LibraryView.words;
  LibraryFilter _filter = const LibraryFilter();
  LibraryCounts? _counts;

  /// Every meaning and spelling of the words, once the search has asked for
  /// it. Null until then.
  SearchIndex? _index;

  /// The same, loaded but not in use yet: the list is being touched.
  SearchIndex? _nextIndex;
  bool _indexLoading = false;

  /// Fingers on the list.
  int _touches = 0;
  final GlobalKey _listKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _searchFocus.addListener(_onSearchFocus);
  }

  @override
  void dispose() {
    _search.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _onSearchFocus() {
    if (_searchFocus.hasFocus) _loadIndex();
  }

  /// Asks for what the search looks through, the first time he searches.
  /// Until it is there the search knows what the rows show.
  Future<void> _loadIndex() async {
    if (_indexLoading || _index != null || _nextIndex != null) return;
    setState(() => _indexLoading = true);
    SearchIndex? index;
    try {
      index = await repo.loadSearchIndex();
    } on Object {
      // The next letter tries again.
    }
    if (!mounted) return;
    setState(() => _indexLoading = false);
    _nextIndex = index;
    _useIndex();
  }

  /// Searches again with the loaded index, but never under a finger or while
  /// the list still moves. The row at the top edge stays where it is.
  void _useIndex() {
    final next = _nextIndex;
    if (!mounted || next == null) return;
    if (_touches > 0 || scroll.hasClients && scroll.position.isScrollingNotifier.value) return;
    final before = _shownIds();
    final list = _listKey.currentContext?.findRenderObject();
    setState(() {
      _index = next;
      _nextIndex = null;
    });
    if (list is! RenderSliverFixedExtentList || !list.attached) return;
    final extent = list.itemExtent;
    final top = list.constraints.scrollOffset ~/ extent;
    if (list.constraints.scrollOffset <= 0 || top >= before.length) return;
    final moved = _shownIds().indexOf(before[top]) - top;
    if (moved > 0) scroll.position.correctBy(moved * extent);
  }

  /// Once the touch or the scrolling that is ending is over.
  void _useIndexSoon() {
    if (_nextIndex == null) return;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) => _useIndex())
      ..ensureVisualUpdate();
  }

  void _onTouchEnd(PointerEvent event) {
    _touches--;
    _useIndexSoon();
  }

  List<WordEntry> get _foundWords => filterWords(repo, store.entries, _filter, index: _index);

  List<CollectedRoot> get _foundRoots => filterRoots(
    repo,
    store.collectedRoots,
    _filter.search,
    noteOf: store.rootNote,
    index: _index,
  );

  List<int> _shownIds() => _view == LibraryView.words
      ? [for (final e in _foundWords) e.lemma.id]
      : [for (final r in _foundRoots) r.root.id];

  @override
  ({double offset, double extent})? placeOfRow(Lemma lemma) {
    final list = _listKey.currentContext?.findRenderObject();
    final index = _view == LibraryView.words ? _shownIds().indexOf(lemma.id) : -1;
    if (index < 0 || list is! RenderSliverFixedExtentList || !list.attached) return null;
    return (
      offset: list.constraints.precedingScrollExtent + index * list.itemExtent,
      extent: list.itemExtent,
    );
  }

  void _setFilter(LibraryFilter filter) {
    if (filter.search != _filter.search) _loadIndex();
    setState(() {
      _filter = filter;
      // The list is another one now anyway.
      _index = _nextIndex ?? _index;
      _nextIndex = null;
    });
    _toTop();
  }

  void _setView(LibraryView view) {
    closeWord();
    setState(() => _view = view);
    _toTop();
  }

  void _toTop() {
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  void _clearFilters() {
    _search.clear();
    _setFilter(const LibraryFilter());
  }

  void _openWord(WordEntry entry, BuildContext row) {
    _searchFocus.unfocus();
    toggleWord(
      entry.lemma,
      ready: cardPlaceIfLoaded(repo, store, entry.lemma)?.word,
      load: () async => repo.wordAt(await store.cardLocation(entry)),
      origin: WordOrigin.library,
      row: row,
    );
  }

  @override
  Widget build(BuildContext context) =>
      VisibleBuilder(listenable: store.changes, builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final entries = store.entries;
    final roots = store.collectedRoots;
    var counts = _counts;
    if (counts == null || !identical(counts.entries, entries)) {
      _counts = counts = LibraryCounts(entries);
    }
    final controls = LibraryControls(
      view: _view,
      filter: _filter,
      counts: counts,
      summary: librarySummary(entries.length, roots.length),
      isEmpty: entries.isEmpty,
      search: _search,
      searchFocus: _searchFocus,
      onView: _setView,
      onFilter: _setFilter,
    );
    final desktop = WindowClass.of(context).hasListPane;
    final list = _view == LibraryView.words
        ? _wordList(_foundWords, columns: desktop)
        : _rootList(_foundRoots, columns: desktop);
    final nothing = _view == LibraryView.words ? entries.isEmpty : roots.isEmpty;

    return withPanel(
      context,
      listPane: desktop ? LibraryPane(controls) : null,
      paneStays: desktop,
      main: desktop
          ? _desktopColumn(context, controls, list, nothing: nothing)
          : _column(controls, list, nothing: nothing),
    );
  }

  _Rows _wordList(List<WordEntry> found, {required bool columns}) => (
    count: found.length,
    row: (i) => WordRow(
      found[i],
      key: ValueKey(found[i].lemma.id),
      selected: selected,
      columns: columns,
      onTap: (row) => _openWord(found[i], row),
    ),
  );

  _Rows _rootList(List<CollectedRoot> found, {required bool columns}) => (
    count: found.length,
    row: (i) => RootRow(
      found[i],
      key: ValueKey(found[i].root.id),
      wideLine: columns,
      onTap: () {
        _searchFocus.unfocus();
        AppNav.of(context).openRoot(found[i].root, back: () => l10n.library.rootsView);
      },
    ),
  );

  Widget _emptyState({required bool nothing}) {
    if (!nothing) {
      // Not the last word yet.
      if (_indexLoading && _filter.search.trim().isNotEmpty) return const SizedBox.shrink();
      return EmptyState(
        l10n.library.noMatch,
        action: l10n.library.clearFilters,
        onAction: _clearFilters,
      );
    }
    final empty = EmptyState(
      _view == LibraryView.words ? l10n.library.noWords : l10n.library.noRoots,
      action: l10n.common.openReader,
      onAction: () => AppNav.of(context).go(AppTab.read),
    );
    // A list of roots can be empty while there are words.
    if (store.entries.isNotEmpty) return empty;
    return Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: [empty, const _BringBack()]),
    );
  }

  /// The list, or the sentence that takes its place, as one scroll view with
  /// [header] at its start if given. [margin] is where the rows' touch areas
  /// begin.
  Widget _body(_Rows rows, {required bool nothing, required double margin, Widget? header}) =>
      _watched(
        CustomScrollView(
          controller: scroll,
          slivers: [
            if (header != null) SliverToBoxAdapter(child: header),
            if (rows.count == 0)
              withRoomBelow(
                (context, room) => SliverLayoutBuilder(
                  builder: (context, constraints) => SliverToBoxAdapter(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: math.max(
                          0,
                          constraints.viewportMainAxisExtent -
                              constraints.precedingScrollExtent -
                              room,
                        ),
                      ),
                      child: _emptyState(nothing: nothing),
                    ),
                  ),
                ),
              )
            else ...[
              SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: margin),
                sliver: SliverFixedExtentList.builder(
                  key: _listKey,
                  itemExtent: scaled(context, libraryRowHeight),
                  itemCount: rows.count,
                  itemBuilder: (context, i) => rows.row(i),
                ),
              ),
              SliverToBoxAdapter(child: roomBelow()),
            ],
          ],
        ),
      );

  /// Tells when the list is let go of and has come to rest.
  Widget _watched(Widget list) => NotificationListener<ScrollEndNotification>(
    onNotification: (_) {
      _useIndexSoon();
      return false;
    },
    child: Listener(
      onPointerDown: (_) => _touches++,
      onPointerUp: _onTouchEnd,
      onPointerCancel: _onTouchEnd,
      child: list,
    ),
  );

  /// Phone and tablet, by the width of the column itself.
  Widget _column(LibraryControls controls, _Rows rows, {required bool nothing}) => LayoutBuilder(
    builder: (context, box) {
      final wide = box.maxWidth >= 600;
      final gutter = wide ? math.max(48.0, (box.maxWidth - _maxWidth) / 2) : 20.0;
      final inset = MediaQuery.paddingOf(context).top;
      final header = LibraryHeader(
        controls,
        wide: wide,
        gutter: gutter,
        top:
            inset +
            (wide
                ? 22
                : WindowClass.of(context).isCompact
                ? 10
                : 18),
      );
      final pinned = box.maxHeight >= _pinnedFrom;
      return UndoBarRegion(
        gutter: gutter,
        child: Column(
          children: [
            if (pinned) header,
            Expanded(
              child: _body(
                rows,
                nothing: nothing,
                margin: gutter - rowOutset,
                header: pinned ? null : header,
              ),
            ),
          ],
        ),
      );
    },
  );

  Widget _desktopColumn(
    BuildContext context,
    LibraryControls controls,
    _Rows rows, {
    required bool nothing,
  }) => LayoutBuilder(
    builder: (context, box) {
      final gutter = math.max(40.0, (box.maxWidth - _maxWidth) / 2);
      return UndoBarRegion(
        gutter: gutter,
        child: Column(
          children: [
            SizedBox(height: MediaQuery.paddingOf(context).top),
            if (!nothing) ...[
              SizedBox(
                height: scaled(context, 55),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: gutter),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          controls.listTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          // 20 high, and 21 in Bangla, whose signs an ellipsis would cut.
                          style: AppType.body.weight(600),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Text(
                        l10n.library.newestFirst,
                        style: AppType.sys.on(AppColors.of(context).t3),
                      ),
                    ],
                  ),
                ),
              ),
              const Hairline(),
            ],
            Expanded(
              child: _body(
                rows,
                nothing: nothing,
                margin: gutter - rowOutset,
                header: const SizedBox(height: 6),
              ),
            ),
          ],
        ),
      );
    },
  );
}

/// Under the empty Library, for someone who comes back after a new install:
/// one quiet line that leads to Settings, where Import is.
class _BringBack extends StatelessWidget {
  const _BringBack();

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final question = l10n.common.usedBefore;
    final answer = l10n.common.importInSettings;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      child: Tappable.builder(
        onTap: () => AppNav.of(context).go(AppTab.settings),
        radius: 4,
        semanticLabel: '$question $answer',
        builder: (context, state) => LayoutBuilder(
          builder: (context, box) {
            final style = AppType.meta.on(c.t2);
            final line = state.active ? c.t1 : c.outline;
            return Wrap(
              alignment: WrapAlignment.center,
              children: [
                Text('$question ', style: AppType.meta.on(c.t3)),
                if (textWidth(context, answer, style) <= box.maxWidth)
                  Underlined(
                    color: line,
                    child: Text(answer, style: style),
                  )
                else
                  // [Underlined] draws one line, which under two would look like
                  // a rule: here every line has its own. Of about equal length,
                  // so that no word is left alone on the second.
                  BalancedText(
                    answer,
                    style: style.copyWith(
                      // One font for words and spaces, or the line would step
                      // down at every space.
                      fontFamily: appLanguage.value == AppLanguage.bn ? AppType.banglaSans : null,
                      decoration: TextDecoration.underline,
                      decorationColor: line,
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// The rows of a list, built one at a time.
typedef _Rows = ({int count, Widget Function(int index) row});
