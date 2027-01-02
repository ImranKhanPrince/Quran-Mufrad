import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../core/core.dart';
import '../../ui/shell/shell.dart';
import '../../ui/theme/theme.dart';
import '../../ui/widgets/widgets.dart';
import '../word/know_rows.dart' show textWidth;
import '../word/tuck.dart';
import '../word/word_controller.dart';
import 'root_figures.dart';
import 'root_groups.dart';
import 'root_note.dart';
import 'word_host.dart';

/// Everything about one root: the user's note on it and all its dictionary
/// words by verb family (design spec 7.9 and 9.2).
///
/// [from] is the word it was opened from while its meaning is still being
/// guessed. Its gloss stays hidden until the user opens that word here.
class RootPage extends StatefulWidget {
  const RootPage({super.key, required this.root, this.from, this.back, this.overPage = false});

  final RootInfo root;
  final Lemma? from;

  /// Where back leads. Without it: the name of the tab.
  final String? back;

  /// The page stands above another page of its tab: the way back is the plain
  /// one, whatever [back] names.
  final bool overPage;

  @override
  State<RootPage> createState() => _RootPageState();
}

class _RootPageState extends State<RootPage> with WordHost {
  static const double _barHeight = 48;
  static const double _maxWidth = 760;

  late final List<RootGroup> _groups = rootGroups(repo, widget.root);

  /// The page is always opened from the tab on screen.
  late final String _tabName = switch (AppNav.of(context).tab.value) {
    AppTab.read => 'Read',
    AppTab.revise => 'Revise',
    AppTab.library => 'Library',
    AppTab.dictionary => 'Dictionary',
    AppTab.settings => 'Settings',
  };

  late Lemma? _guessed = widget.from;

  /// The columns of the rows, and what they were measured for.
  RootColumns? _columns;
  Object? _measuredFor;

  @override
  void initState() {
    super.initState();
    // So that a tapped word is there at once.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) repo.warmUp().ignore(); // a tap tries again
    });
  }

  Future<void> _open(Lemma lemma, BuildContext row) async {
    await toggleWord(
      lemma,
      ready: repo.firstWordIfReady(lemma),
      load: () => repo.firstWord(lemma),
      origin: WordOrigin.rootPage,
      row: row,
    );
    // The panel shows the meaning now, so there is nothing left to guess.
    if (mounted && _guessed?.id == lemma.id && words.lemma?.id == lemma.id) {
      setState(() => _guessed = null);
    }
  }

  RootColumns _columnsFor(BuildContext context, double rowWidth, {required bool wide}) {
    final key = (
      rowWidth,
      wide,
      MediaQuery.textScalerOf(context),
      AppScope.of(context).script.font,
    );
    if (key != _measuredFor) {
      _measuredFor = key;
      _columns = rootColumns(context, _groups, rowWidth: rowWidth, wide: wide);
    }
    return _columns!;
  }

  @override
  Widget build(BuildContext context) => withPanel(
    context,
    main: LayoutBuilder(builder: (context, box) => _column(context, box.maxWidth)),
  );

  Widget _column(BuildContext context, double width) {
    final wide = width >= 600;
    final compact = WindowClass.of(context).isCompact;
    final side = (width - _maxWidth) / 2;
    final gutter = wide ? math.max(48.0, side) : (compact ? 20.0 : 24.0);
    final columns = _columnsFor(context, width - 2 * gutter, wide: wide);
    final backLeft = wide ? math.max(40.0, side - 10) : (compact ? 14.0 : 16.0);
    return UndoBarRegion(
      gutter: gutter,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: MediaQuery.paddingOf(context).top),
          SizedBox(
            height: math.max(_barHeight, scaled(context, 44)),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: EdgeInsets.only(left: backLeft),
                child: widget.overPage ? const BackLink.plain() : BackLink(widget.back ?? _tabName),
              ),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              controller: scroll,
              padding: EdgeInsets.fromLTRB(
                gutter - rootRowOutset,
                0,
                gutter - rootRowOutset,
                compact ? 40 : 48,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: rootRowOutset),
                    child: _Hero(
                      root: widget.root,
                      wide: wide,
                      // Its words' meanings, while one of them is a question.
                      showSummary: widget.from == null,
                      onEdit: closeWord,
                    ),
                  ),
                  for (final group in _groups)
                    RootGroupView(
                      group,
                      wide: wide,
                      columns: columns,
                      selected: selected,
                      hiddenGloss: _guessed,
                      onOpen: _open,
                    ),
                  roomBelow(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The note, the root letters and the figures under them.
class _Hero extends StatelessWidget {
  const _Hero({
    required this.root,
    required this.wide,
    required this.showSummary,
    required this.onEdit,
  });

  static const String _label = 'What this root means to you';

  /// For the room beside wide roots.
  static const String _shortLabel = 'What it means to you';
  static const double _gap = 16;

  final RootInfo root;
  final bool wide;

  /// Whether to say what the root means in the Quran.
  final bool showSummary;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final AppScope(:repo, :store) = AppScope.of(context);
    final c = AppColors.of(context);
    final summary = showSummary ? RootDictionary.of(repo).summaryOf(root) : '';
    final inQuran = summary.isEmpty
        ? null
        : Text(
            'In the Quran: $summary',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppType.meta.on(c.t3),
          );
    return VisibleBuilder(
      listenable: store.changes,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(minHeight: wide ? 172 : 123),
            child: LayoutBuilder(
              builder: (context, box) => Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      heightFactor: 1,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: wide ? 340 : double.infinity),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            LayoutBuilder(
                              builder: (context, box) => Text(
                                textWidth(context, _label, AppType.label) <= box.maxWidth
                                    ? _label
                                    : _shortLabel,
                                semanticsLabel: _label,
                                style: AppType.label.on(c.t3),
                              ),
                            ),
                            const SizedBox(height: 4),
                            RootMeaningNote(
                              text: store.rootNote(root),
                              style: wide ? AppType.rootNote : AppType.rootNoteCompact,
                              arabicSize: wide ? 32 : 24,
                              onSave: (text) => store.setRootNote(root, text),
                              onEdit: onEdit,
                            ),
                            if (wide && inQuran != null) ...[const SizedBox(height: 8), inQuran],
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: _gap),
                  // Wide roots give way to the note and to the line above it,
                  // down to the size most roots have.
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: wide
                          ? 360
                          : (box.maxWidth -
                                    _gap -
                                    textWidth(context, _shortLabel, AppType.label).ceil())
                                .clamp(150, 210),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: _Letters(root, wide: wide),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (!wide && inQuran != null)
            Padding(padding: const EdgeInsets.only(top: 4), child: inQuran),
          SizedBox(height: wide ? 18 : 14),
          const Hairline(),
          _FiguresLine(RootFigures.of(repo, store, root), wide: wide),
        ],
      ),
    );
  }
}

