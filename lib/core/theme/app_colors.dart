import 'package:flutter/material.dart';

/// One tag colour: text and icon colour on a soft fill.
typedef TagColors = ({Color fg, Color bg});

/// The four stroke colours of a Hairline figure, brightest to faintest.
typedef HairlineColors = ({Color hi, Color edge, Color mid, Color lo});

/// Every colour token of docs/DESIGN_SYSTEM.md section 2, for light and dark (Obsidian Glass,
/// specs/020 data-model section 1).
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
    required this.accent,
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
    required this.glassFill,
    required this.glassFillStrong,
    required this.glassHighlight,
    required this.glassBorder,
    required this.topBarFill,
    required this.paneFill,
    required this.overlayFill,
    required this.overlayFillOpaque,
    required this.ambientA,
    required this.ambientB,
    required this.glow,
    required this.focusHalo,
    required this.primaryGradient,
    required this.primaryGradientHover,
    required this.brandGradient,
    required this.chart,
    required this.temperature,
    required this.hairline,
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

  /// The one accent (cyan): focus ring, active rail icon, selected tab underline, Hairline lit
  /// stroke. Never body text in light (3.5:1 on surface).
  final Color accent;

  /// The brand dot and illustrations: the same colour as [accent].
  Color get signal => accent;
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

  /// Cards, panels and KPI tiles at the Full and Light effects levels (translucent).
  final Color glassFill;

  /// Input fill on glass.
  final Color glassFillStrong;

  /// The 1-px light line along the top edge of every glass level.
  final Color glassHighlight;

  /// Outline of glass surfaces (drawn over [border] in light).
  final Color glassBorder;

  /// The top bar.
  final Color topBarFill;

  /// Side panes (Inbox person pane, coach panel).
  final Color paneFill;

  /// Floating layers with real blur (Full).
  final Color overlayFill;

  /// Floating layers without blur (Light): the same fill, 92% opaque.
  final Color overlayFillOpaque;

  /// The violet light pool at the top start of the canvas.
  final Color ambientA;

  /// The cyan light pool at the bottom end of the canvas.
  final Color ambientB;

  /// The coloured shadow under the primary button.
  final Color glow;

  /// The 18-px halo around the keyboard focus ring (accent at 45%).
  final Color focusHalo;

  /// The primary button, 135 degrees (two stops).
  final List<Color> primaryGradient;

  /// The primary button on hover.
  final List<Color> primaryGradientHover;

  /// The hero card thread, the "now" ticket and funnel bars, 120 degrees, at [brandGradientStops].
  /// Text on it is [onBrand].
  final List<Color> brandGradient;

  /// Stops of [brandGradient].
  static const List<double> brandGradientStops = <double>[0, 0.6, 1];

  /// Text and icons on [brandGradient]; at least 4.5:1 on every stop, in both themes.
  static const Color onBrand = Color(0xFF0B0820);

  /// Series colours of charts, in order (3:1 or more on surface).
  final List<Color> chart;

  /// Lead temperature chips, in the order hot (ready), warm (interested), cold (quiet), not
  /// interested, unreachable, not yet (new): the order of `AppTemperature`.
  final List<TagColors> temperature;

  /// Strokes of Hairline figures.
  final HairlineColors hairline;

  /// True for the dark palette (a dark canvas); used where a value differs by theme, such as shadows.
  bool get isDark => canvas.computeLuminance() < 0.2;

  /// The tag colour for [index]; out-of-range indexes wrap.
  TagColors tag(int index) => tagPalette[index.abs() % tagPalette.length];

  static const AppColors light = AppColors(
    canvas: Color(0xFFE8EAF1),
    surface: Color(0xFFFAFAFD),
    surfaceSunken: Color(0xFFEFF0F6),
    surfaceRaised: Color(0xFFFFFFFF),
    border: Color(0xFFD6D9E4),
    borderControl: Color(0xFF7F859C),
    textPrimary: Color(0xFF0A0B14),
    textSecondary: Color(0xFF41465C),
    textMuted: Color(0xFF5C6178),
    primary: Color(0xFF5B47E0),
    primaryHover: Color(0xFF4A37C8),
    primaryPressed: Color(0xFF3D2BAE),
    primarySoft: Color(0xFFECE9FF),
    onPrimary: Color(0xFFFFFFFF),
    rail: Color(0xFF0B0C16),
    onRail: Color(0xFFB7BCD2),
    onRailStrong: Color(0xFFFFFFFF),
    railActive: Color(0x249A8CFF),
    accent: Color(0xFF0891B2),
    success: Color(0xFF0F7A4D),
    successSoft: Color(0xFFE2F6EC),
    warning: Color(0xFF965800),
    warningSoft: Color(0xFFFCF0DA),
    danger: Color(0xFFC0264A),
    dangerSoft: Color(0xFFFCE8EE),
    info: Color(0xFF1C64C2),
    infoSoft: Color(0xFFE5EEFB),
    scrim: Color(0x660A081E),
    shadow: Color(0xFF281E78),
    care: Color(0xFF0E7490),
    careSoft: Color(0xFFE0F4F8),
    sales: Color(0xFFA21C86),
    salesSoft: Color(0xFFFBE7F5),
    tagPalette: <TagColors>[
      (fg: Color(0xFF4A37C8), bg: Color(0xFFECE9FF)),
      (fg: Color(0xFF0E6F8A), bg: Color(0xFFE0F4F8)),
      (fg: Color(0xFFA21C86), bg: Color(0xFFFBE7F5)),
      (fg: Color(0xFF945700), bg: Color(0xFFFCF0DA)),
      (fg: Color(0xFFBE1E3C), bg: Color(0xFFFCE8EC)),
      (fg: Color(0xFF0F7A4D), bg: Color(0xFFE2F6EC)),
      (fg: Color(0xFF555A6E), bg: Color(0xFFECEDF2)),
      (fg: Color(0xFF1C64C2), bg: Color(0xFFE5EEFB)),
    ],
    glassFill: Color(0x9EFFFFFF),
    glassFillStrong: Color(0xB3FFFFFF),
    glassHighlight: Color(0xCCFFFFFF),
    glassBorder: Color(0x99FFFFFF),
    topBarFill: Color(0x8CFFFFFF),
    paneFill: Color(0x8CFFFFFF),
    overlayFill: Color(0xB8FFFFFF),
    overlayFillOpaque: Color(0xEBFFFFFF),
    ambientA: Color(0x387C6CFF),
    ambientB: Color(0x2E22D3EE),
    glow: Color(0x995B47E0),
    focusHalo: Color(0x730891B2),
    primaryGradient: <Color>[Color(0xFF6B57F0), Color(0xFF4E3BD8)],
    primaryGradientHover: <Color>[Color(0xFF715EF2), Color(0xFF5B47E0)],
    brandGradient: <Color>[Color(0xFF9A8CFF), Color(0xFF5AB8FF), Color(0xFF22D3EE)],
    chart: <Color>[
      Color(0xFF5B47E0),
      Color(0xFF0891B2),
      Color(0xFFC026A0),
      Color(0xFF0F9F62),
      Color(0xFFB87800),
      Color(0xFF3B82F6),
    ],
    temperature: <TagColors>[
      (fg: Color(0xFFBE1E3C), bg: Color(0xFFFCE8EC)),
      (fg: Color(0xFF945700), bg: Color(0xFFFCF0DA)),
      (fg: Color(0xFF1C64C2), bg: Color(0xFFE5EEFB)),
      (fg: Color(0xFF555A6E), bg: Color(0xFFECEDF2)),
      (fg: Color(0xFF8A2FB8), bg: Color(0xFFF4E8FB)),
      (fg: Color(0xFF0E6F8A), bg: Color(0xFFE0F4F8)),
    ],
    hairline: (
      hi: Color(0xFF5B47E0),
      edge: Color(0xFF8E92A8),
      mid: Color(0xFFC4C6D4),
      lo: Color(0xFFE1E3EB),
    ),
  );

  static const AppColors dark = AppColors(
    canvas: Color(0xFF05060B),
    surface: Color(0xFF0E1019),
    surfaceSunken: Color(0xFF090A11),
    surfaceRaised: Color(0xFF161927),
    border: Color(0xFF23263A),
    borderControl: Color(0xFF5D6385),
    textPrimary: Color(0xFFF4F5FB),
    textSecondary: Color(0xFFABB0C6),
    textMuted: Color(0xFF868CA6),
    primary: Color(0xFF9A8CFF),
    primaryHover: Color(0xFFB0A5FF),
    primaryPressed: Color(0xFFC4BBFF),
    primarySoft: Color(0xFF1D1A40),
    onPrimary: Color(0xFF0B0820),
    rail: Color(0xFF07080F),
    onRail: Color(0xFFA3A9C0),
    onRailStrong: Color(0xFFFFFFFF),
    railActive: Color(0x249A8CFF),
    accent: Color(0xFF22D3EE),
    success: Color(0xFF34E39A),
    successSoft: Color(0xFF0B2A1F),
    warning: Color(0xFFFFC857),
    warningSoft: Color(0xFF2C2210),
    danger: Color(0xFFFF6B81),
    dangerSoft: Color(0xFF2E1119),
    info: Color(0xFF5AB8FF),
    infoSoft: Color(0xFF0C2236),
    scrim: Color(0x8C000000),
    shadow: Color(0xFF000000),
    care: Color(0xFF22D3EE),
    careSoft: Color(0xFF0A2A33),
    sales: Color(0xFFFF8BE0),
    salesSoft: Color(0xFF2E1028),
    tagPalette: <TagColors>[
      (fg: Color(0xFFB0A5FF), bg: Color(0xFF1D1A40)),
      (fg: Color(0xFF22D3EE), bg: Color(0xFF0A2A33)),
      (fg: Color(0xFFFF8BE0), bg: Color(0xFF2E1028)),
      (fg: Color(0xFFFFC857), bg: Color(0xFF2E2310)),
      (fg: Color(0xFFFF7A8A), bg: Color(0xFF331019)),
      (fg: Color(0xFF34E39A), bg: Color(0xFF0B2A1F)),
      (fg: Color(0xFFA4A9BD), bg: Color(0xFF1B1D29)),
      (fg: Color(0xFF6CC4FF), bg: Color(0xFF0D2538)),
    ],
    glassFill: Color(0x8C141624),
    glassFillStrong: Color(0x0AFFFFFF),
    glassHighlight: Color(0x12FFFFFF),
    glassBorder: Color(0x0FFFFFFF),
    topBarFill: Color(0x800A0B14),
    paneFill: Color(0x8C0E101A),
    overlayFill: Color(0xA6101220),
    overlayFillOpaque: Color(0xEB101220),
    ambientA: Color(0x4D7C6CFF),
    ambientB: Color(0x3322D3EE),
    glow: Color(0xA69A8CFF),
    focusHalo: Color(0x7322D3EE),
    primaryGradient: <Color>[Color(0xFFA396FF), Color(0xFF7C6CFF)],
    primaryGradientHover: <Color>[Color(0xFFB4A9FF), Color(0xFF8E80FF)],
    brandGradient: <Color>[Color(0xFF9A8CFF), Color(0xFF5AB8FF), Color(0xFF22D3EE)],
    chart: <Color>[
      Color(0xFF9A8CFF),
      Color(0xFF22D3EE),
      Color(0xFFFF6BD6),
      Color(0xFF34E39A),
      Color(0xFFFFC857),
      Color(0xFF5AB8FF),
    ],
    temperature: <TagColors>[
      (fg: Color(0xFFFF7A8A), bg: Color(0xFF331019)),
      (fg: Color(0xFFFFC857), bg: Color(0xFF2E2310)),
      (fg: Color(0xFF6CC4FF), bg: Color(0xFF0D2538)),
      (fg: Color(0xFFA4A9BD), bg: Color(0xFF1B1D29)),
      (fg: Color(0xFFD59CFF), bg: Color(0xFF27153A)),
      (fg: Color(0xFF22D3EE), bg: Color(0xFF0A2A33)),
    ],
    hairline: (
      hi: Color(0xFF22D3EE),
      edge: Color(0xFF8B7CFF),
      mid: Color(0xFF3A3560),
      lo: Color(0xFF1B1A30),
    ),
  );

  /// Fully transparent, for states that show no fill or border.
  static const Color transparent = Color(0x00000000);

  /// Hues clinics can pick for departments (fixed set, no free colour). Indexes keep their meaning
  /// (stored `color_index`); each is at least 3:1 on the light surface and on both dark surfaces.
  static const List<Color> departmentHues = <Color>[
    Color(0xFF6A57E8),
    Color(0xFF0891B2),
    Color(0xFFC026A0),
    Color(0xFF0F9F62),
    Color(0xFFB87800),
    Color(0xFF3B82F6),
    Color(0xFF7A8098),
    Color(0xFFD6334F),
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
