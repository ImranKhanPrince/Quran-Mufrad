import 'package:flutter/widgets.dart';

import '../../ui/theme/theme.dart';
import '../../ui/widgets/widgets.dart';

/// The widest the text of Settings gets, gutters not included.
const double settingsColumnWidth = 560;

/// One group of Settings: 16 above and below, a divider on top and an
/// optional label 8 above the first row.
class SettingsSection extends StatelessWidget {
  const SettingsSection({super.key, this.label, this.first = false, required this.children});

  final String? label;

  /// The first section sits right under the page title, without a divider.
  final bool first;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final label = this.label;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!first) const Hairline(),
        Padding(
          padding: EdgeInsets.only(top: first ? 0 : AppSpace.s16, bottom: AppSpace.s16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (label != null) ...[
                Semantics(
                  header: true,
                  child: Text(label, style: AppType.label.on(AppColors.of(context).t3)),
                ),
                const SizedBox(height: AppSpace.s8),
              ],
              ...children,
            ],
          ),
        ),
      ],
    );
  }
}

/// A title with an optional second line under it.
class SettingsText extends StatelessWidget {
  const SettingsText(this.title, {super.key, this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final subtitle = this.subtitle;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: AppType.body.on(c.t1)),
        if (subtitle != null) Text(subtitle, style: AppType.meta.on(c.t3)),
      ],
    );
  }
}

/// A tappable row, at least 48 high: text on the left, [trailing] on the right.
class SettingsRow extends StatelessWidget {
  const SettingsRow({
    super.key,
    required this.title,
    this.subtitle,
    required this.trailing,
    required this.onTap,
    this.toggled,
  });

  final String title;
  final String? subtitle;
  final Widget trailing;
  final VoidCallback onTap;

  /// Set for a switch row, so that screen readers say on or off.
  final bool? toggled;

  @override
  Widget build(BuildContext context) => Tappable(
    onTap: onTap,
    toggled: toggled,
    isButton: toggled == null,
    outset: const EdgeInsets.symmetric(horizontal: AppSpace.s12),
    child: ConstrainedBox(
      constraints: BoxConstraints(minHeight: scaled(context, 48)),
      child: Row(
        children: [
          Expanded(child: SettingsText(title, subtitle: subtitle)),
          const SizedBox(width: AppSpace.s16),
          trailing,
        ],
      ),
    ),
  );
}
