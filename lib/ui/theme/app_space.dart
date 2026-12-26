/// Space steps (design spec, section 5).
abstract final class AppSpace {
  static const double s2 = 2;
  static const double s4 = 4;
  static const double s6 = 6;
  static const double s8 = 8;
  static const double s10 = 10;
  static const double s12 = 12;
  static const double s16 = 16;
  static const double s20 = 20;
  static const double s24 = 24;
  static const double s28 = 28;
  static const double s40 = 40;
  static const double s48 = 48;

  /// The smallest touch target, in both directions.
  static const double minTarget = 44;
}

/// Corner radii (design spec, section 5).
abstract final class AppRadius {
  /// Flag bars.
  static const double bar = 2;

  /// Selected segment.
  static const double segment = 9;

  /// Selected word, selected row, current form.
  static const double row = 10;

  /// Buttons, fields, veils, toggles, grade buttons, undo bar.
  static const double control = 12;

  static const double dialog = 16;
  static const double chip = 18;

  /// Top corners of the word sheet.
  static const double sheet = 20;
}
