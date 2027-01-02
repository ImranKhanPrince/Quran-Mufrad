import 'package:flutter/widgets.dart';

import '../../core/core.dart';
import '../../l10n/l10n.dart';
import '../../ui/shell/shell.dart';
import '../../ui/theme/theme.dart';
import '../../ui/widgets/widgets.dart';
import 'card_actions.dart';
import 'revise_text.dart';
import 'revise_session.dart';

/// After a session: what was known, what is new, and what moved on (design
/// spec 9.2).
class SummaryView extends StatefulWidget {
  const SummaryView({
    super.key,
    required this.summary,
    required this.onAnotherRound,
    required this.onDone,
    this.next,
  });

  static const double _columnWidth = 350;

  final ReviseSummary summary;

  /// Null when no words are left.
  final VoidCallback? onAnotherRound;
  final VoidCallback onDone;

  /// How long until the next word is due, or null when no word waits for
  /// that. Said only while no other round is on offer.
  final Wait? next;

  @override
  State<SummaryView> createState() => _SummaryViewState();
}

class _SummaryViewState extends State<SummaryView> {
  @override
  void initState() {
    super.initState();
    // One touch as the summary opens, the same whatever the result: it is for
    // the sitting.
    Haptics.touch();
  }

  @override
  Widget build(BuildContext context) {
    final compact = WindowClass.of(context).isCompact;
    final c = AppColors.of(context);
    final summary = widget.summary;
    final another = widget.onAnotherRound;
    final next = widget.next;
    final flags = Flag.values.where((flag) => summary.outOf(flag) > 0);
    // What moved, each line only if it is true.
    final moved = [
      if (summary.movedUp > 0) l10n.revise.movedUp(summary.movedUp),
      if (another == null && next != null) l10n.revise.nextWordComesBack(next),
    ];
    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          Expanded(
            child: CentredScroll(
              padding: EdgeInsets.symmetric(horizontal: compact ? 20 : 48),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: SummaryView._columnWidth),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ReviseHeadline(summary.headline, explanation: summary.comparison),
                    const SizedBox(height: 24),
                    const Hairline(),
                    // Under each row, in place of a hairline, how much of it
                    // was known.
                    for (final (index, flag) in flags.indexed) ...[
                      _FlagRow(flag, known: summary.knownOf(flag), of: summary.outOf(flag)),
                      GrowLine(
                        share: summary.knownOf(flag) / summary.outOf(flag),
                        color: c.flag(flag),
                        index: index,
                      ),
                    ],
                    if (summary.gains.isNotEmpty) const SizedBox(height: 20),
                    for (final gain in summary.gains) _GainRow(gain.lemma, gain.flags),
                    if (moved.isNotEmpty) const SizedBox(height: 16),
                    for (final (index, line) in moved.indexed) ...[
                      if (index > 0) const SizedBox(height: 4),
                      BalancedText(line, style: AppType.meta.on(c.t2)),
                    ],
                  ],
                ),
              ),
            ),
          ),
          CardActions(
            left: another == null
                ? null
                : AppButton.outlined(l10n.revise.anotherRound, height: 48, onTap: another),
            right: AppButton.primary(l10n.revise.done, height: 48, onTap: widget.onDone),
          ),
        ],
      ),
    );
  }
}

class _FlagRow extends StatelessWidget {
  const _FlagRow(this.flag, {required this.known, required this.of});

  final Flag flag;
  final int known;
  final int of;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: SizedBox(
      // The line of 2 under it is part of the 44.
      height: scaled(context, 44) - 2,
      child: Row(
        children: [
          SingleFlagMark(FlagMark.allKnown, flag),
          const SizedBox(width: 10),
          Expanded(child: Text(l10n.common.flag(flag), style: AppType.body)),
          Text(
            l10n.common.ofTotal(known, of).text,
            semanticsLabel: l10n.revise.knownOfSpoken(known, of),
            style: AppType.sys.on(AppColors.of(context).t3),
          ),
        ],
      ),
    ),
  );
}

class _GainRow extends StatelessWidget {
  const _GainRow(this.lemma, this.flags);

  final Lemma lemma;
  final List<Flag> flags;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 52),
      child: Row(
        children: [
          Expanded(
            // Two lines of large text keep clear of the next row.
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(
                ReviseSummary.describeGain(flags),
                style: AppType.action.weight(400).on(AppColors.of(context).t2),
              ),
            ),
          ),
          const SizedBox(width: 12),
          ArabicWord(lemma.text, size: 26),
        ],
      ),
    ),
  );
}
