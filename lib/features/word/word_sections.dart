import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/core.dart';
import '../../l10n/l10n.dart';
import '../../ui/shell/shell.dart';
import '../../ui/theme/theme.dart';
import '../../ui/widgets/widgets.dart';
import 'know_rows.dart' show textWidth;
import 'panel_metrics.dart';
import 'pictures_on_hold.dart';
import 'swap.dart';
import 'tuck.dart';
import 'word_forms.dart';

/// Label of a section, or of a row that is still locked.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) =>
      Semantics(header: true, child: Text(text, style: AppType.label.on(AppColors.of(context).t3)));
}

/// A part of the panel with its line on top.
class _Section extends StatelessWidget {
  const _Section({this.top, this.bottom, required this.child});

  final double? top;
  final double? bottom;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final metrics = PanelMetrics.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Hairline(),
        Padding(
          padding: EdgeInsets.only(
            top: top ?? metrics.sectionTop,
            bottom: bottom ?? metrics.sectionBottom,
          ),
          child: child,
        ),
      ],
    );
  }
}

/// One line with a label or sentence on the left and a link or remark on the
/// right.
class _LineRow extends StatelessWidget {
  const _LineRow({required this.height, required this.left, required this.right});

  final double height;
  final Widget left;
  final Widget right;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Hairline(),
      ConstrainedBox(
        // The line is part of the row's height.
        constraints: BoxConstraints(minHeight: scaled(context, height) - 1),
        child: Row(
          children: [
            Expanded(child: left),
            const SizedBox(width: 12),
            right,
          ],
        ),
      ),
    ],
  );
}

/// "Dictionary word" and "Forms in the Quran" while they would give an
/// answer away.
class LockedSection extends StatelessWidget {
  const LockedSection(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: _LineRow(
      height: 48,
      left: SectionLabel(label),
      right: Text(l10n.word.afterRootAndFamily, style: AppType.meta.on(AppColors.of(context).t3)),
    ),
  );
}

/// "Grammar" while the user is guessing: closed, but free to open.
class ClosedGrammar extends StatelessWidget {
  const ClosedGrammar({super.key, required this.onShow});

  final VoidCallback onShow;

  @override
  Widget build(BuildContext context) => _LineRow(
    height: 48,
    left: SectionLabel(l10n.word.grammar),
    right: TextLink(l10n.common.show, semanticLabel: l10n.word.showGrammar, onTap: onShow),
  );
}

/// "Already know this word?" for a word that is not collected.
class AlreadyKnown extends StatelessWidget {
  const AlreadyKnown({super.key, required this.onRemember});

  final VoidCallback onRemember;

  @override
  Widget build(BuildContext context) => _LineRow(
    height: 52,
    left: Text(
      l10n.word.alreadyKnown,
      style: AppType.action.weight(400).on(AppColors.of(context).t2),
    ),
    right: TextLink(l10n.common.markRemembered, onTap: onRemember),
  );
}

/// "The marks", for the first few words.
class MarksSection extends StatelessWidget {
  const MarksSection({super.key});

  @override
  Widget build(BuildContext context) => const _Section(child: MarksKey());
}

/// The gloss of a word without a dictionary form, which has nothing to guess.
class PlainGloss extends StatelessWidget {
  const PlainGloss(this.gloss, {super.key});

  final String gloss;

  @override
  Widget build(BuildContext context) => _Section(
    child: PicturesOnHold(
      search: gloss,
      meaning: Text(gloss.trim(), style: AppType.meaning),
    ),
  );
}

// ------------------------------------------------------------------ breakdown

/// How the pieces of a word are arranged (design spec 7.4, part 3).
enum BreakdownLayout {
  /// In a row to the right of the label.
  beside,

  /// In a row under the label.
  under,

  /// One piece per row, beside the label.
  stacked;

  /// Chooses for [pieces] pixels of pieces and a label of [label] pixels in a
  /// panel [width] wide.
  static BreakdownLayout choose({
    required double width,
    required double label,
    required double pieces,
  }) => label + 12 + pieces <= width
      ? beside
      : pieces <= width
      ? under
      : stacked;
}

/// The pieces of the word, right to left, each with what it is, and for an
/// attached particle what it means.
///
/// With [notes] every harf and pronoun says more ([pieceNote]): its own name,
/// its meaning, also where it is the word itself, and a tap on it opens a line
/// about what its kind does.
class Breakdown extends StatefulWidget {
  const Breakdown(this.word, {super.key, this.notes = false, this.hideMain = false});

