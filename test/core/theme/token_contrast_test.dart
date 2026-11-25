import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/contrast.dart';

/// One checked pair: [fg] on [bg] must reach [min] (4.5 for text, 3 for non-text).
class _Pair {
  const _Pair(this.name, this.fg, this.bg, this.min);

  final String name;
  final Color fg;
  final Color bg;
  final double min;

  double get ratio => Contrast.ratio(fg, bg);
}

const double _text = 4.5;
const double _nonText = 3;

/// The opaque colours a glass surface can show over the canvas: the plain canvas and the two
/// light pools at full strength (the strongest places of the page), each under [glass].
List<Color> _glassComposites(AppColors c, Color glass) {
  final Color plain = Contrast.over(glass, c.canvas);
  final Color underA = Contrast.over(c.ambientA, c.canvas);
  final Color underB = Contrast.over(c.ambientB, c.canvas);
  return <Color>[plain, Contrast.over(glass, underA), Contrast.over(glass, underB)];
}

List<_Pair> _pairs(AppColors c, {required bool dark}) {
  final List<_Pair> p = <_Pair>[];
  void text(String name, Color fg, Color bg) => p.add(_Pair(name, fg, bg, _text));
  void nonText(String name, Color fg, Color bg) => p.add(_Pair(name, fg, bg, _nonText));

  final Map<String, Color> surfaces = <String, Color>{
    'canvas': c.canvas,
    'surface': c.surface,
    'surfaceSunken': c.surfaceSunken,
    'surfaceRaised': c.surfaceRaised,
  };
  final Map<String, Color> glass = <String, Color>{
    for (final (int i, Color g) in _glassComposites(c, c.glassFill).indexed)
      'glassFill composite $i': g,
    for (final (int i, Color g) in _glassComposites(c, c.paneFill).indexed)
      'paneFill composite $i': g,
    for (final (int i, Color g) in _glassComposites(c, c.topBarFill).indexed)
      'topBarFill composite $i': g,
  };
  final Map<String, Color> texts = <String, Color>{
    'textPrimary': c.textPrimary,
    'textSecondary': c.textSecondary,
    'textMuted': c.textMuted,
  };
  for (final MapEntry<String, Color> t in texts.entries) {
    for (final MapEntry<String, Color> s in <MapEntry<String, Color>>[
      ...surfaces.entries,
      ...glass.entries,
    ]) {
      text('${t.key} on ${s.key}', t.value, s.value);
    }
  }
  // Text typed into an input drawn on glass.
  for (final (int i, Color g) in _glassComposites(c, c.glassFill).indexed) {
    final Color input = Contrast.over(c.glassFillStrong, g);
    text('textPrimary on glassFillStrong over glass $i', c.textPrimary, input);
    text('textSecondary on glassFillStrong over glass $i', c.textSecondary, input);
  }

  for (final String s in <String>['surface', 'canvas']) {
    text('primary on $s', c.primary, surfaces[s]!);
  }
  text('primary on primarySoft', c.primary, c.primarySoft);
  for (final (int i, Color g) in c.primaryGradient.indexed) {
    text('onPrimary on primaryGradient[$i]', c.onPrimary, g);
  }
  for (final (int i, Color g) in c.primaryGradientHover.indexed) {
    text('onPrimary on primaryGradientHover[$i]', c.onPrimary, g);
  }
  text('onPrimary on primary', c.onPrimary, c.primary);
  text('onPrimary on primaryHover', c.onPrimary, c.primaryHover);

  final Map<String, (Color, Color)> meaning = <String, (Color, Color)>{
    'success': (c.success, c.successSoft),
    'warning': (c.warning, c.warningSoft),
    'danger': (c.danger, c.dangerSoft),
    'info': (c.info, c.infoSoft),
    'care': (c.care, c.careSoft),
    'sales': (c.sales, c.salesSoft),
  };
  for (final MapEntry<String, (Color, Color)> m in meaning.entries) {
    text('${m.key} on ${m.key}Soft', m.value.$1, m.value.$2);
    text('${m.key} on surface', m.value.$1, c.surface);
  }
  for (final (int i, TagColors t) in c.temperature.indexed) {
    text('temperature[$i] fg on bg', t.fg, t.bg);
  }
  for (final (int i, TagColors t) in c.tagPalette.indexed) {
    text('tagPalette[$i] fg on bg', t.fg, t.bg);
  }

  final Color activeRail = Contrast.over(c.railActive, c.rail);
  text('onRail on rail', c.onRail, c.rail);
  text('onRailStrong on rail', c.onRailStrong, c.rail);
  text('onRail on railActive over rail', c.onRail, activeRail);
  text('onRailStrong on railActive over rail', c.onRailStrong, activeRail);
  for (final (int i, Color g) in c.brandGradient.indexed) {
    text('onBrand on brandGradient[$i]', AppColors.onBrand, g);
  }

  nonText('borderControl on surface', c.borderControl, c.surface);
  nonText('accent on surface', c.accent, c.surface);
  nonText('accent on rail', c.accent, c.rail);
  nonText('focus ring (accent) on surface', c.accent, c.surface);
  for (final (int i, Color s) in c.chart.indexed) {
    nonText('chart[$i] on surface', s, c.surface);
  }
  final List<Color> grounds = dark ? <Color>[c.surface, c.surfaceRaised] : <Color>[c.surface];
  for (final (int i, Color h) in AppColors.departmentHues.indexed) {
    for (final Color g in grounds) {
      nonText('departmentHues[$i] on ${g == c.surface ? 'surface' : 'surfaceRaised'}', h, g);
    }
  }
  return p;
}

