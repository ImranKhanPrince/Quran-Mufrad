import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';

import '../../core/core.dart';
import '../../l10n/l10n.dart';
import '../../ui/shell/shell.dart';
import '../../ui/theme/theme.dart';
import '../../ui/widgets/widgets.dart';
import '../word/know_rows.dart' show textWidth;
import 'root_figures.dart';
import 'word_host.dart';

/// How far the rows of a root page reach past the text on both sides. The
/// page's gutter leaves this out, so that a selected row and the 44 wide slot
/// have room.
const double rootRowOutset = 12;

/// The least width of the two right columns of a root page. They are the same
/// in all its rows, so that the counts stand under each other.
typedef RootColumns = ({double count, double lemma});

/// The columns of the page in the mockups, or as narrow as its words allow if
/// otherwise a meaning or what stands under it would be cut short. [rowWidth]
/// is that of the page's text, group headings included.
RootColumns rootColumns(
  BuildContext context,
  List<RootGroup> groups, {
  required double rowWidth,
  required bool wide,
}) {
  final AppScope(:repo, :script) = AppScope.of(context);
  final RootColumns roomy = (count: scaled(context, wide ? 60 : 44), lemma: wide ? 124 : 104);
  final room =
      rowWidth -
      (wide ? RootGroupView._headingWidth + RootGroupView._headingGap : 0) -
      _RootWordRow._slot -
      2 * _RootWordRow._gap;
  var widestCount = 0.0;
  var widestLemma = MarkSize.sm.width;
  var fits = true;
  for (final lemma in groups.expand((group) => group.lemmas)) {
    final count = textWidth(context, _countOf(lemma), AppType.sys).ceilToDouble();
    final word = script.spell(lemma.text).width(_RootWordRow._arabic).ceilToDouble();
    final text = math.max(
      textWidth(context, lemma.gloss.trim(), AppType.rowTitle),
      textWidth(context, _kindOf(repo, lemma), AppType.meta),
    );
    fits &= text <= room - math.max(roomy.count, count) - math.max(roomy.lemma, word);
    widestCount = math.max(widestCount, count);
    widestLemma = math.max(widestLemma, word);
  }
  if (fits) return roomy;
  return (count: math.min(roomy.count, widestCount), lemma: math.min(roomy.lemma, widestLemma + 4));
}

/// "879×"
String _countOf(Lemma lemma) => l10n.common.times(lemma.count);

/// "verb · also under family IV"
String _kindOf(QuranRepo repo, Lemma lemma) {
  final twin = lemmaTwinNote(repo, lemma);
  return [lemmaKindLabel(lemma), if (twin.isNotEmpty) twin].join(' · ');
}

/// One verb family with its words: the heading above its rows, or beside them
/// when [wide] (design spec 9.2).
class RootGroupView extends StatelessWidget {
  const RootGroupView(
    this.group, {
    super.key,
    required this.wide,
    required this.columns,
    required this.selected,
    required this.hiddenGloss,
    required this.onOpen,
  });

  static const double _headingWidth = 172;
  static const double _headingGap = 28;

  final RootGroup group;
  final bool wide;
  final RootColumns columns;

  /// [Lemma.id] of the selected row.
  final ValueListenable<int?> selected;

  /// The word whose gloss is still being guessed.
  final Lemma? hiddenGloss;

  /// Called with the tapped word and its row's context.
  final void Function(Lemma lemma, BuildContext row) onOpen;

  @override
  Widget build(BuildContext context) {
    final rows = Column(
      children: [
        for (final (i, lemma) in group.lemmas.indexed)
          _RootWordRow(
            lemma,
            key: ValueKey(lemma.id),
            columns: columns,
            // Beside its heading the first row has the group's own line.
            line: !wide || i > 0,
            selected: selected,
            hideGloss: lemma.id == hiddenGloss?.id,
            onTap: (row) => onOpen(lemma, row),
          ),
      ],
    );
    const inset = EdgeInsets.symmetric(horizontal: rootRowOutset);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: inset,
          child: Hairline(color: AppColors.of(context).border),
        ),
        if (wide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(width: rootRowOutset),
              SizedBox(width: _headingWidth, child: _WideHeading(group)),
              const SizedBox(width: _headingGap - rootRowOutset),
              Expanded(child: rows),
            ],
          )
        else ...[
          Padding(padding: inset, child: _Heading(group)),
          rows,
        ],
      ],
    );
  }
}

/// Numeral, or a name in words, and pattern on one baseline.
class _Title extends StatelessWidget {
  const _Title(this.group, {required this.wide});

