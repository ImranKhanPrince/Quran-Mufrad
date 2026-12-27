import 'package:flutter/material.dart';

import '../../core/core.dart' show Flag;

/// Every colour of the app (design spec, section 2).
///
/// The brand colours are those of the logo (docs/design/logo-source.png): the
/// deep green of its tile, its gold and its cream. The green is for controls
/// and gold for thin lines and rings; neither is ever a word mark.
///
/// ```dart
/// final c = AppColors.of(context);
/// ColoredBox(color: c.sunken)
/// ```
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors._({
    required this.brightness,
    required this.bg,
    required this.surface,
    required this.sunken,
    required this.sunken2,
    required this.divider,
    required this.border,
    required this.outline,
    required this.t1,
    required this.t2,
    required this.t3,
    required this.mark,
    required this.accent,
    required this.onAccent,
    required this.gold,
    required this.root,
    required this.family,
    required this.meaning,
    required this.rootText,
    required this.familyText,
    required this.meaningText,
    required this.rootTint,
    required this.familyTint,
    required this.meaningTint,
    required this.danger,
  });

  static const AppColors light = AppColors._(
    brightness: Brightness.light,
    bg: Color(0xFFFAF7F0),
    surface: Color(0xFFFFFEFB),
    sunken: Color(0xFFF2EDE3),
    sunken2: Color(0xFFE8E1D3),
    divider: Color(0xFFE6E0D4),
    border: Color(0xFFCCC5B6),
    outline: Color(0xFF8C8677),
    t1: Color(0xFF1F1B15),
    t2: Color(0xFF544E43),
    t3: Color(0xFF6B6558),
    mark: Color(0xFF7A7365),
    accent: Color(0xFF0C3B26),
    onAccent: Color(0xFFF8E8C3),
    gold: Color(0xFF92741F),
    root: Color(0xFFBF5B0B),
    family: Color(0xFF5D58C9),
    meaning: Color(0xFF0E8468),
    rootText: Color(0xFF8F4106),
    familyText: Color(0xFF4A45B5),
    meaningText: Color(0xFF0A6450),
    rootTint: Color(0xFFF8E8D8),
    familyTint: Color(0xFFE9E8F8),
    meaningTint: Color(0xFFD9EEE6),
    danger: Color(0xFFA8362A),
  );

  static const AppColors dark = AppColors._(
    brightness: Brightness.dark,
    bg: Color(0xFF0B1912),
    surface: Color(0xFF112119),
    sunken: Color(0xFF1B2D23),
    sunken2: Color(0xFF283D31),
    divider: Color(0xFF1E3027),
    border: Color(0xFF3A5246),
    outline: Color(0xFF718A7B),
    t1: Color(0xFFF0EADD),
    t2: Color(0xFFBDB5A5),
    t3: Color(0xFF9F9788),
    mark: Color(0xFF969080),
    accent: Color(0xFFF8E8C3),
    onAccent: Color(0xFF0A2A1B),
    gold: Color(0xFFEBC97C),
    root: Color(0xFFE59A5B),
    family: Color(0xFFA7A3F2),
    meaning: Color(0xFF4CC2A0),
    rootText: Color(0xFFEDAA72),
    familyText: Color(0xFFB9B6F5),
    meaningText: Color(0xFF62CDAE),
    rootTint: Color(0xFF3A2919),
    familyTint: Color(0xFF2B2948),
    meaningTint: Color(0xFF12443C),
    danger: Color(0xFFE5786B),
  );

  /// The colours of the current theme.
  static AppColors of(BuildContext context) => Theme.of(context).extension<AppColors>()!;

  final Brightness brightness;

  /// App background, navigation, reader.
  final Color bg;

  /// Word panel, sheet, dialogs, selected segment in the light theme.
  final Color surface;

  /// Fields, veils, quiet buttons, selected rows; hover and pressed.
  final Color sunken;

  /// Selected word, flashcard target, selected segment in the dark theme.
  /// Never put [t3] text on it.
  final Color sunken2;

  /// 1px lines between items and panes.
  final Color divider;

  /// Outlined buttons, chips, sheet top line, grabber.
  final Color border;

  /// "Not yet" toggles and grade buttons, switch off, link underline.
  final Color outline;

  /// Quran text and primary text.
  final Color t1;

  /// Translation, notes, glosses, uncollected lemmas.
  final Color t2;

  /// Labels, counts, ayah marks, inactive navigation.
  final Color t3;

  /// Not-yet dashes and the remembered line only.
  final Color mark;

  /// Primary button, selected chip, switch on, undo bar: the logo's green in
  /// the light theme, its cream in the dark one.
  final Color accent;

  /// Text on [accent].
  final Color onAccent;

  /// The mark of the chosen tab, the progress line and the focus ring. Lines
  /// and rings only: never text, never a fill behind text, never a word mark.
  final Color gold;

  /// Bars of the three flags. Never use these for words.
  final Color root;
  final Color family;
  final Color meaning;

  /// Text and check on the matching tint.
  final Color rootText;
  final Color familyText;
  final Color meaningText;

  /// Fill of a flag toggle or grade button that is on.
  final Color rootTint;
  final Color familyTint;
  final Color meaningTint;

  /// Text of a destructive confirm button only.
  final Color danger;

  bool get isDark => brightness == Brightness.dark;

  /// The bar colour of [flag].
  Color flag(Flag flag) => switch (flag) {
    Flag.root => root,
    Flag.family => family,
    Flag.meaning => meaning,
  };

  /// Text and check colour on [flagTint].
  Color flagText(Flag flag) => switch (flag) {
    Flag.root => rootText,
    Flag.family => familyText,
    Flag.meaning => meaningText,
  };

  /// Fill of a control whose [flag] is on.
  Color flagTint(Flag flag) => switch (flag) {
    Flag.root => rootTint,
    Flag.family => familyTint,
    Flag.meaning => meaningTint,
  };

  /// Fill of the selected segment in a segmented control.
  Color get selectedSegment => isDark ? sunken2 : surface;

  /// Hover and pressed fill of things that are already [sunken].
  Color get sunkenActive => Color.lerp(sunken, sunken2, 0.5)!;

  /// Hover and pressed fill of things that are [accent].
  Color get accentActive => accent.withValues(alpha: 0.88);

  /// Behind a modal dialog.
  Color get scrim => Color(isDark ? 0x99000000 : 0x521F1B15);

  /// The only elevation in the app: the phone sheet in the light theme.
  List<BoxShadow> get sheetShadow => isDark
      ? const []
      : const [BoxShadow(offset: Offset(0, -8), blurRadius: 24, color: Color(0x1A1F1B15))];

  /// The palette is fixed: there is nothing to override.
  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(AppColors? other, double t) => other == null || t < 0.5 ? this : other;
}