/// The root letters: 60, or 92 when [wide]. The box is trimmed to
/// the height of the mockups' heading.
class _Letters extends StatelessWidget {
  const _Letters(this.root, {required this.wide});

  final RootInfo root;
  final bool wide;

  @override
  Widget build(BuildContext context) => Tuck(
    top: wide ? 8 : -2,
    bottom: wide ? 4 : -1,
    child: ArabicText(root.spaced, size: wide ? 92 : 60),
  );
}

/// "879 uses", "15 words", "4 collected", "Root known".
class _FiguresLine extends StatelessWidget {
  const _FiguresLine(this.figures, {required this.wide});

  final RootFigures figures;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final size = wide ? AppType.barAction.weight(400) : AppType.sys;
    final style = size.copyWith(height: 22 / size.fontSize!).on(c.t2);
    Widget figure(int n, String unit) => Text.rich(
      TextSpan(
        style: style,
        children: [
          TextSpan(text: grouped(n), style: style.weight(600).on(c.t1)),
          TextSpan(text: ' $unit'),
        ],
      ),
    );
    final parts = [
      (figures.uses, figures.uses == 1 ? 'use' : 'uses'),
      (figures.words, figures.words == 1 ? 'word' : 'words'),
      (figures.collected, 'collected'),
    ];
    const markGap = 7.0;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: wide ? 12 : 10),
      child: LayoutBuilder(
        builder: (context, box) {
          var spacing = wide ? 32.0 : 18.0;
          var known = figures.knownLabel;
          double needed() => [
            for (final (n, unit) in parts)
              textWidth(context, grouped(n), style.weight(600)) +
                  textWidth(context, ' $unit', style) +
                  spacing,
            MarkSize.sm.slot + markGap + textWidth(context, known, style),
          ].fold(0, (sum, part) => sum + part);
          // One line if at all possible, so that the page does not move when
          // the root becomes known. With large text it may take two.
          if (needed() > box.maxWidth) spacing = 12;
          if (needed() > box.maxWidth) known = figures.shortKnownLabel;
          return Wrap(
            spacing: spacing,
            children: [
              for (final (n, unit) in parts) figure(n, unit),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SingleFlagMark(
                    WordMark(
                      status: WordStatus.learning,
                      root: figures.known,
                      rootApplicable: true,
                    ),
                    Flag.root,
                  ),
                  const SizedBox(width: markGap),
                  Text(known, style: style, semanticsLabel: figures.knownLabel),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}
