// Writes build/tokens.json from the app's own tokens (AppColors light and dark, AppSizes radii, AppMotion),
// the single source the admin console's CSS is generated from (specs/020 T081):
//   flutter test test/tool/export_tokens_test.dart && dart run tool/gen_admin_tokens.dart
// The test also pins the shape of the file so the generator never reads a missing key.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Color;

import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_motion.dart';
import 'package:synapse/core/theme/app_sizes.dart';

String _hex(Color c) {
  int ch(double v) => (v * 255).round().clamp(0, 255);
  String two(int v) => v.toRadixString(16).padLeft(2, '0').toUpperCase();
  final String rgb = '#${two(ch(c.r))}${two(ch(c.g))}${two(ch(c.b))}';
  return c.a >= 0.999 ? rgb : '$rgb${two(ch(c.a))}';
}

Map<String, Object> _theme(AppColors c) => <String, Object>{
  'canvas': _hex(c.canvas),
  'surface': _hex(c.surface),
  'surfaceSunken': _hex(c.surfaceSunken),
  'surfaceRaised': _hex(c.surfaceRaised),
  'border': _hex(c.border),
  'borderControl': _hex(c.borderControl),
  'textPrimary': _hex(c.textPrimary),
  'textSecondary': _hex(c.textSecondary),
  'textMuted': _hex(c.textMuted),
  'primary': _hex(c.primary),
  'primaryHover': _hex(c.primaryHover),
  'primaryPressed': _hex(c.primaryPressed),
  'primarySoft': _hex(c.primarySoft),
  'onPrimary': _hex(c.onPrimary),
  'rail': _hex(c.rail),
  'onRail': _hex(c.onRail),
  'onRailStrong': _hex(c.onRailStrong),
  'railActive': _hex(c.railActive),
  'accent': _hex(c.accent),
  'success': _hex(c.success),
  'successSoft': _hex(c.successSoft),
  'warning': _hex(c.warning),
  'warningSoft': _hex(c.warningSoft),
  'danger': _hex(c.danger),
  'dangerSoft': _hex(c.dangerSoft),
  'info': _hex(c.info),
  'infoSoft': _hex(c.infoSoft),
  'scrim': _hex(c.scrim),
  'shadow': _hex(c.shadow),
  'glassFill': _hex(c.glassFill),
  'glassFillStrong': _hex(c.glassFillStrong),
  'glassHighlight': _hex(c.glassHighlight),
  'glassBorder': _hex(c.glassBorder),
  'topBarFill': _hex(c.topBarFill),
  'paneFill': _hex(c.paneFill),
  'overlayFill': _hex(c.overlayFill),
  'overlayFillOpaque': _hex(c.overlayFillOpaque),
  'ambientA': _hex(c.ambientA),
  'ambientB': _hex(c.ambientB),
  'glow': _hex(c.glow),
  'focusHalo': _hex(c.focusHalo),
  'primaryGradient': c.primaryGradient.map(_hex).toList(),
  'primaryGradientHover': c.primaryGradientHover.map(_hex).toList(),
  'brandGradient': c.brandGradient.map(_hex).toList(),
  'chart': c.chart.map(_hex).toList(),
  'temperature': c.temperature
      .map((t) => <String, String>{'fg': _hex(t.fg), 'bg': _hex(t.bg)})
      .toList(),
  'hairline': <String, String>{
    'hi': _hex(c.hairline.hi),
    'edge': _hex(c.hairline.edge),
    'mid': _hex(c.hairline.mid),
    'lo': _hex(c.hairline.lo),
  },
};

void main() {
  test('writes build/tokens.json for the admin console', () {
    final Map<String, Object> out = <String, Object>{
      'source': 'AppColors, AppSizes, AppMotion (specs/020-obsidian-glass)',
      'light': _theme(AppColors.light),
      'dark': _theme(AppColors.dark),
      'onBrand': _hex(AppColors.onBrand),
      'brandGradientStops': AppColors.brandGradientStops,
      'radii': <String, num>{
        'xs': AppSizes.rXs,
        'sm': AppSizes.rSm,
        'md': AppSizes.rMd,
        'lg': AppSizes.rLg,
        'xl': AppSizes.rXl,
        'full': AppSizes.rFull,
      },
      'motion': <String, num>{
        'instantMs': AppMotion.instant.inMilliseconds,
        'quickMs': AppMotion.quick.inMilliseconds,
        'gentleMs': AppMotion.gentle.inMilliseconds,
      },
      'curves': <String, List<double>>{
        'easeOut': <double>[0.22, 1, 0.36, 1],
        'sheet': <double>[0.34, 1.3, 0.64, 1],
      },
      'glassBlurSigma': AppSizes.glassBlurSigma,
      'focusHalo': AppSizes.focusHalo,
    };
    final File f = File('build/tokens.json')..createSync(recursive: true);
    f.writeAsStringSync(const JsonEncoder.withIndent('  ').convert(out));
    expect(AppMotion.easeOut, isNotNull);
    expect(jsonDecode(f.readAsStringSync()), containsPair('radii', isA<Map>()));
    expect((out['dark'] as Map)['chart'], hasLength(6));
  });
}
