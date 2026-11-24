import 'package:flutter/material.dart';

/// One tag colour: text and icon colour on a soft fill.
typedef TagColors = ({Color fg, Color bg});

/// Every colour token of docs/DESIGN_SYSTEM.md section 2, for light and dark.
/// Screens read them as `context.colors.<token>`; raw colours are forbidden there.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.canvas,
    required this.surface,
    required this.surfaceSunken,
    required this.surfaceRaised,
    required this.border,
    required this.borderControl,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.primary,
    required this.primaryHover,
    required this.primaryPressed,
    required this.primarySoft,
    required this.onPrimary,
    required this.rail,
    required this.onRail,
    required this.onRailStrong,
    required this.railActive,
    required this.signal,
    required this.success,
    required this.successSoft,
    required this.warning,
    required this.warningSoft,
    required this.danger,
    required this.dangerSoft,
    required this.info,
    required this.infoSoft,
    required this.scrim,
    required this.shadow,
    required this.care,
    required this.careSoft,
    required this.sales,
    required this.salesSoft,
    required this.tagPalette,
  });

  final Color canvas;
  final Color surface;
  final Color surfaceSunken;
  final Color surfaceRaised;
  final Color border;
  final Color borderControl;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color primary;
  final Color primaryHover;
  final Color primaryPressed;
  final Color primarySoft;
  final Color onPrimary;
  final Color rail;
  final Color onRail;

  /// Active and hovered rail items, and the brand name on the rail.
  final Color onRailStrong;

  /// The pill behind the active rail item.
  final Color railActive;
  final Color signal;
  final Color success;
  final Color successSoft;
  final Color warning;
  final Color warningSoft;
  final Color danger;
  final Color dangerSoft;
  final Color info;
  final Color infoSoft;
  final Color scrim;
  final Color shadow;

  /// The two kinds of flow (specs/017, decision 3): care (teal) and sales (violet), each a text colour on a soft fill.
  final Color care;
  final Color careSoft;
  final Color sales;
  final Color salesSoft;

  /// Eight fixed tag colours (patient flags' `color_index` 0 to 7), each a text colour on a soft fill.
  final List<TagColors> tagPalette;

  /// The tag colour for [index]; out-of-range indexes wrap.
  TagColors tag(int index) => tagPalette[index.abs() % tagPalette.length];

  static const AppColors light = AppColors(
    // Darker than the cards so each card stands out from the page (reception feedback, Nov 2026).
    canvas: Color(0xFFEDF0F4),
    surface: Color(0xFFFFFFFF),
    surfaceSunken: Color(0xFFEEF0F3),
    surfaceRaised: Color(0xFFFFFFFF),
    border: Color(0xFFDCE1E8),
    borderControl: Color(0xFF8A93A3),
    textPrimary: Color(0xFF101828),
    textSecondary: Color(0xFF475467),
    textMuted: Color(0xFF667085),
    primary: Color(0xFF2F5BEA),
    primaryHover: Color(0xFF264CC9),
    primaryPressed: Color(0xFF1E3EA6),
    primarySoft: Color(0xFFEAF0FF),
    onPrimary: Color(0xFFFFFFFF),
    rail: Color(0xFF0B1533),
    onRail: Color(0xFFC7D0E6),
    onRailStrong: Color(0xFFFFFFFF),
    railActive: Color(0xFF2F5BEA),
    signal: Color(0xFF0FB5A6),
    success: Color(0xFF137333),
    successSoft: Color(0xFFE7F6EC),
    warning: Color(0xFFB45309),
    warningSoft: Color(0xFFFEF3E2),
    danger: Color(0xFFC62828),
    dangerSoft: Color(0xFFFDECEC),
    info: Color(0xFF1D6FB8),
    infoSoft: Color(0xFFE8F2FB),
    scrim: Color(0x66101828),
    shadow: Color(0xFF101828),
    care: Color(0xFF0F766E),
    careSoft: Color(0xFFE6F6F4),
    sales: Color(0xFF5B3BB5),
    salesSoft: Color(0xFFEDE7FB),
    tagPalette: <TagColors>[
      (fg: Color(0xFF2448C0), bg: Color(0xFFEAF0FF)),
      (fg: Color(0xFF0A7F75), bg: Color(0xFFE3F7F5)),
      (fg: Color(0xFF5B3FC4), bg: Color(0xFFF0EBFD)),
      (fg: Color(0xFFA35A12), bg: Color(0xFFFDF0E3)),
      (fg: Color(0xFFA3304F), bg: Color(0xFFFBEAF0)),
      (fg: Color(0xFF2F6F32), bg: Color(0xFFE9F4EA)),
      (fg: Color(0xFF475867), bg: Color(0xFFEDF1F4)),
      (fg: Color(0xFF7F6300), bg: Color(0xFFFBF4DC)),
    ],
  );

  static const AppColors dark = AppColors(
    canvas: Color(0xFF0B0F17),
    surface: Color(0xFF121826),
    surfaceSunken: Color(0xFF0E131D),
    surfaceRaised: Color(0xFF1A2233),
    border: Color(0xFF263042),
    borderControl: Color(0xFF5B6781),
    textPrimary: Color(0xFFF2F4F7),
    textSecondary: Color(0xFFB4BCCB),
    textMuted: Color(0xFF8A94A6),
    primary: Color(0xFF6C8CFF),
    primaryHover: Color(0xFF839EFF),
    primaryPressed: Color(0xFF9DB2FF),
    primarySoft: Color(0xFF1B2647),
    onPrimary: Color(0xFF0B1533),
    rail: Color(0xFF080C14),
    onRail: Color(0xFFB4BCCB),
    onRailStrong: Color(0xFFFFFFFF),
    railActive: Color(0xFF2F5BEA),
    signal: Color(0xFF2DD4BF),
    success: Color(0xFF4ADE80),
    successSoft: Color(0xFF11281C),
    warning: Color(0xFFFBBF24),
    warningSoft: Color(0xFF2B2110),
    danger: Color(0xFFF87171),
    dangerSoft: Color(0xFF2E1618),
    info: Color(0xFF60A5FA),
    infoSoft: Color(0xFF12243A),
    scrim: Color(0x99000000),
    shadow: Color(0xFF000000),
    care: Color(0xFF2DD4BF),
    careSoft: Color(0xFF0F2A27),
    sales: Color(0xFFA78BFA),
    salesSoft: Color(0xFF221A3A),
    tagPalette: <TagColors>[
      (fg: Color(0xFF8FA8FF), bg: Color(0xFF1B2647)),
      (fg: Color(0xFF4FD8C8), bg: Color(0xFF0F2A28)),
      (fg: Color(0xFFB7A3FF), bg: Color(0xFF241C40)),
      (fg: Color(0xFFF2B36F), bg: Color(0xFF2E2114)),
      (fg: Color(0xFFF08AA8), bg: Color(0xFF331A23)),
      (fg: Color(0xFF7FCB83), bg: Color(0xFF16291A)),
      (fg: Color(0xFFAEBBC8), bg: Color(0xFF1E252E)),
      (fg: Color(0xFFE5C85A), bg: Color(0xFF2C2610)),
    ],
  );

  /// Fully transparent, for states that show no fill or border.
  static const Color transparent = Color(0x00000000);

  /// Muted hues clinics can pick for departments (fixed set, no free colour).
  static const List<Color> departmentHues = <Color>[
    Color(0xFF2F5BEA),
    Color(0xFF0FB5A6),
    Color(0xFF7C5CE6),
    Color(0xFFD9822B),
    Color(0xFFC2456B),
    Color(0xFF3E8E41),
    Color(0xFF5B7083),
    Color(0xFFB08900),
  ];

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) {
      return this;
    }
    return t < 0.5 ? this : other;
  }
}

extension BuildContextColors on BuildContext {
  AppColors get colors => Theme.of(this).extension<AppColors>()!;
}
