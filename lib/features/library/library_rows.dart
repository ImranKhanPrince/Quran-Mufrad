import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';

import '../../core/core.dart';
import '../../l10n/l10n.dart';
import '../../ui/shell/shell.dart';
import '../../ui/theme/theme.dart';
import '../../ui/widgets/widgets.dart';
import 'library_filter.dart';
import 'word_host.dart';

/// Height of every Library row at normal text size, its divider included.
const double libraryRowHeight = 72;

/// How far a selected row reaches past the text on both sides.
const double rowOutset = 12;

/// One collected word (design spec 7.8). [columns] gives the root letters
/// their own column, as on the desktop.
class WordRow extends StatelessWidget {
  const WordRow(
    this.entry, {
    super.key,
    required this.selected,
    required this.columns,
    required this.onTap,
  });

  final WordEntry entry;

  /// [Lemma.id] of the selected row.
  final ValueListenable<int?> selected;
  final bool columns;

  /// Called with the row's own context.
  final ValueChanged<BuildContext> onTap;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: selected,
    builder: (context, selected, child) => _RowFrame(
      selected: selected == entry.lemma.id,
      wideLine: columns,
      onTap: () => onTap(context),
      child: child!,
    ),
    child: columns ? _InColumns(entry) : _Stacked(entry),
  );
}

/// The touch area and the divider of a row. With [wideLine] the divider is as
/// wide as the selection.
class _RowFrame extends StatelessWidget {
  const _RowFrame({
    required this.selected,
    required this.wideLine,
    required this.onTap,
    required this.child,
  });

  final bool selected;
  final bool wideLine;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Tappable(
    onTap: onTap,
    selected: selected,
    focusOffset: -2,
    child: Stack(
      fit: StackFit.expand,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: rowOutset),
          child: child,
        ),
        if (!selected)
          Positioned(
            left: wideLine ? 0 : rowOutset,
            right: wideLine ? 0 : rowOutset,
            bottom: 0,
            child: const Hairline(),
          ),
      ],
    ),
  );
}

/// The word itself, at the same place in a row of any height.
class _EntryLemma extends StatelessWidget {
  const _EntryLemma(this.entry);

  final WordEntry entry;

  @override
  Widget build(BuildContext context) {
    final extra = (scaled(context, libraryRowHeight) - libraryRowHeight) / 2;
    return LemmaColumn(
      entry.lemma,
      size: 26,
      baseline: 37 + extra,
      markTop: 58 + extra,
      mark: AppScope.of(context).store.markOf(entry.lemma),
    );
  }
}

class _Stacked extends StatelessWidget {
  const _Stacked(this.entry);

  final WordEntry entry;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final repo = AppScope.of(context).repo;
    final root = repo.rootOf(entry.lemma);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: scaled(context, 9),
                child: _OneLine(entry.lemma.gloss.trim(), style: AppType.rowTitle),
              ),
              Positioned(
                left: 0,
                right: 0,
                // The letters' box begins above the text they share a line with.
                top: scaled(context, 40 + 13.5) - ArabicText.baselineOf(17),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    if (root != null) ...[
                      ArabicText(root.spaced, size: 17, color: c.t2),
                      const SizedBox(width: 8),
                    ] else
                      // Keeps the line where it is in the other rows.
                      const ExcludeSemantics(child: ArabicText('\u200B', size: 17)),
                    Expanded(
                      child: _OneLine(
                        describeEntry(entry, repo: repo),
                        style: AppType.meta.on(c.t3),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 16),
        _EntryLemma(entry),
      ],
    );
  }
}

class _InColumns extends StatelessWidget {
  const _InColumns(this.entry);

  final WordEntry entry;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final repo = AppScope.of(context).repo;
    final root = repo.rootOf(entry.lemma);
    final extra = (scaled(context, libraryRowHeight) - libraryRowHeight) / 2;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: _TwoLines(
            title: _OneLine(entry.lemma.gloss.trim(), style: AppType.rowTitle),
            line: _OneLine(describeEntry(entry, repo: repo), style: AppType.meta.on(c.t3)),
          ),
        ),
        const SizedBox(width: 16),
        SizedBox(
          width: 72,
          child: Transform.translate(
            offset: Offset(0, 47 + extra - ArabicText.baselineOf(21)),
            child: OverflowBox(
              maxWidth: double.infinity,
              alignment: Alignment.topRight,
              child: root == null ? null : ArabicText(root.spaced, size: 21, color: c.t2),
            ),
          ),
        ),
        const SizedBox(width: 16),
        ConstrainedBox(constraints: const BoxConstraints(minWidth: 132), child: _EntryLemma(entry)),
      ],
    );
  }
}

/// One root with collected words (design spec 7.8).
class RootRow extends StatelessWidget {
  const RootRow(this.item, {super.key, required this.wideLine, required this.onTap});

  final CollectedRoot item;
  final bool wideLine;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final root = item.root;
    final note = AppScope.of(context).store.rootNote(root);
    return _RowFrame(
      selected: false,
      wideLine: wideLine,
      onTap: onTap,
      child: Row(
        children: [
          Expanded(
            child: _TwoLines(
              title: note.isEmpty
                  ? _OneLine(l10n.common.addRootMeaning, style: _hintStyle.on(c.t3))
                  : Text.rich(
                      mixedSpan(
                        context,
                        note.replaceAll('\n', ' '),
                        AppType.rowTitle,
                        arabicSize: 20,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
              line: _OneLine(
                l10n.library.collectedOfRoot(item.words.length, root.lemmaIds.length),
                style: AppType.meta.on(c.t3),
              ),
            ),
          ),
          const SizedBox(width: 16),
          ArabicText(root.spaced, size: 26),
        ],
      ),
    );
  }
}

/// For a root without a note: 18 high. In Bangla the style keeps its own line,
/// whose signs an ellipsis would cut in a lower one.
TextStyle get _hintStyle =>
    appLanguage.value == AppLanguage.bn ? AppType.sys : AppType.sys.copyWith(height: 18 / 14);

/// Two lines of text, centred in the row without its divider.
class _TwoLines extends StatelessWidget {
  const _TwoLines({required this.title, required this.line});

  final Widget title;
  final Widget line;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 1),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [title, line],
    ),
  );
}

class _OneLine extends StatelessWidget {
  const _OneLine(this.text, {required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) =>
      Text(text, style: style, maxLines: 1, overflow: TextOverflow.ellipsis);
}
