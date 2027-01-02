import 'package:flutter/widgets.dart';

import '../../l10n/l10n.dart';
import '../theme/theme.dart';
import 'app_icon.dart';
import 'tappable.dart';

/// The link back at the top of a page, named after where it leads. 44 high;
/// the chevron has 6 of air inside its box.
class BackLink extends StatelessWidget {
  /// Back to the place that [label] names, in the language that is on.
  const BackLink(String this.label, {super.key, this.onTap}) : shown = null;

  /// The way back without a name: "Back". [shown] is a shorter word for it
  /// where that does not fit; screen readers still hear "Back".
  const BackLink.plain({super.key, this.onTap, this.shown}) : label = null;

  /// Null for the plain way back.
  final String? label;

  /// What the plain way back shows, if not "Back".
  final String? shown;

  /// Without it the link closes the page it is on, also while a word sheet
  /// is open there.
  final VoidCallback? onTap;

  static void _pop(BuildContext context) {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final label = this.label;
    return Tappable.builder(
      onTap: onTap ?? () => _pop(context),
      radius: AppRadius.row,
      focusOffset: 0,
      semanticLabel: label == null ? l10n.common.back : l10n.common.backTo(label),
      builder: (context, state) {
        final color = state.active ? c.t1 : c.t2;
        return SizedBox(
          height: scaled(context, AppSpace.minTarget),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppIcon(AppIcons.chevronLeft, color: color),
              const SizedBox(width: AppSpace.s6),
              Text(label ?? shown ?? l10n.common.back, style: AppType.barAction.on(color)),
              const SizedBox(width: AppSpace.s6),
            ],
          ),
        );
      },
    );
  }
}
