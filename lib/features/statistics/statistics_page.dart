import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';

import '../../core/core.dart';
import '../../l10n/l10n.dart';
import '../../ui/shell/shell.dart';
import '../../ui/theme/theme.dart';
import '../../ui/widgets/widgets.dart';
import '../library/word_host.dart';
import '../revise/card_place.dart';
import '../word/word_controller.dart';
import '../word/word_sections.dart' show SectionLabel;
import 'statistics_charts.dart';
import 'study_figures.dart';

/// Statistics, opened from the revise start screen (revise spec, section 4):
/// five blocks of what the learner knows and how he has been revising, from
/// his own marks. A word on it opens in the sheet or the side pane, as in the
/// Library, with its answers hidden.
class StatisticsPage extends StatefulWidget {
  const StatisticsPage({super.key});

  /// From this width of the column: one narrower column in the middle.
  static const double wideFrom = 600;

  /// From this width: two columns under the first block.
  static const double twoColumnsFrom = 840;

  @override
  State<StatisticsPage> createState() => _StatisticsPageState();
}

class _StatisticsPageState extends State<StatisticsPage> with WordHost {
  static const double _barHeight = 48;

  /// The day chosen in the chart of the last weeks, or null for them all.
  DateTime? _chosen;

  void _open(WordEntry entry, BuildContext row) => toggleWord(
    entry.lemma,
    ready: cardPlaceIfLoaded(repo, store, entry.lemma)?.word,
    load: () async => repo.wordAt(await store.cardLocation(entry)),
    origin: WordOrigin.statistics,
    row: row,
  );

  void _openReader() {
    final nav = AppNav.of(context);
    Navigator.of(context).maybePop();
    nav.go(AppTab.read);
  }

  @override
  Widget build(BuildContext context) => withPanel(
    context,
    main: LayoutBuilder(
      builder: (context, box) => VisibleBuilder(
        listenable: store.changes,
        builder: (context, _) => _column(context, box.maxWidth),
      ),
    ),
  );

  Widget _column(BuildContext context, double width) {
    final (:gutter, :most) = switch (width) {
      >= StatisticsPage.twoColumnsFrom => (gutter: 48.0, most: 880.0),
      >= StatisticsPage.wideFrom => (gutter: 40.0, most: 560.0),
      _ => (gutter: 20.0, most: double.infinity),
    };
    final content = math.min(most, width - 2 * gutter);
    final side = (width - content) / 2;
    final entries = store.entries;
    final state = statisticsState(entries, logEmpty: store.firstReviewDay == null);
    final title = Padding(
      padding: const EdgeInsets.only(top: AppSpace.s4, bottom: AppSpace.s12),
      child: Semantics(
        header: true,
        child: Text(l10n.statistics.title, style: AppType.title.on(AppColors.of(context).t1)),
      ),
    );
    return UndoBarRegion(
      gutter: side,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: MediaQuery.paddingOf(context).top),
          SizedBox(
            height: math.max(_barHeight, scaled(context, 44)),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                // The chevron has 6 of air inside its box.
                padding: EdgeInsets.only(left: math.max(0, side - 6)),
                child: BackLink(l10n.common.revise),
              ),
            ),
          ),
          Expanded(
            child: state == StatisticsState.empty
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: side),
                        child: title,
                      ),
                      Expanded(
                        child: EmptyState(
                          l10n.statistics.statsEmpty,
                          action: l10n.common.openReader,
                          onAction: _openReader,
                        ),
                      ),
                    ],
                  )
                : SingleChildScrollView(
                    controller: scroll,
                    padding: EdgeInsets.fromLTRB(
                      side,
                      0,
                      side,
                      WindowClass.of(context).isCompact ? 40 : 48,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        title,
                        _blocks(
                          context,
                          entries,
                          state,
                          twoColumns: width >= StatisticsPage.twoColumnsFrom,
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

  Widget _blocks(
    BuildContext context,
    List<WordEntry> entries,
    StatisticsState state, {
    required bool twoColumns,
  }) {
    final c = AppColors.of(context);
    final first = state == StatisticsState.firstDays;
    final weeks = LastWeeks.of(
      now: store.now,
      days: store.reviewDays(last: weekDays),
      firstDay: store.firstReviewDay,
    );
    final chosen = switch (_chosen) {
      final DateTime day => weekDays - 1 - calendarDaysBetween(day, weeks.today),
      null => null,
    };
    final look = worthAnotherLook(entries);
    final inQuran = _InQuran(quranShare(entries), columns: twoColumns);
    final Widget lastWeeks = first
        ? Text(l10n.statistics.statsFirst, style: AppType.sys.on(c.t2))
        : _LastWeeksBlock(
            weeks: weeks,
            chosen: chosen != null && chosen >= 0 && chosen < weekDays ? chosen : null,
            onChoose: (day) => setState(() => _chosen = day == null ? null : weeks.dayAt(day)),
          );
    final known = first ? null : _KnownBlock(flagTallies(entries));
    final firm = _FirmBlock(stageCounts(entries));
    final another = look.isEmpty
        ? null
        : _AnotherLookBlock(look, selected: selected, onOpen: _open);
    final end = Text(l10n.statistics.ownMarks, style: AppType.meta.on(c.t3));
    if (!twoColumns) {
      return _Split([inQuran, lastWeeks, ?known, firm, ?another, end]);
    }
    return _Split([
      inQuran,
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: _Split([lastWeeks, ?another])),
          const SizedBox(width: AppSpace.s40),
          Expanded(child: _Split([?known, firm])),
        ],
      ),
      end,
    ]);
  }
}

