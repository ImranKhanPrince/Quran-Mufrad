import 'package:flutter/widgets.dart';

import '../theme/theme.dart';

/// A 1px line between items or panes. [Hairline.vertical] for panes. Pass
/// `AppColors.border` as [color] for the lines between family groups.
class Hairline extends StatelessWidget {
  const Hairline({super.key, this.color}) : _vertical = false;
  const Hairline.vertical({super.key, this.color}) : _vertical = true;

  /// Defaults to `AppColors.divider`.
  final Color? color;
  final bool _vertical;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: _vertical ? 1 : double.infinity,
    height: _vertical ? double.infinity : 1,
    child: ColoredBox(color: color ?? AppColors.of(context).divider),
  );
}
