import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../core/core.dart';
import '../../ui/shell/shell.dart';
import '../../ui/theme/theme.dart';
import '../../ui/widgets/widgets.dart';
import '../word/know_rows.dart' show textWidth;
import '../word/tuck.dart';
import '../word/word_controller.dart';
import '../word/word_note.dart';
import '../word/word_panel.dart' show wordWithoutPause;
import 'card_actions.dart';
import 'revise_session.dart';

/// The word by itself with its transliteration and pieces: side by side on a
/// phone, centred under each other on anything larger.
class CardWord extends StatelessWidget {
  const CardWord(this.word, {super.key, this.tight = false});

  final Word word;

  /// Closer together, on a phone where the card would not fit otherwise.
  final bool tight;

  @override
  Widget build(BuildContext context) {
    final text = wordWithoutPause(word);
    if (!WindowClass.of(context).isCompact) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 20),
        child: Column(
          children: [
            FittedBox(fit: BoxFit.scaleDown, child: ArabicText(text, size: 48)),
            const SizedBox(height: 4),
            Text(word.translit, style: AppType.translitCard, textAlign: TextAlign.center),
            const SizedBox(height: 4),
            _Pieces(word, centred: true),
          ],
        ),
      );
    }
    return Padding(
      padding: tight
          ? const EdgeInsets.only(top: 4, bottom: 2)
          : const EdgeInsets.only(top: 10, bottom: 8),
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(word.translit, style: AppType.translitCardCompact),
                  _Pieces(word),
                ],
              ),
            ),
            const SizedBox(width: 12),
            // A very long word gets smaller and leaves room for its pieces.
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: constraints.maxWidth * 0.55),
              child: FittedBox(fit: BoxFit.scaleDown, child: ArabicText(text, size: 32)),
            ),
          ],
        ),
      ),
    );
  }
}

/// The pieces of the word, right to left: "يُؤْمِنُ verb + ونَ subject
/// pronoun". Where one line is not enough they stand further apart, without
/// the plus signs: at the end of a line a plus would have nothing after it.
class _Pieces extends StatelessWidget {
  const _Pieces(this.word, {this.centred = false});

  static const double _arabic = 19;
  static const double _gap = 7;
  static const double _apart = 18;

  final Word word;
  final bool centred;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final style = (centred ? AppType.sys.copyWith(height: 18 / 14) : AppType.gloss).on(c.t3);
    final pieces = [
      for (var i = 0; i < word.segments.length; i++)
        (arabic: word.segments[i].form, label: segmentLabel(word, i).split(' · ').first),
    ];
    Widget pieceView(({String arabic, String label}) piece) => Row(
      mainAxisSize: MainAxisSize.min,
      textDirection: TextDirection.rtl,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        ArabicText(piece.arabic, size: _arabic, color: c.t2),
        const SizedBox(width: _gap),
        Flexible(child: Text(piece.label, style: style)),
      ],
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        var line = (pieces.length - 1) * (2 * _gap + textWidth(context, '+', style));
        for (final piece in pieces) {
          line +=
              textWidth(
                context,
                piece.arabic,
                AppType.arabic(_arabic),
                scaler: TextScaler.noScaling,
              ) +
              _gap +
              textWidth(context, piece.label, style);
        }
        final oneLine = line.ceil() <= constraints.maxWidth;
        return Wrap(
          textDirection: TextDirection.rtl,
          alignment: centred ? WrapAlignment.center : WrapAlignment.end,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: oneLine ? _gap : _apart,
          children: [
            for (final (i, piece) in pieces.indexed)
              if (oneLine && i > 0)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  textDirection: TextDirection.rtl,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    ExcludeSemantics(child: Text('+', style: style)),
                    const SizedBox(width: _gap),
                    Flexible(child: pieceView(piece)),
                  ],
                )
              else
                pieceView(piece),
          ],
        );
      },
    );
  }
}

/// Root, family and meaning: three rows on a phone, three columns exactly
/// above the grade buttons on anything larger. The marks beside the labels
/// follow the grade buttons.
class CardAnswers extends StatelessWidget {
  const CardAnswers({
    super.key,
    required this.card,
    required this.word,
    required this.words,
    this.tight = false,
    this.meaningKey,
  });

  final ReviseCard card;
  final Word word;

  /// Keeps track of the note being edited.
  final WordController words;

  /// Closer together, on a phone where the card would not fit otherwise.
  final bool tight;

  /// Finds the meaning itself, without the note under it.
  final GlobalKey? meaningKey;