/// [children] one under the other with a line between each two, 16 above and
/// below it.
class _Split extends StatelessWidget {
  const _Split(this.children);

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (i, child) in children.indexed) ...[
        if (i > 0)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpace.s16),
            child: Hairline(),
          ),
        child,
      ],
    ],
  );
}

/// The label of a block and what is under it.
class _Block extends StatelessWidget {
  const _Block({required this.label, required this.children});

  final String label;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SectionLabel(label),
      const SizedBox(height: AppSpace.s12),
      ...children,
    ],
  );
}

// ------------------------------------------------------------- In the Quran

/// Block 1: the share of the Quran, a large number and its sentences, and the
/// squares beside them or under them.
class _InQuran extends StatelessWidget {
  const _InQuran(this.share, {required this.columns});

  /// Narrower than this, the text has the squares under it.
  static const double _leastText = 150;
  static const double _gap = 24;

  final QuranShare share;

  /// The page has two columns under this block: the text keeps to the left
  /// one, the squares begin the right one.
  final bool columns;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final s = l10n.statistics;
    final anyKnown = share.known > 0;
    final number = s.percentOf(anyKnown ? share.known : share.whole);
    final all = s.shareAll(s.percentOf(share.whole));
    final squares = QuranSquares(known: share.known, whole: share.whole);
    return _Block(
      label: s.inQuran,
      children: [
        LayoutBuilder(
          builder: (context, box) {
            final phone = WindowClass.of(context).isCompact;
            final text = Semantics(
              container: true,
              label: anyKnown ? '${s.shareSpoken(number)}\n$all' : all,
              excludeSemantics: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(number, style: (phone ? AppType.numeralCompact : AppType.numeral).on(c.t1)),
                  const SizedBox(height: AppSpace.s4),
                  if (anyKnown) ...[
                    Text(s.share, style: AppType.body.weight(400).on(c.t2)),
                    const SizedBox(height: AppSpace.s8),
                    Text(all, style: AppType.meta.on(c.t3)),
                  ] else
                    Text(all, style: AppType.body.weight(400).on(c.t2)),
                ],
              ),
            );
            final large = MediaQuery.textScalerOf(context).scale(1) > 1.15;
            final under = box.maxWidth - QuranSquares.side - _gap < _leastText || (phone && large);
            if (under) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  text,
                  const SizedBox(height: AppSpace.s16),
                  squares,
                ],
              );
            }
            final placed = Padding(
              padding: const EdgeInsets.only(top: AppSpace.s6),
              child: squares,
            );
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: text),
                if (columns) ...[
                  const SizedBox(width: AppSpace.s40),
                  Expanded(
                    child: Align(alignment: Alignment.topLeft, child: placed),
                  ),
                ] else ...[
                  const SizedBox(width: _gap),
                  placed,
                ],
              ],
            );
          },
        ),
      ],
    );
  }
}

