import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../../core/core.dart';
import '../../l10n/l10n.dart';
import '../../ui/shell/shell.dart';
import '../../ui/theme/theme.dart';
import '../../ui/widgets/widgets.dart';
import 'extent_table.dart';
import 'list_parts.dart';
import 'occurrence_rows.dart';

/// Every place in the Quran where one dictionary word occurs, by surah
/// (design spec 16.3).
class OccurrencesPage extends StatefulWidget {
  const OccurrencesPage({super.key, required this.lemma});

  final Lemma lemma;

  @override
  State<OccurrencesPage> createState() => _OccurrencesPageState();
}

class _OccurrencesPageState extends State<OccurrencesPage> {
  List<WordLoc> _places = const [];
  late ExtentTable<OccurrenceRow> _table;
  bool _asked = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _arrange();
    if (_asked) return;
    _asked = true;
    _load();
  }

  Future<void> _load() async {
    final places = await AppScope.of(context).repo.occurrences(widget.lemma);
    if (!mounted) return;
    setState(() {
      _places = places;
      _arrange();
    });
  }

  void _arrange() => _table = occurrenceTable(
    _places,
    surahHeight: scaled(context, listHeadingHeight),
    placeHeight: scaled(context, placeRowHeight),
  );

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final repo = AppScope.of(context).repo;
    return SafeArea(
      bottom: false,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final side = sidePaddingFor(constraints.maxWidth);
          final gutter = EdgeInsets.symmetric(horizontal: side);
          return UndoBarRegion(
            gutter: side,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // The chevron has 6 of air inside its box.
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: side - 6),
                  child: SizedBox(
                    height: scaled(context, 48),
                    child: const Align(alignment: Alignment.centerLeft, child: BackLink.plain()),
                  ),
                ),
                Expanded(
                  child: Builder(
                    builder: (context) => CustomScrollView(
                      slivers: [
                        SliverPadding(
                          padding: gutter,
                          sliver: SliverToBoxAdapter(
                            child: _Header(widget.lemma, compact: constraints.maxWidth < 600),
                          ),
                        ),
                        SliverPadding(
                          padding: gutter.copyWith(bottom: MediaQuery.paddingOf(context).bottom),
                          sliver: SliverVariedExtentList(
                            itemExtentBuilder: _table.extentBuilder,
                            delegate: ExtentTableDelegate(
                              _table,
                              (context, index) => switch (_table.rows[index]) {
                                SurahRow(:final surah, :final count) => ListHeading(
                                  text: TextSpan(
                                    text: repo.meta(surah).name,
                                    style: AppType.body.on(c.t1),
                                    children: [
                                      TextSpan(
                                        text: ' · ${l10n.common.number(count)}',
                                        style: AppType.meta.on(c.t3),
                                      ),
                                    ],
                                  ),
                                  arabic: ArabicText(
                                    repo.meta(surah).nameAr,
                                    size: 21,
                                    color: c.t2,
                                  ),
                                ),
                                PlaceRow(:final loc) => _Place(
                                  loc,
                                  family: otherFamilyAt(widget.lemma, loc),
                                  key: ValueKey(loc.packed),
                                  width: constraints.maxWidth - side * 2,
                                  compact: constraints.maxWidth < 600,
                                ),
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// The dictionary word with its mark, and what is known about it.
class _Header extends StatelessWidget {
  const _Header(this.lemma, {required this.compact});

  final Lemma lemma;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final root = AppScope.of(context).repo.rootOf(lemma);
    final below = compact ? AppSpace.s12 : AppSpace.s16;
    final others = lemmaOtherFamilies(lemma);
    return Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(bottom: below),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(lemma.gloss.trim(), style: AppType.rowTitle.on(c.t1)),
                    ),
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: AppSpace.s10,
                      children: [
                        Text(lemmaFacts(lemma), style: AppType.meta.on(c.t2)),
                        if (root != null) _RootLetters(root),
                      ],
                    ),
                    Text(l10n.dictionary.placesInQuran(lemma.count), style: AppType.meta.on(c.t3)),
                    if (others.isNotEmpty) Text(others, style: AppType.meta.on(c.t3)),
                  ],
                ),
              ),
            ),
            const SizedBox(width: AppSpace.s16),
            ConstrainedBox(
              // Leaves the left side a third.
              constraints: BoxConstraints(maxWidth: math.min(340, MediaQuery.widthOf(context) / 2)),
              child: Column(
                // The word ends where the words in the list below it end.
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: ArabicWord(lemma.text, size: compact ? 36 : 44),
                  ),
                  const SizedBox(height: AppSpace.s8),
                  LemmaMark(lemma, size: compact ? MarkSize.sm : MarkSize.lg),
                  SizedBox(height: below),
                ],
              ),
            ),
          ],
        ),
        Hairline(color: c.border),
      ],
    );
  }
}

/// The root of the word; opens its page.
class _RootLetters extends StatelessWidget {
  const _RootLetters(this.root);

  final RootInfo root;

  @override
  Widget build(BuildContext context) {
    const size = 17.0;
    final height = scaled(context, 24);
    return Tappable(
      onTap: () => AppNav.of(context).openRoot(root),
      semanticLabel: l10n.dictionary.openRootPage(root.spaced),
      outset: const EdgeInsets.symmetric(horizontal: AppSpace.s6),
      child: SizedBox(
        height: height,
        child: Baseline(
          // On the baseline of the Latin text beside it.
          baseline: height / 2 + scaled(context, 4.5),
          baselineType: TextBaseline.alphabetic,
          child: ArabicText(root.spaced, size: size, color: AppColors.of(context).t2),
        ),
      ),
    );
  }
}

