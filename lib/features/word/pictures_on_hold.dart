import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../core/core.dart';
import '../../l10n/l10n.dart';
import '../../ui/shell/shell.dart';
import '../../ui/widgets/widgets.dart';

/// A meaning that opens pictures of it in the browser when it is pressed long.
///
/// What stands [below] it may reach up over it, as the note of the word does:
/// a tap there is still for the note, and only the long press is taken from it,
/// where it is on the meaning itself.
class PicturesOnHold extends StatefulWidget {
  const PicturesOnHold({super.key, required this.search, required this.meaning, this.below});

  /// What to search for, as `Lemma.glossEn` has it.
  final String search;
  final Widget meaning;
  final Widget? below;

  @override
  State<PicturesOnHold> createState() => _PicturesOnHoldState();
}

class _PicturesOnHoldState extends State<PicturesOnHold> {
  final GlobalKey _meaning = GlobalKey();

  bool _onMeaning(Offset global) {
    final box = _meaning.currentContext?.findRenderObject();
    return box is RenderBox && box.hasSize && box.size.contains(box.globalToLocal(global));
  }

  Future<void> _open() async {
    unawaited(HapticFeedback.lightImpact());
    final opened = await openLink(pictureSearch(widget.search));
    if (!opened && mounted) UndoBar.tell(context, () => l10n.links.noBrowser);
  }

  @override
  Widget build(BuildContext context) {
    // Only Android has a name for the long press itself; elsewhere a hint says
    // the same as a sentence.
    final named = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    return RawGestureDetector(
      behavior: HitTestBehavior.translucent,
      excludeFromSemantics: true,
      gestures: {
        _MeaningHold: GestureRecognizerFactoryWithHandlers<_MeaningHold>(
          () => _MeaningHold(debugOwner: this),
          (hold) => hold
            ..accepts = _onMeaning
            ..onLongPress = _open,
        ),
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // High enough for who finds it by touch with a screen reader.
          HitArea(
            child: Semantics(
              hint: named ? null : l10n.links.picturesHint,
              onLongPressHint: named ? l10n.links.picturesAction : null,
              onLongPress: _open,
              child: KeyedSubtree(key: _meaning, child: widget.meaning),
            ),
          ),
          ?widget.below,
        ],
      ),
    );
  }
}

/// A long press that begins only on the meaning.
class _MeaningHold extends LongPressGestureRecognizer {
  _MeaningHold({super.debugOwner});

  bool Function(Offset global)? accepts;

  @override
  bool isPointerAllowed(PointerDownEvent event) =>
      accepts!(event.position) && super.isPointerAllowed(event);
}
