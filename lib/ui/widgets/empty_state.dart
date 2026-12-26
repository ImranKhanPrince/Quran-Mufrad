import 'package:flutter/widgets.dart';

import '../theme/theme.dart';
import 'balanced_text.dart';
import 'buttons.dart';

/// One centred sentence and at most one action (design spec 9.3).
///
/// ```dart
/// EmptyState('No words match.', action: 'Clear filters', onAction: clear)
/// ```
class EmptyState extends StatelessWidget {
  const EmptyState(this.text, {super.key, this.action, this.onAction});

  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final action = this.action;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              BalancedText(text, style: AppType.rowTitle.on(AppColors.of(context).t2)),
              if (action != null) ...[
                const SizedBox(height: 16),
                TextLink(action, onTap: onAction),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
