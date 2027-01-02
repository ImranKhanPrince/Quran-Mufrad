import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../core/core.dart';
import '../../l10n/l10n.dart';
import '../../ui/shell/shell.dart';
import '../../ui/theme/theme.dart';
import '../../ui/widgets/widgets.dart';
import 'dictionary_rows.dart';
import 'letters.dart';
import 'list_parts.dart';
import 'root_list_row.dart';

/// Dictionary: every root of the Quran, by letter or by use, with search
/// (design spec 16.2).
class DictionaryScreen extends StatefulWidget {
  const DictionaryScreen({super.key});

  @override
  State<DictionaryScreen> createState() => _DictionaryScreenState();
}

class _DictionaryScreenState extends State<DictionaryScreen>
    with WhileVisible, FollowsDataLanguage {
  final TextEditingController _query = TextEditingController();
  final FocusNode _queryFocus = FocusNode();

  /// Holds the focus while the arrow keys move through the rows, and
  /// whenever nothing else on the screen has it, so that "/" works.
  final FocusNode _listFocus = FocusNode(debugLabel: 'dictionary list', skipTraversal: true);

  final Map<DictionaryOrder, ScrollController> _orderScroll = {
    for (final order in DictionaryOrder.values) order: ScrollController(),
  };
  final ScrollController _resultScroll = ScrollController();

  /// Index of the letter at the top of the list.
  final ValueNotifier<int> _letter = ValueNotifier(0);

  /// The row the arrow keys are on.
  final ValueNotifier<int?> _cursor = ValueNotifier(null);

  late RootDictionary _dictionary;
  UserStore? _store;
  DictionaryOrder _order = DictionaryOrder.alphabetical;
  double _rowHeight = 0;
  double _letterHeight = 0;
  late DictionaryRows _alphabetical;
  late DictionaryRows _mostUsed;

  /// What was typed, once it holds more than spaces.
  String _searched = '';
  List<RootMatch> _matches = const [];

  /// The language the app had when [_matches] were found.
  AppLanguage _foundIn = defaultAppLanguage;
  DictionaryRows? _results;

  /// Whether [RootDictionary.loadSearch] is still at work. Until then a search
  /// that finds nothing is not the last word.
  bool _searchLoading = false;
  bool _tabActive = false;

  /// How much of the foot of the list is covered.
  double _below = 0;

  @override
  void initState() {
    super.initState();
    _query.addListener(_onQuery);
    _orderScroll[DictionaryOrder.alphabetical]!.addListener(_onScroll);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = AppScope.of(context);
    final rowHeight = scaled(context, listRowHeight);
    final letterHeight = scaled(context, letterHeadingHeight);
    if (scope.store != _store) {
      _store = scope.store;
      _dictionary = RootDictionary.of(scope.repo);
      _rowHeight = 0;
      _loadSearch();
    }
    followWhileVisible(scope.store.changes, _onStore);
    if (rowHeight != _rowHeight || letterHeight != _letterHeight) {
      _rowHeight = rowHeight;
      _letterHeight = letterHeight;
      _alphabetical = DictionaryRows.alphabetical(
        _dictionary,
        rowHeight: rowHeight,
        letterHeight: letterHeight,
      );
      _mostUsed = DictionaryRows.mostUsed(_dictionary, rowHeight: rowHeight);
      if (_results != null) _results = _resultRows();
    }
    // Tabs that are not showing have their tickers off.
    final active = TickerMode.valuesOf(context).enabled;
    if (active && !_tabActive) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && ModalRoute.of(context)?.isCurrent != false) _listFocus.requestFocus();
      });
    }
    _tabActive = active;
  }

  @override
  void dispose() {
    _query.dispose();
    _queryFocus.dispose();
    _listFocus.dispose();
    for (final controller in _orderScroll.values) {
      controller.dispose();
    }
    _resultScroll.dispose();
    _letter.dispose();
    _cursor.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------------- state

  DictionaryRows get _rows =>
      _results ??
      switch (_order) {
        DictionaryOrder.alphabetical => _alphabetical,
        DictionaryOrder.mostUsed => _mostUsed,
      };

  ScrollController get _scroll => _results != null ? _resultScroll : _orderScroll[_order]!;

  void _onQuery() {
    final query = _query.text.trim();
    if (query == _searched) return;
    _searched = query;
    if (_resultScroll.hasClients) _resultScroll.jumpTo(0);
    _cursor.value = null;
    _search();
    if (!_searchLoading) _loadSearch(); // again, if it failed
  }

  Future<void> _loadSearch() async {
    final dictionary = _dictionary;
    if (dictionary.searchReady.value) return;
    _searchLoading = true;
    try {
      await dictionary.loadSearch();
    } on Object {
      // The dictionary words themselves can still be found.
    }
    if (!mounted || dictionary != _dictionary) return;
    _searchLoading = false;
    if (_results == null) return;
    _cursor.value = null; // the rows are others now
    _search();
  }

  void _search() => setState(() {
    _matches = _searched.isEmpty ? const [] : _find();
    _foundIn = _dictionary.repo.language.value;
    _results = _searched.isEmpty ? null : _resultRows();
  });

  List<RootMatch> _find() => _dictionary.search(_searched, noteOf: _store!.rootNote);

  DictionaryRows _resultRows() =>
      DictionaryRows.results(_matches, query: _searched, rowHeight: _rowHeight);

  /// Bangla is searched only while the app is in Bangla. What was found by a
  /// Bangla word stays listed when the language changes under it.
  bool get _keepsMatches =>
      _foundIn == AppLanguage.bn &&
      _dictionary.repo.language.value != AppLanguage.bn &&
      BanglaText.isBangla(_searched);

  /// The meanings in the rows of a result are made from the Quran data, which
  /// is in another language now. The list stays where it is.
  @override
  void onDataLanguage() {
    if (_results == null) return;
    if (_keepsMatches) {
      setState(() => _results = _resultRows());
    } else {
      _search();
    }
  }

  /// The rows follow the store by themselves. Only the user's root notes can
  /// change what a search finds.
  void _onStore() {
    if (_results == null || _keepsMatches) return;
    List<Object?> listed(List<RootMatch> matches) => [
      for (final m in matches) (m.root, m.via, m.kind),
    ];
    if (!listEquals(listed(_find()), listed(_matches))) {
      _cursor.value = null;
      _search();
    }
  }

  void _onScroll() {
    final controller = _orderScroll[DictionaryOrder.alphabetical]!;
    if (controller.hasClients) _letter.value = _alphabetical.letterAt(controller.offset);
  }

  void _chooseOrder(DictionaryOrder order) {
    _cursor.value = null;
    setState(() => _order = order);
  }

  void _jumpTo(int letter) {
    final controller = _orderScroll[DictionaryOrder.alphabetical]!;
    if (!controller.hasClients) return;
    _cursor.value = null;
    controller.jumpTo(
      math.min(_alphabetical.offsetOfLetter(letter), controller.position.maxScrollExtent),
    );
    // The last sections may be too short to reach the top.
    _letter.value = letter;
  }

  void _clear() {
    _query.clear();
    if (!_queryFocus.hasFocus) _listFocus.requestFocus();
  }

  void _open(DictionaryRow row) {
    // So that the keyboard stays away when the user comes back.
    _listFocus.requestFocus();
    switch (row) {
      case RootRow(:final root):
        AppNav.of(context).openRoot(root);
      case WordRow(:final lemma):
        AppNav.of(context).openOccurrences(lemma);
      case LetterRow():
    }
  }

  // ---------------------------------------------------------------- keyboard

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final typing = _queryFocus.hasFocus;
    final key = event.logicalKey;
    if (event.character == '/' && !typing) {
      _queryFocus.requestFocus();
    } else if (key == LogicalKeyboardKey.arrowDown || key == LogicalKeyboardKey.arrowUp) {
      _moveCursor(down: key == LogicalKeyboardKey.arrowDown);
    } else if (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.numpadEnter) {
      final cursor = _cursor.value;
      if (cursor == null || !(typing || _listFocus.hasPrimaryFocus)) return KeyEventResult.ignored;
      _open(_rows.table.rows[cursor]);
    } else if (key == LogicalKeyboardKey.escape && (typing || _query.text.isNotEmpty)) {
      _query.clear();
      _listFocus.requestFocus();
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  void _moveCursor({required bool down}) {
    if (!_queryFocus.hasFocus) _listFocus.requestFocus();
    if (!_scroll.hasClients) return;
    final position = _scroll.position;
    final next = _rows.nextRow(_cursor.value, down: down, offset: position.pixels);
    if (next == null) return;
    _cursor.value = next;
    final table = _rows.table;
    // The heading above the first root of a letter comes into view with it.
    final first = next > 0 && table.rows[next - 1] is LetterRow ? next - 1 : next;
    final top = table.offsetOf(first);
    final bottom = table.offsetOf(next) + table.extentAt(next);
    final target = math
        .min(math.max(position.pixels, bottom + _below - position.viewportDimension), top)
        .clamp(0.0, position.maxScrollExtent);
    if (target != position.pixels) _scroll.jumpTo(target);
  }

  // ------------------------------------------------------------------ layout

  @override
  Widget build(BuildContext context) => Focus(
    focusNode: _listFocus,
    onKeyEvent: _onKey,
    child: SafeArea(
      bottom: false,
      child: WindowClass.of(context).hasListPane
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(width: WindowClass.listPaneWidth, child: _pane(context)),
                Expanded(child: _column((context, side) => _deskHeader(context, side))),
              ],
            )
          : _column((context, side) => _header(context, side)),
    ),
  );

  Widget get _field => SearchField(
    hint: l10n.dictionary.searchHint,
    controller: _query,
    focusNode: _queryFocus,
    onClear: _clear,
  );

  Widget _column(Widget Function(BuildContext context, double side) header) => LayoutBuilder(
    builder: (context, constraints) {
      final side = sidePaddingFor(constraints.maxWidth);
      return UndoBarRegion(
        gutter: side,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            header(context, side),
            // With the bottom inset that the region gives it.
            Expanded(child: Builder(builder: (context) => _list(context, side))),
          ],
        ),
      );
    },
  );

  /// How much the list holds. Nothing while a search may still find something.
  String get _count => _results == null
      ? rootCount(_dictionary.alphabetical.length)
      : _matches.isEmpty && _searchLoading
      ? ''
      : resultCount(_matches);

  /// Below 1280: title and order, search, letters or the number of results.
  Widget _header(BuildContext context, double side) {
    final wide = side >= AppSpace.s48;
    final c = AppColors.of(context);
    final gutter = EdgeInsets.symmetric(horizontal: side);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: wide ? 22 : 10),
        Padding(
          padding: gutter,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            runSpacing: AppSpace.s8,
            children: [
              Semantics(
                header: true,
                child: Text(l10n.common.dictionary, style: AppType.title.on(c.t1)),
              ),
              SegmentedControl(
                segments: {for (final order in DictionaryOrder.values) order: order.label},
                value: _order,
                onChanged: _chooseOrder,
              ),
            ],
          ),
        ),
        SizedBox(height: wide ? AppSpace.s16 : AppSpace.s12),
        Padding(padding: gutter, child: _field),
        if (_results != null)
          Padding(
            padding: gutter.copyWith(top: AppSpace.s12, bottom: AppSpace.s10),
            child: Semantics(
              liveRegion: true,
              child: Text(_count, style: AppType.meta.on(c.t3)),
            ),
          )
        else if (_order == DictionaryOrder.alphabetical)
          Padding(
            // Wider than the list by the air around the outer letters.
            padding: EdgeInsets.symmetric(
              horizontal: wide ? side - AppSpace.s10 : 0,
              vertical: AppSpace.s6,
            ),
            child: LetterStrip(
              letters: _alphabetical.letters,
              current: _letter,
              onTap: _jumpTo,
              sidePadding: wide ? 0 : side - AppSpace.s10,
            ),
          )
        else
          SizedBox(height: wide ? AppSpace.s16 : AppSpace.s12),
        Padding(padding: gutter, child: const Hairline()),
      ],
    );
  }

  /// From 1280: how much the list below holds.
  Widget _deskHeader(BuildContext context, double side) => SizedBox(
    height: scaled(context, 56),
    child: DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.of(context).divider)),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: side),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Semantics(
            liveRegion: _results != null,
            child: Text(_count, style: AppType.body.weight(600)),
          ),
        ),
      ),
    ),
  );

  /// From 1280: the pane where Read keeps its surah list.
  Widget _pane(BuildContext context) {
    final c = AppColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(right: BorderSide(color: c.divider)),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(12, 14, 13, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Semantics(
                header: true,
                child: Text(l10n.common.dictionary, style: AppType.titlePane.on(c.t1)),
              ),
            ),
            const SizedBox(height: 14),
            for (final order in DictionaryOrder.values)
              Tappable(
                onTap: () => _chooseOrder(order),
                selected: order == _order,
                inGroup: true,
                child: Container(
                  height: scaled(context, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  alignment: Alignment.centerLeft,
                  child: Text(order.label, style: AppType.body.weight(order == _order ? 600 : 500)),
                ),
              ),
            const SizedBox(height: 10),
            _field,
            if (_results == null && _order == DictionaryOrder.alphabetical) ...[
              const SizedBox(height: 14),
              Align(
                child: LetterGrid(letters: _alphabetical.letters, current: _letter, onTap: _jumpTo),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _list(BuildContext context, double side) {
    // The keyboard covers the end of the list.
    final below = _below = math.max(
      MediaQuery.paddingOf(context).bottom,
      MediaQuery.viewInsetsOf(context).bottom,
    );
    final rows = _rows;
    if (rows.table.length == 0) {
      return Padding(
        padding: EdgeInsets.only(bottom: below),
        child: _searchLoading
            ? null
            : EmptyState(
                l10n.dictionary.noMatch,
                action: l10n.common.clearSearch,
                onAction: _clear,
              ),
      );
    }
    final searching = _results != null;
    return ListView.custom(
      // Each order keeps its place, also while the other one or a search is
      // showing. Results always start at the top.
      key: searching ? const ValueKey('results') : PageStorageKey(_order),
      controller: _scroll,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.fromLTRB(side, 0, side, below),
      itemExtentBuilder: rows.table.extentBuilder,
      childrenDelegate: ExtentTableDelegate(
        rows.table,
        (context, index) => switch (rows.table.rows[index]) {
          LetterRow(:final letter, :final count) => ListHeading(
            text: TextSpan(
              text: rootCount(count),
              style: AppType.meta.on(AppColors.of(context).t3),
            ),
            arabic: ArabicText(letter, size: 26),
            baseline: 32,
          ),
          final RootRow row => _CursorOutline(
            key: ValueKey(row.root.id),
            index: index,
            cursor: _cursor,
            child: RootListRow(row, onTap: () => _open(row)),
          ),
          final WordRow row => _CursorOutline(
            key: ValueKey(row.lemma),
            index: index,
            cursor: _cursor,
            child: WordListRow(row, onTap: () => _open(row)),
          ),
        },
      ),
    );
  }
}

/// Outlines the row the arrow keys are on. Rows are not tab stops of their
/// own: there are 1,651 of them.
class _CursorOutline extends StatelessWidget {
  const _CursorOutline({super.key, required this.index, required this.cursor, required this.child});

  final int index;
  final ValueListenable<int?> cursor;
  final Widget child;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: cursor,
    child: ExcludeFocus(child: child),
    builder: (context, at, child) => Stack(
      clipBehavior: Clip.none,
      fit: StackFit.expand,
      children: [
        child!,
        if (at == index)
          Positioned(
            left: -AppSpace.s12,
            right: -AppSpace.s12,
            top: 0,
            bottom: 0,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.all(color: AppColors.of(context).t1, width: 2),
                  borderRadius: BorderRadius.circular(AppRadius.row),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}
