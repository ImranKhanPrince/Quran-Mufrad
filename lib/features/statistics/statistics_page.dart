import 'package:flutter/widgets.dart';

import '../../l10n/l10n.dart';
import '../../ui/shell/shell.dart';
import '../../ui/theme/theme.dart';
import '../../ui/widgets/widgets.dart';

/// Statistics, opened from the revise start screen: its title and the way
/// back, nothing else yet. Filled by package E.
class StatisticsPage extends StatelessWidget {
  const StatisticsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final gutter = WindowClass.of(context).isCompact ? AppSpace.s20 : AppSpace.s40;
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: gutter),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Transform.translate(
              offset: const Offset(-6, 0), // the chevron has 6 of air inside its box
              child: SizedBox(
                height: scaled(context, 48),
                child: Align(alignment: Alignment.centerLeft, child: BackLink(l10n.common.revise)),
              ),
            ),
            const SizedBox(height: AppSpace.s4),
            Semantics(
              header: true,
              child: Text(l10n.statistics.title, style: AppType.title.on(AppColors.of(context).t1)),
            ),
          ],
        ),
      ),
    );
  }
}