  @override
  Widget build(BuildContext context) {
    final compact = WindowClass.of(context).isCompact;
    if (compact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [for (final flag in Flag.values) _row(context, flag)],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final flag in Flag.values) ...[
          if (flag != Flag.root) const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Hairline(),
                const SizedBox(height: 12),
                _label(flag),
                const SizedBox(height: 6),
                _answer(flag, large: true),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _row(BuildContext context, Flag flag) {
    // With large text the label moves above the answer (spec 11).
    final stacked = scaled(context, 100) > 115;
    final answer = _answer(flag, large: false);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Hairline(),
        Padding(
          padding: EdgeInsets.symmetric(vertical: tight ? 2 : 5),
          child: stacked
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [_label(flag), const SizedBox(height: 2), answer],
                )
              : Row(
                  children: [
                    SizedBox(width: scaled(context, 76), child: _label(flag)),
                    const SizedBox(width: 8),
                    Expanded(child: answer),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _label(Flag flag) => Row(
    children: [
      SingleFlagMark(card.now, flag),
      const SizedBox(width: 7),
      Flexible(child: Text(flagName(flag), softWrap: false, style: AppType.label)),
    ],
  );

  Widget _answer(Flag flag, {required bool large}) {
    if (!card.before.applicable(flag)) {
      return _None(flag == Flag.root ? 'No root' : noFamily);
    }
    return switch (flag) {
      Flag.root => _RootAnswer(words: words, root: words.repo.rootOf(card.lemma)!, large: large),
      // The family of this place; the flag is about the word's own.
      Flag.family => switch (familyInfo(card.lemma.formAt(word.loc))) {
        final family? => _FamilyAnswer(family, large: large),
        null => const _None(noFamily),
      },
      Flag.meaning => _MeaningAnswer(
        words: words,
        word: word,
        lemma: card.lemma,
        textKey: meaningKey,
      ),
    };
  }
}

class _None extends StatelessWidget {
  const _None(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: AppType.body.weight(400).copyWith(height: 21 / 15).on(AppColors.of(context).t3),
  );
}

/// The letters with the way to the root page, and under them the user's note.
/// Two separate targets, 44 high each. On a phone the invitation to write a
/// note stands beside the letters, where it takes no height from the answers.
class _RootAnswer extends StatelessWidget {
  const _RootAnswer({required this.words, required this.root, required this.large});

  static const double _lineHeight = 44;
  static const String _hint = 'Add what this root means';
  static const String _shortHint = 'Add a note';

  final WordController words;
  final RootInfo root;
  final bool large;

  @override
  Widget build(BuildContext context) =>
      LayoutBuilder(builder: (context, constraints) => _build(context, constraints.maxWidth));

  Widget _build(BuildContext context, double width) {
    final uses = '${grouped(root.count)}×';
    final usesStyle = AppType.gloss.copyWith(height: 18 / 13).on(AppColors.of(context).t3);
    final right = textWidth(context, uses, usesStyle) + AppIcons.chevronRight.size;
    // In a narrow column a wide root gets a little smaller.
    final fullSize = large ? 26.0 : 25.0;
    final full = textWidth(
      context,
      root.spaced,
      AppType.arabic(fullSize),
      scaler: TextScaler.noScaling,
    );
    final scale = math.min(1.0, math.max(0.5, (width - right - 6) / full));

    // The invitation, a pencil behind it, between the letters and the uses.
    final left = full * scale + 16;
    final note = words.store.rootNote(root);
    final beside =
        !large &&
        note.isEmpty &&
        left + textWidth(context, _shortHint, WordNote.hintStyle) + 20 + 12 + right <= width;
    // Beside the letters the invitation stands on their line.
    final baseline = beside
        ? _lineHeight / 2 + WordNote.hintBaseline(context)
        : large
        ? 34.0
        : 33.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Tappable(
          onTap: () => AppNav.of(context).openRoot(root),
          outset: const EdgeInsets.symmetric(horizontal: 6),
          semanticLabel: '${root.spaced}. Open root page, ${root.count} uses',
          child: _letters(
            context,
            fullSize * scale,
            baseline,
            Text(uses, softWrap: false, style: usesStyle),
          ),
        ),
        WordNote(
          controller: words,
          text: note,
          hint: _hint,
          shortHint: beside ? _shortHint : null,
          name: 'Root note',
          minHeight: _lineHeight,
          onSave: (text) => words.store.setRootNote(root, text),
          frame: (context, child, {required editing}) => !beside || editing
              ? child
              : Tuck(
                  top: _lineHeight,
                  child: Padding(
                    // The uses belong to the way to the root page.
                    padding: EdgeInsets.only(left: left, right: right + 6),
                    child: Align(alignment: Alignment.centerLeft, heightFactor: 1, child: child),
                  ),
                ),
        ),
      ],
    );
  }

  Widget _letters(BuildContext context, double size, double baseline, Widget uses) {
    final above = ArabicText.baselineOf(size) - baseline;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Tuck(
          top: above,
          bottom: AppType.arabicHeight * size - _lineHeight - above,
          child: ArabicText(root.spaced, size: size),
        ),
        const Spacer(),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            uses,
            AppIcon(AppIcons.chevronRight, color: AppColors.of(context).t3),
          ],
        ),
      ],
    );
  }
}

/// "Family IV" with its pattern, and what the family does.
class _FamilyAnswer extends StatelessWidget {
  const _FamilyAnswer(this.family, {required this.large});

  final FamilyInfo family;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final size = large ? 26.0 : 22.0;
    final style = AppType.body.weight(600).copyWith(height: 22 / 15);
    final name = Text(family.title, style: style);
    final pattern = Tuck(
      top: large ? 0 : size * 0.267,
      child: ArabicText(family.perfect, size: size),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final needed =
                textWidth(context, family.title, style) +
                8 +
                textWidth(
                  context,
                  family.perfect,
                  AppType.arabic(size),
                  scaler: TextScaler.noScaling,
                );
            if (needed > constraints.maxWidth) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [name, pattern],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [name, const SizedBox(width: 8), pattern],
            );
          },
        ),
        Text(family.short, style: AppType.sys.on(AppColors.of(context).t2)),
      ],
    );
  }
}

/// The meaning in this ayah, the largest Latin text on the card, and how the
/// word came to mean it.
class _MeaningAnswer extends StatelessWidget {
  const _MeaningAnswer({
    required this.words,
    required this.word,
    required this.lemma,
    this.textKey,
  });

  final WordController words;
  final Word word;
  final Lemma lemma;
  final GlobalKey? textKey;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(word.gloss.trim(), key: textKey, style: AppType.answer),
      WordNote(
        controller: words,
        text: words.store.entryOf(lemma)?.note ?? '',
        hint: lemma.hasRoot ? 'Add how it morphed' : 'Add a note',
        name: 'Note on how it morphed',
        // 20 high at least, 44 to touch; the meaning is not tappable.
        reach: 24,
        onSave: (text) => words.store.setNote(lemma, text),
      ),
    ],
  );
}