  static const double _arabic = 25;

  /// Widest a label gets: beside its neighbours, and where it has the line to
  /// itself.
  static const double _labelWidth = 104;
  static const double _aloneLabelWidth = 180;

  final Word word;

  /// The setting "Meanings of harf and pronouns".
  final bool notes;

  /// Whether the user is still guessing what the word means. Then the meaning
  /// of its main piece would be the answer.
  final bool hideMain;

  @override
  State<Breakdown> createState() => _BreakdownState();
}

typedef _Piece = ({QuranText arabic, List<String> label, PieceNote? note});

class _BreakdownState extends State<Breakdown> {
  /// The piece whose note is open.
  int? _open;

  @override
  void didUpdateWidget(Breakdown old) {
    super.didUpdateWidget(old);
    if (!widget.notes || old.word.loc != widget.word.loc) _open = null;
  }

  _Piece _pieceAt(int index, QuranScript script) {
    final Breakdown(:word, :notes, :hideMain) = widget;
    final note = notes ? pieceNote(word, index) : null;
    return (
      arabic: script.spell(word.segments[index].form),
      label: note == null
          ? [
              ...segmentLabelParts(word, index),
              if (segmentMeaning(word, index) case final meaning when meaning.isNotEmpty)
                '($meaning)',
            ]
          : [
              note.label,
              if (!hideMain || index != word.mainSegment)
                if (note.meaning.isNotEmpty)
                  '(${note.meaning})'
                else if (note.remark.isNotEmpty)
                  note.remark,
            ],
      note: note,
    );
  }

  /// [child], the piece at [index], as a control if there is a note to open.
  Widget _target(int index, _Piece piece, Widget child) {
    if (piece.note == null) return child;
    final open = index == _open;
    return Tappable(
      onTap: () => setState(() => _open = open ? null : index),
      selected: open,
      outset: const EdgeInsets.symmetric(horizontal: 6),
      child: Semantics(expanded: open, child: child),
    );
  }

