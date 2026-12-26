import 'package:flutter/widgets.dart';

import '../../ui/theme/theme.dart';

/// Slides [child] in from the right over whatever is below it, with the
/// timing of the word sheet. [child] exists only while it can be seen.
class SlideOver extends StatefulWidget {
  const SlideOver({super.key, required this.isOpen, required this.child});

  final bool isOpen;
  final Widget child;

  @override
  State<SlideOver> createState() => _SlideOverState();
}

class _SlideOverState extends State<SlideOver> with SingleTickerProviderStateMixin {
  late final AnimationController _slide = AnimationController(
    vsync: this,
    value: widget.isOpen ? 1 : 0,
  );
  late final Animation<Offset> _position = CurvedAnimation(
    parent: _slide,
    curve: AppMotion.sheetOpen.curve,
    reverseCurve: AppMotion.sheetClose.curve.flipped,
  ).drive(Tween(begin: const Offset(1, 0), end: Offset.zero));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _slide
      ..duration = AppMotion.sheetOpen.of(context)
      ..reverseDuration = AppMotion.sheetClose.of(context);
  }

  @override
  void didUpdateWidget(SlideOver old) {
    super.didUpdateWidget(old);
    if (widget.isOpen != old.isOpen) widget.isOpen ? _slide.forward() : _slide.reverse();
  }

  @override
  void dispose() {
    _slide.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _slide,
    builder: (context, child) => _slide.isDismissed
        ? const SizedBox.shrink()
        : IgnorePointer(ignoring: !widget.isOpen, child: child),
    child: ClipRect(
      child: SlideTransition(position: _position, child: widget.child),
    ),
  );
}
