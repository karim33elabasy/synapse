import 'package:flutter/material.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';

/// Builds `ThemeData` only from the tokens (docs/DESIGN_SYSTEM.md).
abstract class AppTheme {
  static ThemeData light(Locale locale) =>
      _build(AppColors.light, Brightness.light, locale);

  static ThemeData dark(Locale locale) =>
      _build(AppColors.dark, Brightness.dark, locale);

  static ThemeData _build(AppColors c, Brightness b, Locale locale) {
    final AppTypography t = AppTypography.forLocale(locale);
    final ColorScheme scheme = ColorScheme(
      brightness: b,
      primary: c.primary,
      onPrimary: c.onPrimary,
      secondary: c.primary,
      onSecondary: c.onPrimary,
      error: c.danger,
      onError: c.onPrimary,
      surface: c.surface,
      onSurface: c.textPrimary,
      outline: c.borderControl,
      outlineVariant: c.border,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: b,
      colorScheme: scheme,
      scaffoldBackgroundColor: c.canvas,
      canvasColor: c.canvas,
      fontFamily: t.body.fontFamily,
      fontFamilyFallback: t.body.fontFamilyFallback,
      textTheme: t.toTextTheme().apply(
        bodyColor: c.textPrimary,
        displayColor: c.textPrimary,
      ),
      dividerColor: c.border,
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      focusColor: Colors.transparent,
      hoverColor: Colors.transparent,
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: c.textPrimary,
          borderRadius: BorderRadius.circular(AppSizes.r6),
        ),
        textStyle: t.caption.copyWith(color: c.surface),
        waitDuration: const Duration(milliseconds: 400),
      ),
      scrollbarTheme: ScrollbarThemeData(
        thumbColor: WidgetStatePropertyAll<Color>(
          c.borderControl.withValues(alpha: 0.5),
        ),
        radius: const Radius.circular(AppSizes.r6),
      ),
      extensions: <ThemeExtension<dynamic>>[c],
    );
  }
}
