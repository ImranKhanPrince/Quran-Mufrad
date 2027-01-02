import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/core.dart';
import '../../l10n/l10n.dart';
import '../../ui/shell/shell.dart';
import '../../ui/theme/theme.dart';
import '../../ui/widgets/widgets.dart';
import 'panel_metrics.dart';
import 'swap.dart';
import 'tuck.dart';
import 'word_controller.dart';
import 'word_note.dart';
import 'word_revision.dart';

/// "Guess, then reveal": root, family and meaning with their answers and
/// toggles (design spec 7.4, part 2).
class KnowRows extends StatelessWidget {
  const KnowRows({super.key, required this.controller, required this.word, required this.lemma});

  final WordController controller;
  final Word word;
  final Lemma lemma;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final metrics = PanelMetrics.of(context);
    final mark = controller.store.markOf(lemma);
    final guessing = controller.isGuessing;
    final store = controller.store;
    final header = guessing ? l10n.word.guessThenReveal : l10n.word.whatYouKnow;
    final headerStyle = AppType.label.on(c.t3);
    // Once nothing is hidden, the right side says when the word comes back.
    final back = guessing
        ? null
        : returnHead(store.entryOf(lemma), store.now.millisecondsSinceEpoch);
    final backStyle = AppType.meta.on(c.t3);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Hairline(),
        SizedBox(
          height: scaled(context, metrics.headerHeight),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final fits =
                  back != null &&
                  textWidth(context, header, headerStyle) +
                          12 +
                          textWidth(context, back, backStyle) <=
                      constraints.maxWidth;
              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Semantics(header: true, child: Text(header, style: headerStyle)),
                  if (guessing)
                    TextLink(l10n.word.revealAll, onTap: controller.revealAll)
                  else if (fits) ...[
                    const SizedBox(width: 12),
                    Flexible(
                      child: Text(
                        back,
                        softWrap: false,
                        textAlign: TextAlign.end,
                        style: backStyle,
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        ),
        for (final flag in Flag.values)
          _KnowRow(
            flag: flag,
            mark: mark,
            answer: !mark.applicable(flag)
                ? Text(
                    flag == Flag.root ? l10n.common.noRoot : noFamily,
                    style: _noneStyle.on(c.t3),
                  )
                : RevealSwitch(
                    shown: !controller.isHidden(flag),
                    hidden: Veil(
                      onTap: () => controller.reveal(flag),
                      metBefore: flag == Flag.root && mark.familiarRoot,
                      semanticLabel: l10n.word.reveal(
                        flag,
                        metBefore: flag == Flag.root && mark.familiarRoot,
                      ),
                    ),
                    child: switch (flag) {
                      Flag.root => _RootAnswer(controller: controller, lemma: lemma),
                      // The family of this place; the mark is about the word's own.
                      Flag.family => switch (familyInfo(lemma.formAt(word.loc))) {
                        final family? => _FamilyAnswer(controller: controller, family: family),
                        null => Text(noFamily, style: _noneStyle.on(c.t3)),
                      },
                      Flag.meaning => _MeaningAnswer(
                        controller: controller,
                        word: word,
                        lemma: lemma,
                      ),
                    },
                  ),
            onToggle: () {
              final undo = controller.toggleFlag(flag);
              // One forgotten flag puts a remembered word back in the queue.
              if (mark.remembered) {
                UndoBar.tell(context, () => l10n.word.learningAgain, onUndo: undo);
              }
            },
          ),
      ],
    );
  }
}

TextStyle get _noneStyle => AppType.body.weight(400);

class _KnowRow extends StatelessWidget {
  const _KnowRow({
    required this.flag,
    required this.mark,
    required this.answer,
    required this.onToggle,
  });

