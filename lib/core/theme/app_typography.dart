import 'package:flutter/material.dart';

/// Text styles of docs/DESIGN_SYSTEM.md section 3. Arabic uses IBM Plex Sans Arabic with a
/// little more line height; Latin text and digits use IBM Plex Sans.
@immutable
class AppTypography {
  const AppTypography._(this.isArabic);

  final bool isArabic;

  factory AppTypography.forLocale(Locale locale) =>
      AppTypography._(locale.languageCode == 'ar');

  static const String _latin = 'IBMPlexSans';
  static const String _arabic = 'IBMPlexSansArabic';

  String get _family => isArabic ? _arabic : _latin;
  List<String> get _fallback =>
      isArabic ? const <String>[_latin] : const <String>[_arabic];
  double get _extra => isArabic ? 2 : 0;

  TextStyle _s(double size, double height, FontWeight w) {
    return TextStyle(
      fontFamily: _family,
      fontFamilyFallback: _fallback,
      fontSize: size,
      height: (height + _extra) / size,
      fontWeight: w,
    );
  }

  TextStyle get display => _s(32, 40, FontWeight.w600);
  TextStyle get headline => _s(24, 32, FontWeight.w600);
  TextStyle get title => _s(18, 26, FontWeight.w600);
  TextStyle get subtitle => _s(16, 24, FontWeight.w500);
  TextStyle get body => _s(14, 22, FontWeight.w400);
  TextStyle get bodyStrong => _s(14, 22, FontWeight.w600);
  TextStyle get label => _s(13, 18, FontWeight.w500);
  TextStyle get caption => _s(12, 16, FontWeight.w400);

  /// Money, times, phones, codes: aligned digits.
  TextStyle numeric(TextStyle base) {
    return base.copyWith(
      fontFamily: _latin,
      fontFamilyFallback: const <String>[_arabic],
      fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
    );
  }

  TextTheme toTextTheme() {
    return TextTheme(
      displayMedium: display,
      headlineMedium: headline,
      titleLarge: title,
      titleMedium: subtitle,
      bodyMedium: body,
      bodyLarge: body,
      bodySmall: caption,
      labelLarge: label,
      labelMedium: label,
      labelSmall: caption,
    );
  }
}

extension BuildContextTypography on BuildContext {
  AppTypography get type =>
      AppTypography.forLocale(Localizations.localeOf(this));
}
