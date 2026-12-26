import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../ui/theme/theme.dart';
import '../../ui/widgets/widgets.dart';
import '../word/swap.dart';
import 'reader_metrics.dart';
import 'reader_rows.dart';

/// The end of an ayah: its translation or the veil over it, and the line to
/// the next ayah.
class AyahFoot extends StatelessWidget {
  const AyahFoot(
    this.row, {
    super.key,
    required this.metrics,
    required this.hidden,
    required this.hasDivider,
    required this.onShow,
  });

  final FootRow row;
  final ReaderMetrics metrics;

  /// Whether the translation would give the answer away (spec, section 8).
  final bool hidden;

  /// Whether to draw the line to the next ayah; its place is kept.
  final bool hasDivider;

  /// "Show" on the veil.
  final VoidCallback onShow;

  /// The veil reaches this far past the text it covers.
  static const double _above = 4;
  static const double _below = 8;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final text = row.text;
    return Stack(
      children: [
        if (text != null)
          Positioned.fill(
            left: metrics.textLeft,
            right: metrics.gutter,
            child: Align(
              alignment: Alignment.topLeft,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: metrics.translationMaxWidth),
                child: CrossFade(
                  motion: AppMotion.reveal,
                  child: hidden
                      ? Padding(
                          key: const ValueKey('veil'),
                          padding: const EdgeInsets.only(
                            top: ReaderMetrics.translationGap - _above,
                          ),
                          child: TranslationVeil(
                            height: math.max(AppSpace.minTarget, row.textHeight + _above + _below),
                            lineHeight: metrics.translationLine,
                            onTap: onShow,
                          ),
                        )
                      : Padding(
                          key: const ValueKey('text'),
                          padding: const EdgeInsets.only(top: ReaderMetrics.translationGap),
                          child: Text(text, style: metrics.translation.on(c.t2)),
                        ),
                ),
              ),
            ),
          ),
        if (hasDivider)
          Positioned(
            left: metrics.gutter,
            right: metrics.gutter,
            bottom: 0,
            child: const Hairline(),
          ),
      ],
    );
  }
}

/// Covers a translation while its meaning is being guessed (design spec,
/// section 8). It keeps the height of the text, and all of it can be tapped.
class TranslationVeil extends StatelessWidget {
  const TranslationVeil({
    super.key,
    required this.height,
    required this.lineHeight,
    required this.onTap,
  });

  final double height;

  /// The label stands on the first line of the hidden text.
  final double lineHeight;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Tappable.builder(
      onTap: onTap,
      semanticLabel: 'Translation hidden while you guess. Show',
      builder: (context, state) => Container(
        width: double.infinity,
        height: height,
        alignment: Alignment.topLeft,
        padding: const EdgeInsets.fromLTRB(14, AyahFoot._above, 14, 0),
        decoration: BoxDecoration(
          color: state.active ? c.sunkenActive : c.sunken,
          borderRadius: BorderRadius.circular(AppRadius.control),
        ),
        child: SizedBox(
          height: lineHeight,
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Translation hidden while you guess',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.note.copyWith(fontStyle: FontStyle.italic).on(c.t3),
                ),
              ),
              const SizedBox(width: 12),
              Underlined(
                color: state.active ? c.t1 : c.outline,
                child: Text('Show', style: AppType.action.on(c.t1)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
