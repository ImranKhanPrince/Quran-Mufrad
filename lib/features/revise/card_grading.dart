import 'package:flutter/widgets.dart';

import '../../core/core.dart';
import '../../l10n/l10n.dart';
import '../../ui/shell/shell.dart';
import '../../ui/theme/theme.dart';
import '../../ui/widgets/widgets.dart';
import '../word/know_rows.dart' show textWidth;
import 'card_actions.dart';
import 'revise_session.dart';

/// "What did you get?": three buttons, and what follows from them (design
/// spec 7.7).
class CardGrading extends StatelessWidget {
  const CardGrading(this.card, {super.key});

  final ReviseCard card;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final compact = WindowClass.of(context).isCompact;
    final allLabel = card.allLabel;
    final question = Padding(
      padding: EdgeInsets.only(top: compact ? 7 : 12, bottom: compact ? 7 : 10),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final ask = l10n.card.whatDidYouGet;
          final how = l10n.card.tapWhatYouKnew;
          final needed =
              textWidth(context, ask, AppType.label) +
              10 +
              textWidth(context, how, AppType.meta) +
              // The link lies on top, at the right edge.
              (allLabel == null ? 0 : 10 + textWidth(context, allLabel, AppType.action));
          return Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Semantics(header: true, child: Text(ask, style: AppType.label.on(c.t2))),
              // Large text on a narrow phone leaves no room for the hint.
              if (needed <= constraints.maxWidth) ...[
                const SizedBox(width: 10),
                Text(how, style: AppType.meta.on(c.t3)),
              ],
            ],
          );
        },
      ),
    );
    return Stack(
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Hairline(),
            question,
            Row(
              children: [
                for (final flag in Flag.values) ...[
                  if (flag != Flag.root) SizedBox(width: compact ? 8 : 16),
                  Expanded(child: _GradeButton(card, flag)),
                ],
              ],
            ),
            SizedBox(height: compact ? 9 : 14),
            _Outcome(card),
          ],
        ),
        if (allLabel != null)
          Positioned(
            top: 0,
            right: 0,
            // Reaches a little over the button below, for a full target.
            child: Tappable.builder(
              onTap: card.toggleAll,
              radius: 4,
              focusOffset: -2,
              builder: (context, state) => Padding(
                padding: EdgeInsets.only(top: compact ? 9 : 14, bottom: compact ? 15 : 10),
                child: Underlined(
                  color: state.active ? c.t1 : c.outline,
                  child: Text(allLabel, softWrap: false, style: AppType.action.on(c.t1)),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// "Root, Got it" with its bar, or "Not yet" with a dash. A flag that does
/// not apply keeps its place but is no button.
class _GradeButton extends StatelessWidget {
  const _GradeButton(this.card, this.flag);

  final ReviseCard card;
  final Flag flag;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final window = WindowClass.of(context);
    final compact = window.isCompact;
    final applies = card.before.applicable(flag);
    final on = card.got(flag);
    final name = AppType.button.copyWith(height: 18 / 15);
    final state = AppType.meta.copyWith(height: 17 / 13.5);
    final side = compact ? 12.0 : 14.0;

    Widget content(bool active) => AnimatedContainer(
      duration: AppMotion.flag.of(context),
      curve: AppMotion.flag.curve,
      height: scaled(context, compact ? 68 : 80),
      decoration: BoxDecoration(
        color: on
            ? c.flagTint(flag)
            : active
            ? c.sunken
            : c.sunken.withValues(alpha: 0),
        border: Border.all(
          color: on
              ? c.flagTint(flag)
              : applies
              ? c.outline
              : c.outline.withValues(alpha: 0),
        ),
        borderRadius: BorderRadius.circular(AppRadius.control),
      ),
      child: Stack(
        children: [
          Positioned(
            left: side,
            right: side,
            top: compact ? 9 : 12,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _Fit(
                        Text(
                          flagName(flag),
                          softWrap: false,
                          style: applies ? name : name.weight(500).on(c.t3),
                        ),
                      ),
                    ),
                    if (on) AppIcon(AppIcons.check, color: c.flagText(flag)),
                  ],
                ),
                Row(
                  children: [
                    Expanded(
                      child: _Fit(
                        Text(
                          !applies
                              ? l10n.card.doesNotApply
                              : on
                              ? l10n.card.gotIt
                              : l10n.common.notYet,
                          softWrap: false,
                          style: state.on(applies ? c.t2 : c.t3),
                        ),
                      ),
                    ),
                    if (applies && window.hasListPane) KeyCap('${flag.index + 1}'),
                  ],
                ),
              ],
            ),
          ),
          if (applies)
            Positioned(
              left: side,
              right: side,
              bottom: compact ? 9 : 12,
              child: FootFlagMark(flag, on: on),
            ),
        ],
      ),
    );

    if (!applies) return MergeSemantics(child: content(false));
    return Tappable.builder(
      onTap: () => card.toggle(flag),
      toggled: on,
      semanticLabel: l10n.card.gradeButton(flag, got: on),
      builder: (context, state) => content(state.active),
    );
  }
}

/// Makes a line of text smaller rather than cutting it.
class _Fit extends StatelessWidget {
  const _Fit(this.child);

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: child);
}

/// "Last time … now …", and when the word returns.
class _Outcome extends StatelessWidget {
  const _Outcome(this.card);

  final ReviseCard card;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final style = AppType.meta.on(c.t3);
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      spacing: 8,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.card.lastTime, style: style),
            const SizedBox(width: 8),
            FlagMark(card.before),
            const SizedBox(width: 8),
            Text(l10n.card.now, style: style),
            const SizedBox(width: 8),
            FlagMark(card.now),
          ],
        ),
        Text(card.comesBack, style: style.on(c.t2)),
      ],
    );
  }
}