  final Flag flag;
  final WordMark mark;
  final Widget answer;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final metrics = PanelMetrics.of(context);
    final applicable = mark.applicable(flag);
    // With large text the label moves above the answer (spec 11). The side
    // panes are no wider than a phone, so they do the same.
    final stacked = scaled(context, 100) > 115;
    final label = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SingleFlagMark(mark, flag),
        const SizedBox(width: 7),
        Text(l10n.common.flag(flag), softWrap: false, style: AppType.label),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (flag != Flag.root) const Hairline(),
        ConstrainedBox(
          // The line is part of the row's height.
          constraints: BoxConstraints(minHeight: metrics.rowHeight - (flag == Flag.root ? 0 : 1)),
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: metrics.rowPadding),
            child: Row(
              children: [
                if (!stacked) ...[
                  SizedBox(
                    width: scaled(context, 76),
                    child: Align(alignment: Alignment.centerLeft, child: label),
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: stacked
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [label, const SizedBox(height: 4), answer],
                        )
                      : answer,
                ),
                const SizedBox(width: 8),
                if (applicable)
                  _FlagToggle(flag: flag, on: mark.knows(flag), onTap: onToggle)
                else
                  SizedBox(width: scaled(context, 80)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// "Known" or "Not yet", 80 x 44.
class _FlagToggle extends StatelessWidget {
  const _FlagToggle({required this.flag, required this.on, required this.onTap});

  final Flag flag;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final color = on ? c.flagText(flag) : c.t2;
    return Tappable.builder(
      onTap: onTap,
      toggled: on,
      semanticLabel: l10n.word.knows(flag),
      builder: (context, state) => AnimatedContainer(
        duration: AppMotion.flag.of(context),
        curve: AppMotion.flag.curve,
        width: scaled(context, 80),
        height: scaled(context, 44),
        decoration: BoxDecoration(
          color: on
              ? c.flagTint(flag)
              : state.active
              ? c.sunken
              : c.sunken.withValues(alpha: 0),
          border: Border.all(color: on ? c.flagTint(flag) : c.outline),
          borderRadius: BorderRadius.circular(AppRadius.control),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (on) ...[AppIcon(AppIcons.check, color: color), const SizedBox(width: 5)],
            Text(
              on ? l10n.common.known : l10n.common.notYet,
              softWrap: false,
              style: AppType.action.weight(on ? 600 : 500).on(color),
            ),
          ],
        ),
      ),
    );
  }
}

/// The root's letters and its page, and under them the user's note. Two
/// separate targets.
class _RootAnswer extends StatelessWidget {
  const _RootAnswer({required this.controller, required this.lemma});

  final WordController controller;
  final Lemma lemma;

  @override
  Widget build(BuildContext context) {
    final store = controller.store;
    final root = controller.repo.rootOf(lemma)!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Tappable(
          // While the meaning is hidden, the root page hides it too.
          onTap: () => AppNav.of(
            context,
          ).openRoot(root, from: controller.isHidden(Flag.meaning) ? lemma : null),
          outset: const EdgeInsets.symmetric(horizontal: 6),
          semanticLabel: l10n.common.openRootPage(root.spaced, root.count),
          child: _LettersAndUses(root),
        ),
        WordNote(
          controller: controller,
          text: store.rootNote(root),
          hint: l10n.common.addRootMeaning,
          name: l10n.common.rootNote,
          minHeight: 44,
          onSave: (text) => store.setRootNote(root, text),
        ),
      ],
    );
  }
}

/// One line, 44 high: the letters, and at the other end the number of uses
/// with a chevron, on the same baseline.
class _LettersAndUses extends StatelessWidget {
  const _LettersAndUses(this.root);

  static const double _height = 44;
  static const double _baseline = 33;
  static const double _lettersSize = 25;

  final RootInfo root;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final uses = l10n.common.times(root.count);
    final usesStyle = onLine(AppType.gloss, 18).on(c.t3);
    return LayoutBuilder(
      builder: (context, constraints) {
        // In the narrowest pane a wide root with a four-digit count does not
        // quite fit; its letters get a little smaller.
        final full = textWidth(
          context,
          root.spaced,
          AppType.arabic(_lettersSize),
          scaler: TextScaler.noScaling,
        );
        final room =
            constraints.maxWidth - textWidth(context, uses, usesStyle) - AppIcons.chevronRight.size;
        final size = _lettersSize * math.min(1, (room - 3) / full);
        final above = ArabicText.baselineOf(size) - _baseline;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Tuck(
              top: above,
              bottom: AppType.arabicHeight * size - _height - above,
              child: ArabicText(root.spaced, size: size),
            ),
            const Spacer(),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(uses, softWrap: false, style: usesStyle),
                AppIcon(AppIcons.chevronRight, color: c.t3),
              ],
            ),
          ],
        );
      },
    );
  }
}

/// "Family IV" with its pattern. A tap opens the full explanation and the
/// user's note on the family.
class _FamilyAnswer extends StatefulWidget {
  const _FamilyAnswer({required this.controller, required this.family});

  final WordController controller;
  final FamilyInfo family;