  final RootGroup group;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final family = group.family;
    final TextStyle style;
    if (family != null && !family.isOutside) {
      style = wide ? AppType.numeral : AppType.numeralCompact;
    } else if (family != null) {
      // "Outside the ten families" takes two lines beside its pattern where
      // the heading is narrow.
      style = AppType.numeralWords.copyWith(height: 28 / AppType.numeralWords.fontSize!);
    } else {
      style = wide
          ? AppType.numeralWords
          : AppType.numeralWords.copyWith(height: 34 / AppType.numeralWords.fontSize!);
    }
    return Semantics(
      header: true,
      label: family?.title,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Flexible(
            child: ExcludeSemantics(
              excluding: family != null,
              child: Text(group.title, style: style),
            ),
          ),
          if (family != null) ...[
            const SizedBox(width: 12),
            ArabicWord(family.perfect, size: 23, color: AppColors.of(context).t2),
          ],
        ],
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.group);

  final RootGroup group;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 7),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(child: _Title(group, wide: false)),
              const SizedBox(width: 12),
              Text(l10n.common.uses(group.uses).text, style: AppType.meta.on(c.t3)),
            ],
          ),
          Text(group.explanation, style: AppType.sys.on(c.t2)),
        ],
      ),
    );
  }
}

class _WideHeading extends StatelessWidget {
  const _WideHeading(this.group);

  final RootGroup group;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 13, bottom: 15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Title(group, wide: true),
          Text(group.explanation, style: AppType.sys.on(c.t2)),
          const SizedBox(height: 2),
          Text(l10n.common.uses(group.uses).text, style: AppType.meta.on(c.t3)),
        ],
      ),
    );
  }
}

/// One dictionary word of the root, 68 high (design spec 7.9).
class _RootWordRow extends StatelessWidget {
  const _RootWordRow(
    this.lemma, {
    super.key,
    required this.columns,
    required this.line,
    required this.selected,
    required this.hideGloss,
    required this.onTap,
  });

  static const double _height = 68;
  static const double _arabic = 24;

  /// The slot of the plus and the space after it.
  static const double _slot = 32 + 8;

  /// On both sides of the count.
  static const double _gap = 8;

  final Lemma lemma;
  final RootColumns columns;

  /// Whether the row has a divider at its top.
  final bool line;
  final ValueListenable<int?> selected;
  final bool hideGloss;
  final ValueChanged<BuildContext> onTap;

  void _collect(BuildContext context) {
    final AppScope(:store, :script) = AppScope.of(context);
    final before = store.entryOf(lemma);
    store.collect(lemma);
    UndoBar.tell(
      context,
      () => l10n.common.collectedNow,
      word: script.spell(lemma.text),
      onUndo: () => store.restore(lemma, before),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([selected, AppScope.of(context).store.watch(lemma)]),
    builder: _build,
  );

  Widget _build(BuildContext context, Widget? _) {
    final c = AppColors.of(context);
    final mark = AppScope.of(context).store.markOf(lemma);
    final selected = this.selected.value == lemma.id;
    final height = scaled(context, _height);
    final extra = (height - _height) / 2;
    final color = mark.collected ? c.t1 : c.t2;
    final kind = _kindOf(AppScope.of(context).repo, lemma);
    final gloss = hideGloss ? '· · ·' : lemma.gloss.trim();

    final content = Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(width: _slot),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  gloss.isEmpty ? kind : gloss,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  semanticsLabel: hideGloss ? l10n.reader.meaningHidden : null,
                  style: AppType.rowTitle.on(color),
                ),
                if (gloss.isNotEmpty)
                  Text(
                    kind,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.meta.on(c.t3),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(width: _gap),
        ConstrainedBox(
          constraints: BoxConstraints(minWidth: columns.count),
          child: Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Align(
              alignment: Alignment.centerRight,
              widthFactor: 1,
              child: Text(_countOf(lemma), style: AppType.sys.on(c.t3)),
            ),
          ),
        ),
        const SizedBox(width: _gap),
        ConstrainedBox(
          constraints: BoxConstraints(minWidth: columns.lemma),
          child: LemmaColumn(
            lemma,
            size: _arabic,
            baseline: 33 + extra,
            markTop: 52 + extra,
            // The hollow mark of a familiar root is left out: the page says
            // "Root known" at its top.
            mark: mark.collected ? mark : WordMark.empty,
            color: color,
          ),
        ),
      ],
    );

    return SizedBox(
      height: height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Tappable(
            onTap: () => onTap(context),
            selected: selected,
            focusOffset: -2,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: rootRowOutset),
                  child: content,
                ),
                if (line && !selected)
                  const Positioned(
                    left: rootRowOutset,
                    right: rootRowOutset,
                    top: 0,
                    child: Hairline(),
                  ),
              ],
            ),
          ),
          // 44 square, its icon 10 from where the text begins.
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: AppSpace.minTarget,
            child: mark.collected
                ? IgnorePointer(
                    child: Center(child: AppIcon(AppIcons.check, color: c.t3)),
                  )
                : Center(
                    child: Tappable.builder(
                      onTap: () => _collect(context),
                      focusOffset: -2,
                      semanticLabel: l10n.reader.collectWord(lemma.text),
                      builder: (context, state) => SizedBox.square(
                        dimension: AppSpace.minTarget,
                        child: Center(
                          child: AppIcon(AppIcons.plus, color: state.active ? c.t1 : c.t3),
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
