import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../core/core.dart';
import '../../l10n/l10n.dart';
import '../../ui/shell/shell.dart';
import '../../ui/theme/theme.dart';
import '../../ui/widgets/widgets.dart';
import '../word/know_rows.dart' show textWidth;

/// The bar above the text: which surah this is, and the switches for
/// translations and glosses (design spec 7.2).
class ReaderBar extends StatelessWidget {
  const ReaderBar({
    super.key,
    required this.surah,
    required this.settings,
    required this.gutter,
    required this.isCut,
    this.isVisit = false,
    required this.onSurahs,
    required this.onTranslation,
    required this.onGloss,
  });

  final SurahMeta surah;
  final Settings settings;

  /// Side padding of the text below.
  final double gutter;

  /// Shows a link back to where the user came from, which closes the page.
  final bool isVisit;

  /// Whether text is cut off under the bar. On a phone the line appears only
  /// then.
  final ValueListenable<bool> isCut;

  /// Opens the surah list; null where the list is always open.
  final VoidCallback? onSurahs;
  final VoidCallback onTranslation;
  final VoidCallback onGloss;

  /// Inside each toggle, on both sides of its word.
  static const double _togglePadding = 10;

  /// Whether the way back of a visit can have its whole word in a bar [width]
  /// wide and leave the surah's number and some of its name in view. The short
  /// word is the same in English.
  bool _backFits(BuildContext context, double width) {
    double text(String text, TextStyle style) => textWidth(context, text, style);
    final toggles = [
      l10n.common.translation,
      l10n.reader.gloss,
    ].fold(0.0, (sum, label) => sum + text(label, AppType.action) + 2 * _togglePadding);
    // Chevrons, gaps and the air inside the way back.
    const fixed = 22 + 6 + 6 + 2 + 7 + 7 + 22.0;
    final back = text(l10n.common.back, AppType.barAction);
    final number = text(l10n.common.number(surah.number), AppType.bar.weight(400));
    return width - toggles - fixed - back - number >= math.min(56, text(surah.name, AppType.bar));
  }

  @override
  Widget build(BuildContext context) {
    final window = WindowClass.of(context);
    return Stack(
      children: [
        Container(
          height: scaled(context, window.isCompact ? 52 : 56).roundToDouble(),
          padding: EdgeInsets.only(left: gutter, right: gutter - _togglePadding),
          child: LayoutBuilder(
            builder: (context, box) => Row(
              children: [
                if (isVisit) ...[
                  // The chevron has 6 of air inside its box.
                  Transform.translate(
                    offset: const Offset(-6, 0),
                    child: BackLink.plain(
                      shown: _backFits(context, box.maxWidth) ? null : l10n.common.backShort,
                    ),
                  ),
                  SizedBox(width: window.isCompact ? AppSpace.s2 : AppSpace.s10),
                ],
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: _SurahName(surah: surah, onTap: onSurahs),
                  ),
                ),
                _Toggle(
                  l10n.common.translation,
                  on: settings.showTranslation,
                  onTap: onTranslation,
                ),
                _Toggle(l10n.reader.gloss, on: settings.showGloss, onTap: onGloss),
              ],
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: window.isCompact
              ? ValueListenableBuilder(
                  valueListenable: isCut,
                  builder: (context, cut, line) => Visibility(visible: cut, child: line!),
                  child: const Hairline(),
                )
              : const Hairline(),
        ),
      ],
    );
  }
}

class _SurahName extends StatelessWidget {
  const _SurahName({required this.surah, required this.onTap});

  final SurahMeta surah;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final button = onTap != null;
    final name = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(l10n.common.number(surah.number), style: AppType.bar.weight(400).on(c.t3)),
        const SizedBox(width: 7),
        Flexible(
          child: Text(
            surah.name,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            // Room for descenders, which the line height of 1 cuts at the "…".
            style: AppType.bar.copyWith(height: math.max(1.3, AppType.bar.height!)),
          ),
        ),
        if (button) ...[
          const SizedBox(width: 7),
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: AppIcon(AppIcons.chevronDown, color: c.t3),
          ),
        ],
      ],
    );
    if (button) {
      return Tappable.builder(
        onTap: onTap,
        radius: AppRadius.row,
        semanticLabel: l10n.reader.chooseSurah(surah.number, surah.name),
        builder: (context, _) => SizedBox(height: AppSpace.minTarget, child: name),
      );
    }
    return Row(
      children: [
        Flexible(child: name),
        const SizedBox(width: 14),
        Flexible(
          child: Text(
            l10n.reader.surahFacts(surah.meaning, surah.ayahCount),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppType.meta.on(c.t3),
          ),
        ),
      ],
    );
  }
}

/// A word that is underlined while its setting is on.
class _Toggle extends StatelessWidget {
  const _Toggle(this.label, {required this.on, required this.onTap});

  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Tappable.builder(
      onTap: onTap,
      radius: AppRadius.row,
      focusOffset: -4,
      isButton: false,
      toggled: on,
      semanticLabel: label,
      builder: (context, state) => Container(
        height: AppSpace.minTarget,
        padding: const EdgeInsets.symmetric(horizontal: ReaderBar._togglePadding),
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 2),
            IntrinsicWidth(
              child: Column(
                children: [
                  Text(
                    label,
                    softWrap: false,
                    style: AppType.action.on(on || state.active ? c.t1 : c.t3),
                  ),
                  Container(height: 2, color: on ? c.gold : null),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
