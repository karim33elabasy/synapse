import 'package:flutter/material.dart';

/// Text styles of docs/DESIGN_SYSTEM.md section 3 (Obsidian Glass).
///
/// Space Grotesk carries display, headline and figures; Inter carries running Latin text;
/// Noto Kufi Arabic carries Arabic text; JetBrains Mono carries codes. Arabic gets extra line
/// height and every style centres its glyph box in the line (`even` leading), so tall Kufi
/// ascenders and deep descenders never touch the edge of a 40-px control. Printed documents keep
/// IBM Plex through `document_fonts.dart`; nothing here touches them.
@immutable
class AppTypography {
  const AppTypography._(this.isArabic);

  final bool isArabic;

  factory AppTypography.forLocale(Locale locale) => AppTypography._(locale.languageCode == 'ar');

  static const String _display = 'SpaceGrotesk';
  static const String _text = 'Inter';
  static const String _kufi = 'NotoKufiArabic';
  static const String _mono = 'JetBrainsMono';
  static const String _printLatin = 'IBMPlexSans';
  static const String _printArabic = 'IBMPlexSansArabic';

  /// The Arabic running-text family. Owner decision 5: if the pilot finds Kufi harder to read,
  /// this one constant becomes `_printArabic` (IBM Plex Sans Arabic).
  static const String _arabicText = _kufi;

  /// Latin text falls back to Arabic glyphs; Arabic text falls back to Latin glyphs.
  static const List<String> _latinFallback = <String>[_arabicText, _printLatin];
  static const List<String> _arabicFallback = <String>[_text, _printArabic];

  List<String> get _fallback => isArabic ? _arabicFallback : _latinFallback;

  /// [latinFamily] is the Latin family of the style; Arabic locales use the Arabic text family
  /// for everything except figures, mono and numbers. [arabicExtra] is the added line height.
  TextStyle _s(
    String latinFamily,
    double size,
    double line,
    FontWeight w, {
    double arabicExtra = 2,
  }) {
    return TextStyle(
      fontFamily: isArabic ? _arabicText : latinFamily,
      fontFamilyFallback: _fallback,
      fontSize: size,
      height: (line + (isArabic ? arabicExtra : 0)) / size,
      fontWeight: w,
      leadingDistribution: TextLeadingDistribution.even,
    );
  }

  TextStyle get display => _s(_display, 40, 46, FontWeight.w600);
  TextStyle get headline => _s(_display, 26, 34, FontWeight.w600);
  TextStyle get title => _s(_text, 18, 26, FontWeight.w600);
  TextStyle get subtitle => _s(_text, 16, 24, FontWeight.w500, arabicExtra: 4);
  TextStyle get body => _s(_text, 14, 24, FontWeight.w400, arabicExtra: 4);
  TextStyle get bodyStrong => _s(_text, 14, 24, FontWeight.w600, arabicExtra: 4);
  TextStyle get label => _s(_text, 13, 18, FontWeight.w500);
  TextStyle get caption => _s(_text, 12, 16, FontWeight.w400);

  /// The big KPI number: Space Grotesk with tabular figures in both scripts (digits only).
  TextStyle get figure => const TextStyle(
    fontFamily: _display,
    fontFamilyFallback: <String>[_text, _kufi],
    fontSize: 44,
    height: 48 / 44,
    fontWeight: FontWeight.w500,
    leadingDistribution: TextLeadingDistribution.even,
    fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
  );

  /// Codes, ids, hex values: JetBrains Mono (Arabic letters fall back to Kufi).
  TextStyle get mono => TextStyle(
    fontFamily: _mono,
    fontFamilyFallback: const <String>[_kufi, _printLatin],
    fontSize: 13,
    height: (18 + (isArabic ? 2 : 0)) / 13,
    fontWeight: FontWeight.w400,
    leadingDistribution: TextLeadingDistribution.even,
  );

  /// Money, times, phones, codes: aligned digits (Space Grotesk `tnum`, research R9).
  TextStyle numeric(TextStyle base) {
    return base.copyWith(
      fontFamily: _display,
      fontFamilyFallback: const <String>[_text, _kufi],
      fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
    );
  }

  TextTheme toTextTheme() {
    return TextTheme(
      displayLarge: figure,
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
  AppTypography get type => AppTypography.forLocale(Localizations.localeOf(this));
}
