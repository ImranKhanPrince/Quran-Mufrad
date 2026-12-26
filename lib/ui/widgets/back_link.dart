import 'package:flutter/widgets.dart';

import '../theme/theme.dart';
import 'app_icon.dart';
import 'tappable.dart';

/// The link back at the top of a page, named after where it leads. 44 high;
/// the chevron has 6 of air inside its box.
class BackLink extends StatelessWidget {
  const BackLink(this.label, {super.key, this.onTap});

  final String label;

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
    return Tappable.builder(
      onTap: onTap ?? () => _pop(context),
      radius: AppRadius.row,
      focusOffset: 0,
      semanticLabel: label == 'Back' ? label : 'Back to $label',
      builder: (context, state) {
        final color = state.active ? c.t1 : c.t2;
        return SizedBox(
          height: scaled(context, AppSpace.minTarget),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppIcon(AppIcons.chevronLeft, color: color),
              const SizedBox(width: AppSpace.s6),
              Text(label, style: AppType.barAction.on(color)),
              const SizedBox(width: AppSpace.s6),
            ],
          ),
        );
      },
    );
  }
}
