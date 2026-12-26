import 'package:flutter/widgets.dart';

import '../../ui/theme/theme.dart';
import '../../ui/widgets/widgets.dart';

/// "9 words are ready" and the sentence under it, centred.
class ReviseHeadline extends StatelessWidget {
  const ReviseHeadline(this.headline, {super.key, this.explanation});

  /// 15.5 / 23, between `body` and `translation`.
  static final TextStyle _explanation = AppType.body
      .weight(400)
      .copyWith(fontSize: 15.5, height: 23 / 15.5);

  final String headline;
  final String? explanation;

  @override
  Widget build(BuildContext context) {
    final explanation = this.explanation;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          header: true,
          child: Text(headline, style: AppType.headline, textAlign: TextAlign.center),
        ),
        if (explanation != null) ...[
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: scaled(context, 280)),
            child: BalancedText(explanation, style: _explanation.on(AppColors.of(context).t2)),
          ),
        ],
      ],
    );
  }
}

/// Centres [child] in the height it is given and scrolls when that is not
/// enough.
class CentredScroll extends StatelessWidget {
  const CentredScroll({super.key, required this.padding, required this.child});

  final EdgeInsets padding;
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => SingleChildScrollView(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: constraints.maxHeight,
          minWidth: constraints.maxWidth,
        ),
        child: Padding(
          padding: padding,
          child: Center(child: child),
        ),
      ),
    ),
  );
}