void main() {
  for (final (String name, AppColors c, bool dark) in <(String, AppColors, bool)>[
    ('light', AppColors.light, false),
    ('dark', AppColors.dark, true),
  ]) {
    test('every token pair meets WCAG in the $name theme', () {
      final List<_Pair> pairs = _pairs(c, dark: dark);
      final List<_Pair> text = pairs.where((_Pair x) => x.min == _text).toList();
      final List<_Pair> nonText = pairs.where((_Pair x) => x.min == _nonText).toList();
      _Pair lowest(List<_Pair> l) => l.reduce((_Pair a, _Pair b) => a.ratio <= b.ratio ? a : b);
      final _Pair lt = lowest(text);
      final _Pair ln = lowest(nonText);
      // ignore: avoid_print
      print(
        '[$name] ${pairs.length} pairs; lowest text ${lt.ratio.toStringAsFixed(2)} (${lt.name}); '
        'lowest non-text ${ln.ratio.toStringAsFixed(2)} (${ln.name})',
      );
      final List<String> failed = <String>[
        for (final _Pair x in pairs)
          if (x.ratio < x.min) '${x.name}: ${x.ratio.toStringAsFixed(2)} < ${x.min}',
      ];
      expect(failed, isEmpty, reason: failed.join('\n'));
    });
  }

  test('the contrast formula matches the reference values', () {
    expect(Contrast.ratio(const Color(0xFF000000), const Color(0xFFFFFFFF)), closeTo(21, 0.01));
    expect(Contrast.ratio(const Color(0xFF777777), const Color(0xFFFFFFFF)), closeTo(4.48, 0.02));
    expect(Contrast.ratio(const Color(0xFFFFFFFF), const Color(0xFFFFFFFF)), closeTo(1, 0.001));
  });

  test('signal is the accent, and the page tokens keep their data-model values', () {
    expect(AppColors.light.signal, AppColors.light.accent);
    expect(AppColors.dark.signal, AppColors.dark.accent);
    expect(AppColors.dark.canvas, const Color(0xFF05060B));
    expect(AppColors.light.primary, const Color(0xFF5B47E0));
    expect(AppColors.dark.primary, const Color(0xFF9A8CFF));
    expect(AppColors.light.chart, hasLength(6));
    expect(AppColors.dark.temperature, hasLength(6));
    expect(AppColors.light.tagPalette, hasLength(8));
    expect(AppColors.departmentHues, hasLength(8));
  });
}
