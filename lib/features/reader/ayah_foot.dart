import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../l10n/l10n.dart';
import '../../ui/theme/theme.dart';
import '../../ui/widgets/widgets.dart';
import '../word/swap.dart';
import 'reader_metrics.dart';
import 'reader_rows.dart';

/// The end of an ayah: its translation or the veil over it, the link to its
/// tafsir, and the line to the next ayah.
///
/// The link stands at the right in the space the ayah has below it anyway, so
/// it takes no room. While the translation is veiled it is away: the tafsir
/// would give the answer as well, and the veil stands in its place.
class AyahFoot extends StatelessWidget {
  const AyahFoot(
    this.row, {
    super.key,
    required this.metrics,
    required this.hidden,
    required this.hasDivider,
    required this.onShow,
    required this.onTafsir,
  });

  final FootRow row;
  final ReaderMetrics metrics;

  /// Whether the translation would give the answer away (spec, section 8).
  final bool hidden;

  /// Whether to draw the line to the next ayah; its place is kept.
  final bool hasDivider;

  /// "Show" on the veil.
  final VoidCallback onShow;
  final VoidCallback onTafsir;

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
        if (text == null || !hidden)
          Positioned(
            right: metrics.gutter - _TafsirLink._padding,
            bottom: row.hasDivider ? 1 : 0,
            child: _TafsirLink(ayah: row.ayah, space: row.spaceBelow, onTap: onTafsir),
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

/// "Tafsir", quiet as the number of the ayah. Its target reaches up over the
/// end of the translation, which takes no taps.
class _TafsirLink extends StatelessWidget {
  const _TafsirLink({required this.ayah, required this.space, required this.onTap});

  static const double _padding = 10;

  final int ayah;

  /// The height of the empty strip at the foot of the ayah, in the middle of
  /// which the word stands.
  final double space;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Tappable.builder(
      onTap: onTap,
      semanticLabel: l10n.links.openTafsir(ayah),
      builder: (context, state) => Container(
        height: AppSpace.minTarget,
        constraints: const BoxConstraints(minWidth: AppSpace.minTarget),
        padding: const EdgeInsets.symmetric(horizontal: _padding),
        alignment: Alignment.bottomRight,
        child: SizedBox(
          height: space,
          child: Center(
            widthFactor: 1,
            child: Text(
              l10n.links.tafsir,
              softWrap: false,
              style: AppType.gloss.weight(500).on(state.active ? c.t1 : c.t3),
            ),
          ),
        ),
      ),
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
      semanticLabel: l10n.reader.showHiddenTranslation,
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
                  l10n.reader.translationHidden,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  // Bangla has no italic.
                  style: AppType.note
                      .copyWith(
                        fontStyle: appLanguage.value == AppLanguage.bn ? null : FontStyle.italic,
                      )
                      .on(c.t3),
                ),
              ),
              const SizedBox(width: 12),
              Underlined(
                color: state.active ? c.t1 : c.outline,
                child: Text(l10n.common.show, style: AppType.action.on(c.t1)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
