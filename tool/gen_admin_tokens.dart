// Turns build/tokens.json (written by test/tool/export_tokens_test.dart from AppColors, AppSizes, AppMotion)
// into admin/tokens.css: the admin console's design tokens for both themes (specs/020 T081).
//   flutter test test/tool/export_tokens_test.dart && dart run tool/gen_admin_tokens.dart
// Dark is the default (:root); light is :root[data-theme="light"]. Names follow the design page's `.d2` variables
// (docs/design/design-directions.html) plus the console's own older names as aliases.
import 'dart:convert';
import 'dart:io';

String _css(String hex) {
  // #RRGGBB or #RRGGBBAA (the export writes CSS order).
  if (hex.length == 9) return hex.toLowerCase();
  return hex.toUpperCase();
}

String _num(num v) => v == v.roundToDouble() ? v.toInt().toString() : v.toString();

List<String> _theme(Map<String, dynamic> t) {
  final List<String> v = <String>[];
  void add(String name, Object? value) => v.add('  --$name: $value;');
  String c(String k) => _css(t[k] as String);
  add('canvas', c('canvas'));
  add('surface', c('surface'));
  add('sunken', c('surfaceSunken'));
  add('raised', c('surfaceRaised'));
  add('border', c('border'));
  add('border-control', c('borderControl'));
  add('text', c('textPrimary'));
  add('text2', c('textSecondary'));
  add('muted', c('textMuted'));
  add('primary', c('primary'));
  add('primary-hover', c('primaryHover'));
  add('primary-pressed', c('primaryPressed'));
  add('primary-soft', c('primarySoft'));
  add('on-primary', c('onPrimary'));
  add('rail', c('rail'));
  add('on-rail', c('onRail'));
  add('on-rail-strong', c('onRailStrong'));
  add('rail-active', c('railActive'));
  add('accent', c('accent'));
  for (final String n in <String>['success', 'warning', 'danger', 'info']) {
    add(n, c(n));
    add('$n-soft', c('${n}Soft'));
  }
  add('scrim', c('scrim'));
  add('shadow-tint', c('shadow'));
  add('glass-fill', c('glassFill'));
  add('glass-fill-strong', c('glassFillStrong'));
  add('glass-highlight', c('glassHighlight'));
  add('glass-border', c('glassBorder'));
  add('topbar-fill', c('topBarFill'));
  add('pane-fill', c('paneFill'));
  add('overlay-fill', c('overlayFill'));
  add('overlay-fill-opaque', c('overlayFillOpaque'));
  add('ambient-a', c('ambientA'));
  add('ambient-b', c('ambientB'));
  add('glow', c('glow'));
  add('focus-halo', c('focusHalo'));
  List<String> g(String k) => (t[k] as List<dynamic>).cast<String>().map(_css).toList();
  final List<String> pg = g('primaryGradient');
  final List<String> pgh = g('primaryGradientHover');
  add('grad-primary', 'linear-gradient(135deg, ${pg[0]}, ${pg[1]})');
  add('grad-primary-hover', 'linear-gradient(135deg, ${pgh[0]}, ${pgh[1]})');
  final List<String> bg = g('brandGradient');
  add('grad', 'linear-gradient(120deg, ${bg[0]}, ${bg[1]} 60%, ${bg[2]})');
  final List<String> chart = g('chart');
  for (int i = 0; i < chart.length; i++) {
    add('chart-${i + 1}', chart[i]);
  }
  final List<dynamic> temps = t['temperature'] as List<dynamic>;
  for (int i = 0; i < temps.length; i++) {
    final Map<String, dynamic> p = temps[i] as Map<String, dynamic>;
    add('temp-${i + 1}-fg', _css(p['fg'] as String));
    add('temp-${i + 1}-bg', _css(p['bg'] as String));
  }
  final Map<String, dynamic> hl = t['hairline'] as Map<String, dynamic>;
  for (final String k in <String>['hi', 'edge', 'mid', 'lo']) {
    add('hairline-$k', _css(hl[k] as String));
  }
  // The plate of a figure is the surface it sits on (DESIGN_SYSTEM section 7.2).
  add('hairline-plate', 'var(--surface)');
  return v;
}