/// One place: the words around it in one line, the word itself in full ink;
/// then its reference and its gloss there, and in a wide list the translation
/// of the ayah. It shows its reference at once, and the rest as soon as its
/// surah is in memory.
class _Place extends StatefulWidget {
  const _Place(this.loc, {super.key, this.family = '', required this.width, required this.compact});

  final WordLoc loc;

  /// See [otherFamilyAt].
  final String family;

  /// Width of the row.
  final double width;
  final bool compact;

  @override
  State<_Place> createState() => _PlaceState();
}

class _PlaceState extends State<_Place> with FollowsDataLanguage {
  static const double _arabicSize = 26;

  Ayah? _ayah;
  bool _asked = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_asked) return;
    _asked = true;
    _ayah = AppScope.of(context).repo.surahIfLoaded(widget.loc.surah)?.ayah(widget.loc.ayah);
    if (_ayah == null) _request();
  }

  /// The translation and the gloss come with the ayah, so it is read again. A
  /// row that still waits for it gets it in the new language by itself.
  @override
  void onDataLanguage() {
    if (_ayah == null) return;
    final repo = AppScope.of(context).repo;
    final ready = repo.surahIfLoaded(widget.loc.surah)?.ayah(widget.loc.ayah);
    if (ready != null) {
      setState(() => _ayah = ready);
    } else {
      // What is there stays until the other has been read.
      _request();
    }
  }

  /// Asks for the ayah, but not while the list flies past: a fling through the
  /// places of a common word would read half the Quran.
  void _request() {
    if (!mounted) return;
    if (Scrollable.recommendDeferredLoadingForContext(context)) {
      SchedulerBinding.instance.scheduleFrameCallback((_) => _request());
    } else {
      _load(AppScope.of(context).repo);
    }
  }

  Future<void> _load(QuranRepo repo) async {
    final ayah = await repo.ayahAt(widget.loc);
    if (mounted) setState(() => _ayah = ayah);
  }

  /// The words around this one in one line, at most [maxWidth] wide, and how
  /// wide they are.
  ({TextSpan line, StrutStyle? strut, double width}) _phrase(Ayah ayah, double maxWidth) {
    final c = AppColors.of(context);
    final script = AppScope.of(context).script;
    final at = widget.loc.word - 1;
    final painter = TextPainter(textDirection: TextDirection.rtl);
    final texts = <int, QuranText>{};
    QuranText text(int index) => texts[index] ??= script.plainTextOf(ayah.words[index]);
    final style = text(at).style(_arabicSize, c.t3);
    final (:from, :to) = wordsAround(
      at,
      ayah.words.length,
      maxWidth: maxWidth,
      widthOf: (index) {
        painter
          ..text = TextSpan(
            style: style,
            children: [
              text(index).span(_arabicSize),
              const TextSpan(text: '\u00A0'),
            ],
          )
          ..layout();
        return painter.width;
      },
    );
    final line = TextSpan(
      style: style,
      children: [
        for (var i = from; i <= to; i++) ...[
          if (i > from) const TextSpan(text: ' '),
          text(i).span(_arabicSize, i == at ? c.t1 : c.t3),
        ],
      ],
    );
    painter
      ..text = line
      ..layout();
    final width = painter.width;
    painter.dispose();
    return (line: line, strut: text(at).strut(_arabicSize), width: width);
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final loc = widget.loc;
    final compact = widget.compact;
    final ayah = _ayah;
    final height = scaled(context, placeRowHeight);
    // Larger text needs its room mostly in the English line.
    final baseline = 38 + (height - placeRowHeight) / 3;

    final phrase = ayah == null
        ? null
        : _phrase(ayah, compact ? widget.width : widget.width * 0.62);
    final reference = Text.rich(
      TextSpan(
        text: loc.ayahLabel,
        style: AppType.meta.weight(500).on(c.t3),
        children: [
          if (ayah != null)
            TextSpan(
              text: '\u2002${ayah.words[loc.word - 1].gloss.trim()}',
              style: AppType.rowTitle.on(c.t1),
            ),
          if (widget.family.isNotEmpty) TextSpan(text: '\u2002${widget.family}'),
        ],
      ),
      // The same height with and without the gloss.
      strutStyle: StrutStyle.fromTextStyle(AppType.rowTitle, forceStrutHeight: true),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
    Widget line(Widget text, {required double baseline, double right = 0}) => Positioned(
      left: 0,
      right: right,
      top: 0,
      child: Baseline(
        baseline: baseline,
        baselineType: TextBaseline.alphabetic,
        child: Align(alignment: Alignment.topLeft, heightFactor: 1, child: text),
      ),
    );

    return ListRowFrame(
      onTap: () => AppNav.of(context).openInReader(loc),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          if (compact)
            line(reference, baseline: scaled(context, 73))
          else ...[
            line(reference, baseline: baseline, right: (phrase?.width ?? 0) + AppSpace.s24),
            if (ayah != null)
              line(
                Text(
                  ayah.translation,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.meta.on(c.t2),
                ),
                baseline: scaled(context, 74),
              ),
          ],
          if (phrase != null)
            Positioned(
              right: 0,
              top: baseline - ArabicText.baselineOf(_arabicSize),
              child: Text.rich(
                phrase.line,
                strutStyle: phrase.strut,
                textDirection: TextDirection.rtl,
                textScaler: TextScaler.noScaling,
                softWrap: false,
                maxLines: 1,
                overflow: TextOverflow.visible,
              ),
            ),
        ],
      ),
    );
  }
}
