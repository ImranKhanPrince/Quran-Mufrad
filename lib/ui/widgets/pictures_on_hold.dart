import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart' show Tooltip, TooltipTriggerMode;
import 'package:flutter/widgets.dart';

import '../../core/core.dart' show openLink, pictureSearch;
import '../../l10n/l10n.dart';
import '../shell/undo_bar.dart' show UndoBar;
import '../theme/theme.dart';
import 'haptics.dart';
import 'hit_area.dart';

/// A meaning that opens pictures of it in the browser when it is pressed long:
/// in the word panel and on the flashcard. A mouse that rests on it is told so.
///
/// What stands [below] it may reach up over it, as the note of the word does:
/// a tap there is still for the note, and only the long press is taken from it,
/// where it is on the meaning itself.
class PicturesOnHold extends StatefulWidget {
  const PicturesOnHold({
    super.key,
    required this.search,
    required this.meaning,
    this.below,
    this.enabled = true,
  });

  /// What to search for, as `Lemma.glossEn` has it. Nothing is searched for
  /// while it is empty.
  final String search;
  final Widget meaning;
  final Widget? below;

  /// Off while the meaning is not to be seen, as on the front of a card.
  final bool enabled;

  @override
  State<PicturesOnHold> createState() => _PicturesOnHoldState();
}

class _PicturesOnHoldState extends State<PicturesOnHold> {
  final GlobalKey _meaning = GlobalKey();

  bool get _held => widget.enabled && widget.search.trim().isNotEmpty;

  /// Whether [global] is on the meaning. What stands below may reach up over
  /// it, so this cannot be asked of the meaning's own hit test.
  bool _onMeaning(Offset global) {
    final box = _meaning.currentContext?.findRenderObject();
    return box is RenderBox && box.hasSize && box.size.contains(box.globalToLocal(global));
  }

  Future<void> _open() async {
    Haptics.touch();
    final opened = await openLink(pictureSearch(widget.search));
    if (!opened && mounted) UndoBar.tell(context, () => l10n.links.noBrowser);
  }

  @override
  Widget build(BuildContext context) {
    final held = _held;
    final c = AppColors.of(context);
    // Only Android has a name for the long press itself; elsewhere a hint says
    // the same as a sentence.
    final named = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    return RawGestureDetector(
      behavior: HitTestBehavior.translucent,
      excludeFromSemantics: true, // the meaning says it
      gestures: {
        if (held)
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
              hint: held && !named ? l10n.links.picturesHint : null,
              onLongPressHint: held && named ? l10n.links.picturesAction : null,
              onLongPress: held ? _open : null,
              // For the mouse only: a touch has the hint of the long press.
              child: Tooltip(
                message: held ? l10n.links.pictures : '',
                triggerMode: TooltipTriggerMode.manual,
                excludeFromSemantics: true,
                waitDuration: const Duration(milliseconds: 500),
                decoration: BoxDecoration(
                  color: c.accent,
                  borderRadius: BorderRadius.circular(AppRadius.row),
                ),
                textStyle: AppType.meta.on(c.onAccent),
                child: KeyedSubtree(key: _meaning, child: widget.meaning),
              ),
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