  @override
  Widget build(BuildContext context) {
    final metrics = PanelMetrics.of(context);
    final c = AppColors.of(context);
    final script = AppScope.of(context).script;
    final pieces = [for (var i = 0; i < widget.word.segments.length; i++) _pieceAt(i, script)];
    final plus = AppType.body.weight(400).copyWith(fontSize: 16, height: 1).on(c.t3);
    final maxLabel = scaled(
      context,
      pieces.length == 1 ? Breakdown._aloneLabelWidth : Breakdown._labelWidth,
    );
    final label = SectionLabel(l10n.word.breakdown);

    return LayoutBuilder(
      builder: (context, constraints) {
        double labelWidth(List<String> lines) => [
          for (final (i, line) in lines.indexed)
            textWidth(context, line, i == 0 ? _PieceLabel.first : _PieceLabel.second),
        ].reduce(math.max).clamp(0, maxLabel);

        var needed = 0.0;
        for (final p in pieces) {
          needed += p.arabic.width(Breakdown._arabic).ceil() + 8 + labelWidth(p.label).ceil();
        }
        needed += (pieces.length - 1) * (24 + textWidth(context, '+', plus).ceil());
        final layout = BreakdownLayout.choose(
          width: constraints.maxWidth,
          label: textWidth(context, l10n.word.breakdown, AppType.label).ceilToDouble(),
          pieces: needed,
        );

        if (layout == BreakdownLayout.stacked) {
          final column = pieces
              .map((p) => p.arabic.width(Breakdown._arabic))
              .reduce(math.max)
              .ceilToDouble();
          return _Section(
            top: 4,
            bottom: 8,
            child: _withNote(
              pieces,
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    height: math.max(40, scaled(context, 20)),
                    child: Align(alignment: Alignment.centerLeft, child: label),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      children: [
                        for (final (i, p) in pieces.indexed)
                          _target(
                            i,
                            p,
                            _StackedPiece(
                              arabic: p.arabic,
                              arabicWidth: column,
                              label: _PieceLabel(
                                p.label,
                                maxWidth: scaled(context, Breakdown._aloneLabelWidth),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        final row = Row(
          mainAxisSize: MainAxisSize.min,
          textDirection: TextDirection.rtl,
          children: [
            for (final (i, p) in pieces.indexed) ...[
              if (i > 0) ...[
                const SizedBox(width: 12),
                ExcludeSemantics(
                  child: Text('+', style: plus, textScaler: MediaQuery.textScalerOf(context)),
                ),
                const SizedBox(width: 12),
              ],
              _target(
                i,
                p,
                Row(
                  mainAxisSize: MainAxisSize.min,
                  textDirection: TextDirection.rtl,
                  children: [
                    ArabicText.quran(p.arabic, size: Breakdown._arabic),
                    const SizedBox(width: 8),
                    _PieceLabel(p.label, maxWidth: maxLabel),
                  ],
                ),
              ),
            ],
          ],
        );
        return _Section(
          top: metrics.breakdownTop,
          bottom: metrics.breakdownBottom,
          child: _withNote(
            pieces,
            layout == BreakdownLayout.beside
                ? Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [label, row])
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Align(alignment: Alignment.centerLeft, child: label),
                      row,
                    ],
                  ),
          ),
        );
      },
    );
  }

  /// [arranged], and under it the open note. Takes no room while none is open.
  Widget _withNote(List<_Piece> pieces, Widget arranged) {
    if (pieces.every((p) => p.note == null)) return arranged;
    final open = _open;
    final note = open == null ? null : pieces[open].note;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        arranged,
        AnimatedSize(
          duration: AppMotion.reveal.of(context),
          curve: AppMotion.reveal.curve,
          alignment: Alignment.topCenter,
          clipBehavior: Clip.none,
          child: CrossFade(
            motion: AppMotion.reveal,
            child: KeyedSubtree(
              key: ValueKey(note == null ? null : open),
              child: note == null
                  ? const SizedBox(width: double.infinity)
                  : _NoteLine(kind: note.kind, term: note.term),
            ),
          ),
        ),
      ],
    );
  }
}

/// What a kind of piece does, and its Arabic name at the other end of the line,
/// or under it where that would leave the sentence too little room.
class _NoteLine extends StatelessWidget {
  const _NoteLine({required this.kind, required this.term});

  static const double _termSize = 20;

  final String kind;
  final String term;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final sentence = Text(kind, style: AppType.sys.on(c.t2));
    // The box of the Arabic is mostly air above the letters.
    final name = Tuck(
      top: _termSize * 0.4,
      bottom: _termSize * 0.2,
      child: ArabicText(term, size: _termSize, color: c.t2),
    );
    // One node that is told when it opens or changes.
    return MergeSemantics(
      child: Semantics(
        liveRegion: true,
        child: Padding(
          padding: const EdgeInsets.only(top: 8),
          child: term.isEmpty
              ? sentence
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final width = textWidth(
                      context,
                      term,
                      AppType.arabic(_termSize),
                      scaler: TextScaler.noScaling,
                    );
                    return width > constraints.maxWidth * 0.4
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              sentence,
                              Align(alignment: Alignment.centerRight, child: name),
                            ],
                          )
                        : Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Expanded(child: sentence),
                              const SizedBox(width: 12),
                              name,
                            ],
                          );
                  },
                ),
        ),
      ),
    );
  }
}

/// What a piece is: "verb", and under it "imperfect"; or "preposition", and
/// under it "(with, by, in)".
class _PieceLabel extends StatelessWidget {
  const _PieceLabel(this.lines, {required this.maxWidth});

  static TextStyle get first => onLine(AppType.meta, 17);
  static TextStyle get second => AppType.gloss;

  final List<String> lines;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      // Read out as one: what the piece is, and what it means.
      child: MergeSemantics(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(lines.first, textAlign: TextAlign.right, style: first.on(c.t2)),
            for (final line in lines.skip(1))
              Text(line, textAlign: TextAlign.right, style: second.on(c.t3)),
          ],
        ),
      ),
    );
  }
}

class _StackedPiece extends StatelessWidget {
  const _StackedPiece({required this.arabic, required this.arabicWidth, required this.label});

  static const double _height = 40;

  /// From the top of a 40 high row.
  static const double _baseline = 32;

