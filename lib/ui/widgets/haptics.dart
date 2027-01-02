import 'dart:async';

import 'package:flutter/services.dart';

/// The three touches the phone gives back (design spec, section 6).
///
/// They need no permission and follow the phone's own setting for touch
/// feedback, so the app has no setting of its own for them. They stay when
/// animations are off. On the web Flutter hands them to the browser, and a
/// browser that cannot vibrate does nothing.
///
/// Call them in the tap callbacks of widgets, never in a model, so that keys
/// and the tests of the models stay silent.
abstract final class Haptics {
  /// A choice switched on or off: a grade button, "All three", "Clear".
  static void tick() => unawaited(HapticFeedback.selectionClick());

  /// Something opens: "Reveal", the summary, the pictures of a meaning.
  static void touch() => unawaited(HapticFeedback.lightImpact());

  /// Something is settled: the tap that fills a step, "Mark remembered".
  static void done() => unawaited(HapticFeedback.mediumImpact());
}