// ------------------------------------------------------------ Last 4 weeks

/// Block 2: on how many days, how many reviews, a bar for each day.
class _LastWeeksBlock extends StatelessWidget {
  const _LastWeeksBlock({required this.weeks, required this.chosen, required this.onChoose});

  final LastWeeks weeks;
  final int? chosen;
  final ValueChanged<int?> onChoose;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final s = l10n.statistics;
    // Never counted, or nothing in the last four weeks: a learner back after a
    // break sees when the days start again, not a chart of nothing.
    if (!weeks.counting || weeks.total == 0) {
      return _Block(
        label: s.lastWeeks,
        children: [Text(s.countsFromNext, style: AppType.sys.on(c.t2))],
      );
    }
    final chosen = this.chosen;
    final since = weeks.countedSince;
    return _Block(
      label: s.lastWeeks,
      children: [
        Semantics(
          container: true,
          label: s.lastWeeksSpoken(weeks.days, weeks.total),
          excludeSemantics: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(s.revisedOn(weeks.days), style: AppType.body.on(c.t1)),
              Text(
                chosen == null
                    ? l10n.common.reviews(weeks.total).text
                    : s.dayReviews(weeks.dayAt(chosen), weeks.reviews[chosen]),
                style: AppType.meta.on(c.t2),
              ),
              const SizedBox(height: AppSpace.s12),
              DayBars(weeks: weeks, chosen: chosen, onChoose: onChoose),
            ],
          ),
        ),
        if (since != null) ...[
          const SizedBox(height: AppSpace.s4),
          Text(s.countedSince(since), style: AppType.meta.on(c.t3)),
        ],
        if (weeks.showsLaterDay) ...[
          const SizedBox(height: AppSpace.s12),
          Text(s.laterDay(weeks.laterKnown, weeks.later), style: AppType.sys.on(c.t2)),
        ],
      ],
    );
  }
}

// ------------------------------------------------------------ What you know

/// Block 3: root, family and meaning, how many known of how many.
class _KnownBlock extends StatelessWidget {
  const _KnownBlock(this.tallies);

  final List<FlagTally> tallies;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return _Block(
      label: l10n.word.whatYouKnow,
      children: [
        for (final (i, (:flag, :known, :of)) in tallies.indexed)
          Semantics(
            container: true,
            label: l10n.statistics.knownSpoken(flag, known, of),
            excludeSemantics: true,
            child: _LineRow(
              lead: Padding(
                padding: const EdgeInsets.only(right: AppSpace.s8),
                child: SingleFlagMark(FlagMark.allKnown, flag),
              ),
              name: Text(l10n.common.flag(flag), style: AppType.body.on(c.t1)),
              count: l10n.common.ofTotal(known, of).text,
              line: GrowLine(
                share: known / of,
                color: switch (flag) {
                  Flag.root => c.root,
                  Flag.family => c.family,
                  Flag.meaning => c.meaning,
                },
                index: i,
                height: 4,
              ),
            ),
          ),
      ],
    );
  }
}

/// A row of blocks 3 and 4: a name, a count at the right, a line under them;
/// at least 44 high.
class _LineRow extends StatelessWidget {
  const _LineRow({this.lead, required this.name, required this.count, required this.line});

  final Widget? lead;
  final Widget name;
  final String count;
  final Widget line;