  @override
  State<_FamilyAnswer> createState() => _FamilyAnswerState();
}

class _FamilyAnswerState extends State<_FamilyAnswer> {
  static const double _pattern = 22;

  bool _open = false;

  void _toggle() {
    if (_open) widget.controller.endEditing();
    setState(() => _open = !_open);
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final store = widget.controller.store;
    final family = widget.family;
    final pattern = AppScope.of(context).script.spell(family.perfect);
    final motion = AppMotion.reveal;
    return AnimatedSize(
      duration: motion.of(context),
      curve: motion.curve,
      alignment: Alignment.topCenter,
      clipBehavior: Clip.none,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            expanded: _open,
            child: Tappable(
              onTap: _toggle,
              outset: const EdgeInsets.symmetric(horizontal: 6),
              semanticLabel: l10n.common.list([
                family.title,
                _open ? family.meaning : family.short,
              ]),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _NameAndPattern(
                    name: family.title,
                    pattern: Tuck(
                      top: _pattern * 0.267,
                      child: ArabicText.quran(pattern, size: _pattern),
                    ),
                    patternWidth: pattern.width(_pattern),
                  ),
                  CrossFade(
                    motion: motion,
                    child: Text(
                      _open ? family.meaning : family.short,
                      key: ValueKey(_open),
                      style: AppType.sys.on(c.t2),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_open)
            WordNote(
              controller: widget.controller,
              text: store.familyNote(family.form),
              hint: l10n.common.addNote,
              name: l10n.word.noteOnFamily(family.title),
              minHeight: 44,
              onSave: (text) => store.setFamilyNote(family.form, text),
            ),
        ],
      ),
    );
  }
}

/// The two on one baseline; the pattern moves to a line of its own where there
/// is no room for it: with large text, and under "Outside the ten families",
/// which may itself take two lines then.
class _NameAndPattern extends StatelessWidget {
  const _NameAndPattern({required this.name, required this.pattern, required this.patternWidth});

  final String name;
  final Widget pattern;
  final double patternWidth;

  @override
  Widget build(BuildContext context) {
    final style = AppType.body.weight(600).copyWith(height: 22 / 15);
    final title = Text(name, style: style);
    return LayoutBuilder(
      builder: (context, constraints) {
        if (textWidth(context, name, style) + 8 + patternWidth > constraints.maxWidth) {
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [title, pattern]);
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [title, const SizedBox(width: 8), pattern],
        );
      },
    );
  }
}

/// The meaning in this ayah, and how the word came to mean it.
class _MeaningAnswer extends StatelessWidget {
  const _MeaningAnswer({required this.controller, required this.word, required this.lemma});

  final WordController controller;
  final Word word;
  final Lemma lemma;

  @override
  Widget build(BuildContext context) {
    final store = controller.store;
    return PicturesOnHold(
      search: lemma.glossEn,
      meaning: Text(word.gloss.trim(), style: AppType.meaning),
      below: WordNote(
        controller: controller,
        text: store.entryOf(lemma)?.note ?? '',
        hint: lemma.hasRoot ? l10n.common.addMorphNote : l10n.common.addNote,
        name: l10n.common.morphNote,
        // 20 high at least, 44 to touch; a tap on the meaning edits it too.
        reach: 24,
        onSave: (text) => store.setNote(lemma, text, at: word.loc),
      ),
    );
  }
}

/// Width of [text] on one line.
double textWidth(BuildContext context, String text, TextStyle style, {TextScaler? scaler}) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    textScaler: scaler ?? MediaQuery.textScalerOf(context),
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width;
}

/// Size of a word that shares [width] with its transliteration, [size] if it
/// can. A long word gets smaller: it takes at most [share] of the width, and
/// it gives way, down to 0.7 of its size, where the transliteration would
/// otherwise break inside a word.
double sizeBesideTranslit(
  BuildContext context,
  QuranText word,
  double size, {
  required String translit,
  required TextStyle style,
  required double width,
  required double share,
}) {
  final left = translit
      .split(_translitBreaks)
      .map((part) => textWidth(context, part, style).ceil())
      .reduce(math.max);
  final full = word.width(size);
  final largest = math.min(1.0, width * share / full);
  final beside = (width - left) / full;
  return size * (beside < 0.7 ? largest : math.min(largest, beside));
}

/// Where a transliteration may go on in the next line.
final RegExp _translitBreaks = RegExp('(?<=-)| ');