  final QuranText arabic;
  final double arabicWidth;
  final Widget label;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(minHeight: scaled(context, _height)),
    child: Row(
      children: [
        Expanded(
          child: Align(alignment: Alignment.centerRight, child: label),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: arabicWidth,
          height: _height,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                right: 0,
                top: _baseline - ArabicText.baselineOf(Breakdown._arabic),
                child: ArabicText.quran(arabic, size: Breakdown._arabic),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

// -------------------------------------------------------------------- grammar

/// The grammar facts of the word in two columns (part 4).
class Grammar extends StatelessWidget {
  const Grammar(this.word, {super.key});

  final Word word;

  /// The value of [fact], and the remark that follows it in smaller type:
  /// the Arabic term in Latin letters, or what stands in brackets.
  static (String, String) split(GrammarFact fact) {
    final aside = fact.bracketIsArticle ? l10n.word.withArticle : fact.bracket;
    return (fact.main, [...fact.further, if (aside.isNotEmpty) aside].join(' · '));
  }

  /// The facts to show: those the corpus knows, with the person in its short
  /// form.
  static List<({String label, String value, String remark})> factsOf(Word word) =>
      layOut(grammarFacts(word), Pgn.of(word.tags));

  /// [factsOf] for [facts] of a word whose person tag is [pgn], which is there
  /// whenever the person is known.
  static List<({String label, String value, String remark})> layOut(
    List<GrammarFact> facts,
    Pgn? pgn,
  ) => [
    for (final fact in facts)
      if (fact.isKnown)
        if (split(fact) case (final value, final remark))
          (
            label: fact.label,
            value: fact.key == GrammarKey.person ? pgn!.compact : value,
            remark: remark,
          ),
  ];

  @override
  Widget build(BuildContext context) {
    final facts = factsOf(word);
    return _Section(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionLabel(l10n.word.grammar),
          const SizedBox(height: 6),
          for (var i = 0; i < facts.length; i += 2) ...[
            if (i > 0) const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _Fact(facts[i])),
                const SizedBox(width: 16),
                Expanded(
                  child: i + 1 < facts.length ? _Fact(facts[i + 1]) : const SizedBox.shrink(),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact(this.fact);

  final ({String label, String value, String remark}) fact;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final (:label, :value, :remark) = fact;
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: onLine(AppType.gloss, 17).on(c.t3)),
          Wrap(
            spacing: 5,
            children: [
              Text(value, style: AppType.body),
              if (remark.isNotEmpty)
                Padding(
                  // On the baseline of the larger value.
                  padding: const EdgeInsets.only(top: 0.5),
                  child: Text(
                    remark,
                    // In a line as high as the value's.
                    style: AppType.meta.copyWith(height: AppType.body.height! * 15 / 13.5).on(c.t3),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------- dictionary word

/// The dictionary word and how often it occurs (part 5). For a verb without a
/// dictionary form the label says what is shown instead. The count leads to
/// all its places, unless [linked] is off: they show what the word means, so
/// not while the user is still guessing that. The count of a word that occurs
/// once does [onOpenOnly], if given.
class DictionaryWord extends StatelessWidget {
  const DictionaryWord(this.lemma, {super.key, this.linked = true, this.onOpenOnly});

  final Lemma lemma;
  final bool linked;
  final VoidCallback? onOpenOnly;

  /// Whether the count takes in other tenses than the one the label names.
  bool get _countsOtherForms =>
      !lemma.isCitation &&
      (lemma.hasPerfect && !lemma.textTags.startsWith('PERF') ||
          lemma.imperfect.isNotEmpty && !lemma.textTags.startsWith('IMPF') ||
          lemma.imperative.isNotEmpty && lemma.textTags != 'IMPV');

  @override
  Widget build(BuildContext context) {
    final metrics = PanelMetrics.of(context);
    final count = _countsOtherForms
        ? l10n.word.usesInAllForms(lemma.count)
        : l10n.word.usesInQuran(lemma.count);
    final once = lemma.count == 1;
    final VoidCallback? onTap = once
        ? onOpenOnly
        : linked
        ? () => AppNav.of(context).openOccurrences(lemma)
        : null;
    final canLink = !once || onOpenOnly != null;
    // Room inside the column for the link's touch target; the same above, so
    // that the text stays centred on the word.
    final reach = canLink ? math.max(0.0, (AppSpace.minTarget - scaled(context, 20)) / 2) : 0.0;
    final row = Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(height: reach),
              SectionLabel(lemmaTextLabel(lemma)),
              if (onTap != null)
                TextLink(
                  count,
                  semanticLabel: once
                      ? l10n.word.openOnlyPlace(count)
                      : l10n.word.showAllPlaces(lemma.count),
                  onTap: onTap,
                )
              else
                Text(
                  count,
                  style: AppType.meta
                      // As high as the link that may take its place.
                      .copyWith(height: canLink ? 20 / 13.5 : null)
                      .on(AppColors.of(context).t3),
                ),
              SizedBox(height: reach),
            ],
          ),
        ),
        const SizedBox(width: 12),
        ArabicWord(lemma.text, size: 32),
      ],
    );
    return _Section(
      top: metrics.lemmaTop,
      bottom: metrics.lemmaBottom,
      child: onTap != null ? row : MergeSemantics(child: row),
    );
  }
}

// ----------------------------------------------------------------------- forms

/// "Forms in the Quran", right to left (part 6).
class Forms extends StatelessWidget {
  const Forms(this.forms, {super.key, required this.current, this.opening, required this.onTap});

  static const double _arabic = 23;
  static const double _columnGap = 2;
  static const double _labelWidth = 68;

  final List<WordForm> forms;

  /// The form the user is looking at.
  final WordForm? current;

  /// The form he tapped, while its word is not there yet. It is shown as the
  /// chosen one already.
  final WordForm? opening;
  final ValueChanged<WordForm> onTap;

  static TextStyle get _label => onLine(AppType.gloss, 15);

  /// Five fit in one row, unless large text or a long word needs the room of
  /// three.
  int _columnsFor(BuildContext context, double width) {
    if (forms.length <= 3) return forms.length;
    if (forms.length > 5) return 3;
    final cell = (width - (forms.length - 1) * _columnGap) / forms.length;
    final script = AppScope.of(context).script;
    for (final form in forms) {
      final arabic = script.spell(form.text).width(_arabic);
      final widest = form.label.split(' ').map((w) => textWidth(context, w, _label));
      if (arabic > cell || widest.any((w) => w > cell)) return 3;
    }
    return forms.length;
  }

  /// Height of the tallest label among [row], in cells [cell] wide, so that
  /// the current form's fill is as high as its neighbours.
  static double _labelHeight(BuildContext context, List<WordForm> row, double cell) {
    var height = 0.0;
    for (final form in row) {
      final painter = TextPainter(
        text: TextSpan(text: form.label, style: _label),
        textDirection: TextDirection.ltr,
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 2,
      )..layout(maxWidth: math.min(cell, scaled(context, _labelWidth)));
      height = math.max(height, painter.height);
      painter.dispose();
    }
    return height;
  }

  @override
  Widget build(BuildContext context) => _Section(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionLabel(l10n.common.formsInQuran),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = _columnsFor(context, constraints.maxWidth);
            final cell = (constraints.maxWidth - (columns - 1) * _columnGap) / columns;
            return Column(
              spacing: 6,
              children: [
                for (var i = 0; i < forms.length; i += columns)
                  _row(context, forms.skip(i).take(columns).toList(), cell),
              ],
            );
          },
        ),
      ],
    ),
  );

  Widget _row(BuildContext context, List<WordForm> row, double cell) {
    final labelHeight = _labelHeight(context, row, cell);
    return Row(
      textDirection: TextDirection.rtl,
      spacing: _columnGap,
      children: [
        for (final form in row)
          SizedBox(
            width: cell,
            child: _FormCell(
              form,
              labelHeight: labelHeight,
              selected: form.kind == (opening ?? current)?.kind,
              onTap: () => onTap(form),
            ),
          ),
      ],
    );
  }
}

class _FormCell extends StatelessWidget {
  const _FormCell(
    this.form, {
    required this.labelHeight,
    required this.selected,
    required this.onTap,
  });

  final WordForm form;
  final double labelHeight;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Tappable(
      onTap: onTap,
      selected: selected,
      child: Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 7),
        child: Column(
          children: [
            ArabicWord(form.text, size: Forms._arabic),
            const SizedBox(height: 5),
            Container(
              height: labelHeight,
              constraints: BoxConstraints(maxWidth: scaled(context, Forms._labelWidth)),
              child: Text(
                form.label,
                textAlign: TextAlign.center,
                maxLines: 2,
                style: Forms._label.on(selected ? c.t1 : c.t3),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
