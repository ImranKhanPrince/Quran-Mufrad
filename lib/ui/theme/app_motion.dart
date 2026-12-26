import 'package:flutter/widgets.dart';

/// How long one kind of change takes, and its curve.
@immutable
class Motion {
  const Motion(this.milliseconds, this.curve);

  final int milliseconds;
  final Curve curve;

  /// The duration to use here: zero when the system asks for no animations.
  Duration of(BuildContext context) => MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : Duration(milliseconds: milliseconds);
}

/// Every animation of the app (design spec, section 6).
///
/// ```dart
/// AnimatedOpacity(
///   duration: AppMotion.reveal.of(context),
///   curve: AppMotion.reveal.curve,
///   …)
/// ```
abstract final class AppMotion {
  static const Motion sheetOpen = Motion(220, Curves.easeOutCubic);
  static const Motion sheetClose = Motion(180, Curves.easeInCubic);

  /// Background of a newly selected word. The old one disappears at once.
  static const Motion select = Motion(120, Curves.easeOut);

  /// Cross-fade to another word in an open panel.
  static const Motion swapWord = Motion(120, Curves.easeOut);

  /// Veil out, answer in, row height.
  static const Motion reveal = Motion(160, Curves.easeOutCubic);

  /// Flag set or cleared: tint fades, dash grows into bar.
  static const Motion flag = Motion(160, Curves.easeOutCubic);

  /// Mark fades in on collecting.
  static const Motion collect = Motion(180, Curves.easeOut);

  /// Bars cross-fade to the remembered line.
  static const Motion remember = Motion(220, Curves.easeInOutCubic);

  /// Flashcard answer fades in and rises [cardRise].
  static const Motion cardReveal = Motion(200, Curves.easeOutCubic);
  static const double cardRise = 8;

  static const Motion nextCard = Motion(160, Curves.easeOut);
  static const Motion undoBar = Motion(160, Curves.easeOut);

  /// How long the undo bar stays.
  static const Duration undoStay = Duration(seconds: 6);

  /// Small state changes of a control (switch knob) and dialogs.
  static const Motion control = Motion(120, Curves.easeOut);
}