  @override
  Widget build(BuildContext context) {
    final lead = this.lead;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppSpace.minTarget),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.s4),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                ?lead,
                Expanded(child: name),
                const SizedBox(width: AppSpace.s12),
                Text(count, style: AppType.sys.on(AppColors.of(context).t2)),
              ],
            ),
            const SizedBox(height: AppSpace.s6),
            line,
          ],
        ),
      ),
    );
  }
}

// --------------------------------------------------- How firm your words are

/// Block 4: how many words are in each stage.
class _FirmBlock extends StatelessWidget {
  const _FirmBlock(this.counts);

  final Map<WordStage, int> counts;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final largest = counts.values.fold(0, math.max);
    return _Block(
      label: l10n.statistics.howFirm,
      children: [
        for (final (i, MapEntry(key: stage, value: count)) in counts.entries.indexed)
          Semantics(
            container: true,
            label: l10n.statistics.stageSpoken(stage, count),
            excludeSemantics: true,
            child: _LineRow(
              name: Wrap(
                spacing: AppSpace.s8,
                crossAxisAlignment: WrapCrossAlignment.end,
                children: [
                  Text(l10n.common.stage(stage), style: AppType.body.on(c.t1)),
                  Text(l10n.statistics.stageNote(stage), style: AppType.meta.on(c.t3)),
                ],
              ),
              count: l10n.common.number(count),
              line: GrowLine(
                share: largest == 0 ? 0 : count / largest,
                color: c.t2,
                index: i,
                height: 4,
              ),
            ),
          ),
      ],
    );
  }
}

// ------------------------------------------------------- Worth another look

/// Block 5: words that were often not all known. The rows give no answer
/// away: the word opens with its answers hidden.
class _AnotherLookBlock extends StatelessWidget {
  const _AnotherLookBlock(this.entries, {required this.selected, required this.onOpen});

  final List<WordEntry> entries;
  final ValueListenable<int?> selected;
  final void Function(WordEntry entry, BuildContext row) onOpen;

  @override
  Widget build(BuildContext context) => _Block(
    label: l10n.statistics.anotherLook,
    children: [
      for (final (i, entry) in entries.indexed)
        _LookRow(
          entry,
          key: ValueKey(entry.lemma.id),
          selected: selected,
          line: i < entries.length - 1,
          onTap: (row) => onOpen(entry, row),
        ),
    ],
  );
}

class _LookRow extends StatelessWidget {
  const _LookRow(
    this.entry, {
    super.key,
    required this.selected,
    required this.line,
    required this.onTap,
  });

  static const double _height = 64;
  static const double _outset = 12;

  final WordEntry entry;
  final ValueListenable<int?> selected;

  /// Whether a line ends the row, while it is not selected.
  final bool line;
  final ValueChanged<BuildContext> onTap;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final height = scaled(context, _height);
    final extra = (height - _height) / 2;
    final Sched(:lapses, :reviews) = entry.sched;
    return ValueListenableBuilder(
      valueListenable: selected,
      builder: (context, id, _) {
        final chosen = id == entry.lemma.id;
        return Tappable(
          onTap: () => onTap(context),
          selected: chosen,
          outset: const EdgeInsets.symmetric(horizontal: _outset),
          focusOffset: -2,
          child: SizedBox(
            height: height,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.statistics.notAll(lapses, reviews),
                        style: AppType.meta.on(c.t2),
                      ),
                    ),
                    const SizedBox(width: AppSpace.s16),
                    LemmaColumn(
                      entry.lemma,
                      size: 26,
                      baseline: 31 + extra,
                      markTop: 50 + extra,
                      mark: AppScope.of(context).store.markOf(entry.lemma),
                    ),
                  ],
                ),
                if (line && !chosen)
                  const Positioned(left: 0, right: 0, bottom: 0, child: Hairline()),
              ],
            ),
          ),
        );
      },
    );
  }
}