/// Depth, from AppShadows (the tint is the theme's shadow colour).
List<String> _depth(bool dark) {
  return dark
      ? <String>[
          '  --sh1: inset 0 1px 0 rgba(255,255,255,.07), 0 20px 40px -24px rgba(0,0,0,.9);',
          '  --sh2: inset 0 1px 0 rgba(255,255,255,.08), 0 30px 60px -24px rgba(0,0,0,.9);',
          '  --sh3: 0 40px 100px -20px rgba(0,0,0,.95), 0 0 0 1px rgba(255,255,255,.06);',
          '  --sh-solid: 0 0 0 0 transparent;',
          '  --btn-sh: inset 0 1px 0 rgba(255,255,255,.35), 0 0 0 1px rgba(154,140,255,.5), 0 10px 30px -8px rgba(154,140,255,.65);',
        ]
      : <String>[
          '  --sh1: inset 0 1px 0 rgba(255,255,255,.8), 0 10px 30px -18px color-mix(in srgb, var(--shadow-tint) 35%, transparent);',
          '  --sh2: inset 0 1px 0 rgba(255,255,255,.8), 0 24px 50px -24px color-mix(in srgb, var(--shadow-tint) 45%, transparent);',
          '  --sh3: 0 40px 90px -30px color-mix(in srgb, var(--shadow-tint) 55%, transparent);',
          '  --sh-solid: 0 1px 2px rgba(16,24,40,.06);',
          '  --btn-sh: inset 0 1px 0 rgba(255,255,255,.3), 0 8px 22px -8px var(--glow);',
        ];
}

void main() {
  final File src = File('build/tokens.json');
  if (!src.existsSync()) {
    stderr.writeln(
      'build/tokens.json is missing: run `flutter test test/tool/export_tokens_test.dart` first.',
    );
    exit(2);
  }
  final Map<String, dynamic> j = jsonDecode(src.readAsStringSync()) as Map<String, dynamic>;
  final Map<String, dynamic> radii = j['radii'] as Map<String, dynamic>;
  final Map<String, dynamic> motion = j['motion'] as Map<String, dynamic>;
  final Map<String, dynamic> curves = j['curves'] as Map<String, dynamic>;
  String bez(String k) =>
      'cubic-bezier(${(curves[k] as List<dynamic>).map((e) => _num(e as num)).join(', ')})';
  final StringBuffer b = StringBuffer()
    ..writeln(
      '/* GENERATED by tool/gen_admin_tokens.dart from build/tokens.json (AppColors, AppSizes, AppMotion). */',
    )
    ..writeln(
      '/* Do not edit: change the app tokens and regenerate (specs/020-obsidian-glass T081). */',
    )
    ..writeln(':root {')
    ..writeln('  color-scheme: dark;');
  for (final String k in <String>['xs', 'sm', 'md', 'lg', 'xl']) {
    b.writeln('  --r-$k: ${_num(radii[k] as num)}px;');
  }
  b
    ..writeln('  --r-full: 999px;')
    ..writeln('  --dur-fast: ${motion['instantMs']}ms;')
    ..writeln('  --dur: ${motion['quickMs']}ms;')
    ..writeln('  --dur-slow: ${motion['gentleMs']}ms;')
    ..writeln('  --ease: ${bez('easeOut')};')
    ..writeln('  --ease-emph: ${bez('sheet')};')
    ..writeln('  --glass-blur: blur(${_num(j['glassBlurSigma'] as num)}px) saturate(160%);')
    ..writeln('  --on-brand: ${_css(j['onBrand'] as String)};');
  _theme(j['dark'] as Map<String, dynamic>).forEach(b.writeln);
  _depth(true).forEach(b.writeln);
  b
    ..writeln('}')
    ..writeln(':root[data-theme="light"] {')
    ..writeln('  color-scheme: light;');
  _theme(j['light'] as Map<String, dynamic>).forEach(b.writeln);
  _depth(false).forEach(b.writeln);
  b.writeln('}');
  File('admin/tokens.css').writeAsStringSync(b.toString());
  stdout.writeln('wrote admin/tokens.css (${b.length} bytes)');
}
