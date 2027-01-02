import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart' show Tooltip, TooltipTriggerMode;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../core/core.dart';
import '../../l10n/l10n.dart';
import '../../ui/shell/shell.dart';
import '../../ui/theme/theme.dart';
import '../../ui/widgets/widgets.dart';
import '../word/know_rows.dart' show sizeBesideTranslit, textWidth;
import '../word/tuck.dart';
import '../word/word_controller.dart';
import '../word/word_note.dart';
import 'card_actions.dart';
import 'revise_session.dart';

/// The word by itself with its transliteration and pieces: side by side on a
/// phone, centred under each other on anything larger.
class CardWord extends StatelessWidget {
  const CardWord(
    this.word, {
    super.key,
    this.tight = false,
    this.notes = false,
    this.revealed = true,
  });

  final Word word;

  /// Whether a harf and a pronoun say what they mean ("Meanings of harf and
  /// pronouns").
  final bool notes;

  /// While false, the main piece does not say what it means: that is the
  /// answer the user may still be guessing.
  final bool revealed;

  /// Closer together, on a phone where the card would not fit otherwise.
  final bool tight;

  @override
  Widget build(BuildContext context) {
    final text = AppScope.of(context).script.plainTextOf(word);
    if (!WindowClass.of(context).isCompact) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 20),
        child: Column(
          children: [
            FittedBox(fit: BoxFit.scaleDown, child: ArabicText.quran(text, size: 48)),
            const SizedBox(height: 4),
            Text(word.translit, style: AppType.translitCard, textAlign: TextAlign.center),
            const SizedBox(height: 4),
            _Pieces(word, notes: notes, revealed: revealed, centred: true),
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
                  _Pieces(word, notes: notes, revealed: revealed),
                ],
              ),
            ),
            const SizedBox(width: 12),
            // A very long word gets smaller and leaves room for its pieces.
            ArabicText.quran(
              text,
              size: sizeBesideTranslit(
                context,
                text,
                32,
                translit: word.translit,
                style: AppType.translitCardCompact,
                width: constraints.maxWidth - 12,
                share: 0.57,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A piece of the word with what it is, and under that what it means where the
/// notes say so; [under] is empty otherwise.
typedef _Piece = ({QuranText arabic, String label, String under, bool shown});

/// The pieces of the word, right to left: "يُؤْمِنُ verb + ونَ subject
/// pronoun". Where one line is not enough they stand further apart, without
/// the plus signs: at the end of a line a plus would have nothing after it.
class _Pieces extends StatelessWidget {
  const _Pieces(this.word, {required this.notes, required this.revealed, this.centred = false});

  static const double _arabic = 19;
  static const double _gap = 7;
  static const double _apart = 18;

  final Word word;
  final bool notes;
  final bool revealed;
  final bool centred;

  _Piece _piece(QuranScript script, int index) {
    final note = notes ? pieceNote(word, index) : null;
    final meaning = note?.meaning ?? '';
    return (
      arabic: script.spell(word.segments[index].form),
      label: note?.label ?? segmentLabelParts(word, index).first,
      under: meaning.isNotEmpty ? '($meaning)' : note?.remark ?? '',
      shown: revealed || index != word.mainSegment,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final script = AppScope.of(context).script;
    final style = (centred ? AppType.sys.copyWith(height: 18 / 14) : AppType.gloss).on(c.t3);
    final underStyle = AppType.gloss.on(c.t3);
    final pieces = [for (var i = 0; i < word.segments.length; i++) _piece(script, i)];
    Widget label(_Piece piece) => piece.under.isEmpty
        ? Text(piece.label, style: style)
        // Read out as one: what the piece is, and what it means.
        : MergeSemantics(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(piece.label, textAlign: TextAlign.right, style: style),
                // It keeps its room, so that "Reveal" moves nothing.
                Visibility(
                  visible: piece.shown,
                  maintainSize: true,
                  maintainState: true,
                  maintainAnimation: true,
                  child: Text(piece.under, textAlign: TextAlign.right, style: underStyle),
                ),
              ],
            ),
          );
    Widget pieceView(_Piece piece) => Row(
      mainAxisSize: MainAxisSize.min,
      textDirection: TextDirection.rtl,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        ArabicText.quran(piece.arabic, size: _arabic, color: c.t2),
        const SizedBox(width: _gap),
        Flexible(child: label(piece)),
      ],
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        var line = (pieces.length - 1) * (2 * _gap + textWidth(context, '+', style));
        for (final piece in pieces) {
          final under = piece.under.isEmpty ? 0.0 : textWidth(context, piece.under, underStyle);
          line +=
              piece.arabic.width(_arabic) +
              _gap +
              math.max(textWidth(context, piece.label, style), under);
        }
        final oneLine = line.ceil() <= constraints.maxWidth;
        return Wrap(
          textDirection: TextDirection.rtl,
          alignment: centred ? WrapAlignment.center : WrapAlignment.end,
          // With a second line under a label the Arabic stays on one line.
          crossAxisAlignment: pieces.any((p) => p.under.isNotEmpty)
              ? WrapCrossAlignment.start
              : WrapCrossAlignment.center,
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
      return _None(flag == Flag.root ? l10n.common.noRoot : noFamily);
    }
    return switch (flag) {
      Flag.root => _RootAnswer(words: words, root: words.repo.rootOf(card.lemma)!, large: large),
      // The family of this place; the flag is about the word's own.
      Flag.family => switch (familyInfo(card.lemma.formAt(word.loc))) {
        final family? => _FamilyAnswer(family, large: large),
        null => _None(noFamily),
      },
      Flag.meaning => _MeaningAnswer(
        words: words,
        word: word,
        lemma: card.lemma,
        revealed: card.revealed,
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

  final WordController words;
  final RootInfo root;
  final bool large;

  @override
  Widget build(BuildContext context) =>
      LayoutBuilder(builder: (context, constraints) => _build(context, constraints.maxWidth));

  Widget _build(BuildContext context, double width) {
    final uses = l10n.common.times(root.count);
    final hint = l10n.common.addRootMeaning;
    final shortHint = l10n.common.addNote;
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
        left + textWidth(context, shortHint, WordNote.hintStyle) + 20 + 12 + right <= width;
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
          semanticLabel: l10n.common.openRootPage(root.spaced, root.count),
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
          hint: hint,
          shortHint: beside ? shortHint : null,
          name: l10n.common.rootNote,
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
    final perfect = AppScope.of(context).script.spell(family.perfect);
    final pattern = Tuck(
      top: large ? 0 : size * 0.267,
      child: ArabicText.quran(perfect, size: size),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final needed = textWidth(context, family.title, style) + 8 + perfect.width(size);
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

/// The meaning in this ayah, the largest text on the card after the Arabic,
/// and how the word came to mean it. Once it is revealed, holding the meaning
/// opens pictures of it; a tap does what it did before.
class _MeaningAnswer extends StatefulWidget {
  const _MeaningAnswer({
    required this.words,
    required this.word,
    required this.lemma,
    required this.revealed,
    this.textKey,
  });

  final WordController words;
  final Word word;
  final Lemma lemma;
  final bool revealed;
  final GlobalKey? textKey;

  @override
  State<_MeaningAnswer> createState() => _MeaningAnswerState();
}

class _MeaningAnswerState extends State<_MeaningAnswer> {
  final GlobalKey _area = GlobalKey();

  /// Whether [position] is on the meaning. The target of the note under it
  /// reaches up over its lower part, so this cannot be asked of the meaning's
  /// own hit test.
  bool _onMeaning(Offset position) {
    final box = _area.currentContext?.findRenderObject();
    return box is RenderBox && (Offset.zero & box.size).contains(box.globalToLocal(position));
  }

  Future<void> _pictures() async {
    unawaited(HapticFeedback.lightImpact());
    final opened = await openLink(pictureSearch(widget.lemma.glossEn));
    if (!opened && mounted) UndoBar.tell(context, () => l10n.links.noBrowser);
  }

  @override
  Widget build(BuildContext context) {
    final _MeaningAnswer(:words, :word, :lemma) = widget;
    final held = widget.revealed && lemma.glossEn.trim().isNotEmpty;
    final c = AppColors.of(context);
    return RawGestureDetector(
      excludeFromSemantics: true, // the meaning says it
      gestures: {
        if (held)
          _HoldOn: GestureRecognizerFactoryWithHandlers<_HoldOn>(
            () => _HoldOn(debugOwner: this),
            (hold) => hold
              ..accepts = _onMeaning
              ..onLongPress = _pictures,
          ),
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MergeSemantics(
            key: _area,
            child: Semantics(
              hint: held ? l10n.links.picturesHint : null,
              onLongPressHint: held ? l10n.links.picturesAction : null,
              onLongPress: held ? _pictures : null,
              // For the mouse only.
              child: Tooltip(
                message: held ? l10n.links.pictures : '',
                triggerMode: TooltipTriggerMode.manual,
                excludeFromSemantics: true,
                waitDuration: const Duration(milliseconds: 500),
                decoration: BoxDecoration(
                  color: c.accent,
                  borderRadius: BorderRadius.circular(AppRadius.row),
                ),
                textStyle: AppType.meta.on(c.onAccent),
                child: Text(word.gloss.trim(), key: widget.textKey, style: AppType.answer),
              ),
            ),
          ),
          WordNote(
            controller: words,
            text: words.store.entryOf(lemma)?.note ?? '',
            hint: lemma.hasRoot ? l10n.common.addMorphNote : l10n.common.addNote,
            name: l10n.common.morphNote,
            // 20 high at least, 44 to touch; the meaning is not tappable.
            reach: 24,
            onSave: (text) => words.store.setNote(lemma, text),
          ),
        ],
      ),
    );
  }
}

/// A long press that only a pointer [accepts] takes part in.
class _HoldOn extends LongPressGestureRecognizer {
  _HoldOn({super.debugOwner});

  late bool Function(Offset position) accepts;

  @override
  bool isPointerAllowed(PointerDownEvent event) =>
      accepts(event.position) && super.isPointerAllowed(event);
}
