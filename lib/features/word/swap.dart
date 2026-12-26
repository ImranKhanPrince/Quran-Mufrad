import 'package:flutter/widgets.dart';

import '../../ui/theme/theme.dart';

/// Cross-fades to [child] when its key changes. The size is always that of
/// the new child; the old one fades out on top and takes no touches.
class CrossFade extends StatelessWidget {
  const CrossFade({super.key, required this.motion, required this.child});

  final Motion motion;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: motion.of(context),
    switchInCurve: motion.curve,
    switchOutCurve: motion.curve.flipped,
    layoutBuilder: (current, previous) => Stack(
      clipBehavior: Clip.none,
      children: [
        for (final old in previous)
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: IgnorePointer(child: ExcludeSemantics(child: old)),
          ),
        ?current,
      ],
    ),
    child: child,
  );
}

/// A place in the panel that is locked or veiled until [shown] (spec 6,
/// "Reveal an answer"): the two cross-fade while the height moves along.
class RevealSwitch extends StatelessWidget {
  const RevealSwitch({super.key, required this.shown, required this.hidden, required this.child});

  final bool shown;
  final Widget hidden;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedSize(
    duration: AppMotion.reveal.of(context),
    curve: AppMotion.reveal.curve,
    alignment: Alignment.topCenter,
    clipBehavior: Clip.none,
    child: CrossFade(
      motion: AppMotion.reveal,
      child: KeyedSubtree(
        key: ValueKey(shown),
        child: SizedBox(width: double.infinity, child: shown ? child : hidden),
      ),
    ),
  );
}
