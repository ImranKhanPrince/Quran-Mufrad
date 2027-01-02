import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/l10n.dart' show AppLanguage, appLanguage;
import 'app_colors.dart';
import 'app_type.dart';

/// The two [ThemeData]s. Material supplies only plumbing (routes, text
/// selection, scrolling); nothing in the app uses its look.
abstract final class AppThemes {
  static final Map<(AppLanguage, Brightness), ThemeData> _made = {};

  // One for each language, because the text styles differ.
  static ThemeData get light => of(Brightness.light);
  static ThemeData get dark => of(Brightness.dark);

  static ThemeData of(Brightness brightness) => _made[(appLanguage.value, brightness)] ??= _build(
    brightness == Brightness.dark ? AppColors.dark : AppColors.light,
  );

  /// Transparent system bars with icons that contrast with the theme.
  static SystemUiOverlayStyle systemBars(Brightness brightness) {
    final icons = brightness == Brightness.dark ? Brightness.light : Brightness.dark;
    return SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarBrightness: brightness,
      statusBarIconBrightness: icons,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarIconBrightness: icons,
      systemNavigationBarContrastEnforced: false,
      systemStatusBarContrastEnforced: false,
    );
  }

  static ThemeData _build(AppColors c) {
    final body = AppType.body.weight(400).on(c.t1);
    return ThemeData(
      brightness: c.brightness,
      colorScheme: ColorScheme(
        brightness: c.brightness,
        primary: c.accent,
        onPrimary: c.onAccent,
        secondary: c.accent,
        onSecondary: c.onAccent,
        error: c.danger,
        onError: c.surface,
        surface: c.bg,
        onSurface: c.t1,
        surfaceTint: Colors.transparent,
        outline: c.outline,
        outlineVariant: c.divider,
      ),
      extensions: [c],
      fontFamily: AppType.sans,
      fontFamilyFallback: const [AppType.banglaSans],
      textTheme: TextTheme(
        titleLarge: AppType.title.on(c.t1),
        titleMedium: AppType.rowTitle.on(c.t1),
        bodyLarge: body,
        bodyMedium: body,
        bodySmall: AppType.meta.on(c.t3),
        labelLarge: AppType.button.on(c.t1),
      ),
      scaffoldBackgroundColor: c.bg,
      canvasColor: c.bg,
      dividerColor: c.divider,
      splashFactory: NoSplash.splashFactory,
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      hoverColor: Colors.transparent,
      focusColor: Colors.transparent,
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: c.t1,
        selectionColor: c.sunken2,
        selectionHandleColor: c.t1,
      ),
      scrollbarTheme: ScrollbarThemeData(
        thickness: const WidgetStatePropertyAll(6),
        radius: const Radius.circular(3),
        crossAxisMargin: 2,
        thumbColor: WidgetStatePropertyAll(c.border),
      ),
    );
  }
}
