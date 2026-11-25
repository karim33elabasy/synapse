import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/gallery_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_gradients.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/theme/contrast.dart';
import 'package:synapse/features/dev_gallery/presentation/sections/gallery_section.dart';

/// Colour tokens, type styles, spacing and radius.
class FoundationSections extends StatelessWidget {
  const FoundationSections({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        GallerySection(title: GalleryStrings.colors.tr(), child: const _TokenSwatches()),
        GallerySection(title: GalleryStrings.type.tr(), child: const _TypographySpecimen()),
      ],
    );
  }
}

// Specimen text: fixed samples in each script, shown in both languages on purpose (not interface copy).
const String _englishParagraph =
    'Reception keeps the day moving: check in, collect, and move on. Every figure lines up, '
    'so a column of money reads at a glance.';
const String _arabicParagraph =
    'الاستقبال بيحافظ على إيقاع اليوم: تسجيل الحضور والتحصيل بسرعة. كل رقم في مكانه، '
    'فعمود الفلوس بيتقري من أول نظرة.';
const String _mixedTitle = 'Synapse كسّبك';
const List<(String, int)> _amountRows = <(String, int)>[
  ('Consultation', 35000),
  ('Laser session', 120050),
  ('Follow-up', 8888),
  ('Product', 111111),
];

/// The type scale in both scripts, the figure and mono styles, the numerals demo, a mixed-script
/// title and two paragraphs side by side (the direction page's type block).
class _TypographySpecimen extends StatelessWidget {
  const _TypographySpecimen();

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography en = AppTypography.forLocale(const Locale('en'));
    final AppTypography ar = AppTypography.forLocale(const Locale('ar'));
    final Map<String, TextStyle Function(AppTypography)> scale =
        <String, TextStyle Function(AppTypography)>{
          'display 40/46': (AppTypography t) => t.display,
          'headline 26/34': (AppTypography t) => t.headline,
          'title 18/26': (AppTypography t) => t.title,
          'subtitle 16/24': (AppTypography t) => t.subtitle,
          'body 14/24': (AppTypography t) => t.body,
          'bodyStrong 14/24': (AppTypography t) => t.bodyStrong,
          'label 13/18': (AppTypography t) => t.label,
          'caption 12/16': (AppTypography t) => t.caption,
          'figure 44/48': (AppTypography t) => t.figure,
          'mono 13/18': (AppTypography t) => t.mono,
        };
    final TextStyle tokenName = en.mono.copyWith(color: c.textMuted);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        for (final MapEntry<String, TextStyle Function(AppTypography)> e in scale.entries)
          Padding(
            padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s8),
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSizes.s16,
              runSpacing: AppSizes.s4,
              children: <Widget>[
                SizedBox(width: 132, child: Text(e.key, style: tokenName)),
                Text(
                  'Synapse 0123456789',
                  textDirection: ui.TextDirection.ltr,
                  style: e.value(en).copyWith(color: c.textPrimary),
                ),
                Text(
                  GalleryStrings.sampleName.tr(),
                  textDirection: ui.TextDirection.rtl,
                  style: e.value(ar).copyWith(color: c.textPrimary),
                ),
              ],
            ),
          ),
        const SizedBox(height: AppSizes.s16),
        Text(
          '0101 234 5678 · LOC-A-000123',
          textDirection: ui.TextDirection.ltr,
          style: en.numeric(en.title).copyWith(color: c.textPrimary),
        ),
        const SizedBox(height: AppSizes.s16),
        Wrap(
          spacing: AppSizes.s32,
          runSpacing: AppSizes.s16,
          children: <Widget>[
            const _AmountColumn(rows: _amountRows),
            Directionality(
              textDirection: ui.TextDirection.ltr,
              child: Text(_mixedTitle, style: en.headline.copyWith(color: c.textPrimary)),
            ),
          ],
        ),
        const SizedBox(height: AppSizes.s16),
        Wrap(
          spacing: AppSizes.s32,
          runSpacing: AppSizes.s16,
          children: <Widget>[
            SizedBox(
              width: 340,
              child: Text(
                _englishParagraph,
                textDirection: ui.TextDirection.ltr,
                style: en.body.copyWith(color: c.textPrimary),
              ),
            ),
            SizedBox(
              width: 340,
              child: Text(
                _arabicParagraph,
                textDirection: ui.TextDirection.rtl,
                style: ar.body.copyWith(color: c.textPrimary),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// An amount column with a total, to show that tabular digits line up.
class _AmountColumn extends StatelessWidget {
  const _AmountColumn({required this.rows});

  final List<(String, int)> rows;

  static String _fmt(int minor) {
    final String whole = (minor ~/ 100).toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (Match m) => ',',
    );
    return '$whole.${(minor % 100).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final int total = rows.fold<int>(0, (int a, (String, int) r) => a + r.$2);
    Widget line(String name, int minor, {bool strong = false}) => Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        Text(name, style: (strong ? t.bodyStrong : t.body).copyWith(color: c.textSecondary)),
        Text(
          _fmt(minor),
          textDirection: ui.TextDirection.ltr,
          style: t.numeric(strong ? t.bodyStrong : t.body).copyWith(color: c.textPrimary),
        ),
      ],
    );
    return SizedBox(
      width: 280,
      child: Column(
        children: <Widget>[
          for (final (String, int) r in rows) line(r.$1, r.$2),
          Divider(color: c.border, height: AppSizes.s16),
          line('Total', total, strong: true),
        ],
      ),
    );
  }
}

/// One colour token: its name, the colour, and a contrast ratio against [against] when it is a
/// text or line colour that sits on another token.
class _Swatch {
  const _Swatch(this.name, this.color, {this.against, this.onTop = false});

  final String name;
  final Color color;

  /// The colour this one is read on; the ratio is shown under the name.
  final Color? against;

  /// True when the colour is drawn on top of [against] (text), false when it is the ground.
  final bool onTop;
}

// Names of tokens and sample glyphs: code identifiers, not interface copy.
const String _gradientsCaption = 'primaryGradient · primaryGradientHover · brandGradient';
const String _chartCaption = 'chart (3:1 on surface)';
const String _temperatureCaption = 'temperature (fg on bg)';
const String _tagsCaption = 'tagPalette (fg on bg)';
const String _huesCaption = 'departmentHues (3:1 on surface)';
const String _radiusCaption = 'radius: rXs 5 · rSm 9 · rMd 12 · rLg 18 · rXl 26 · rFull';
const String _sampleLetters = 'Aa';
const String _sampleBrand = 'Synapse 12';

String _ratioText(double ratio) => '${ratio.toStringAsFixed(2)}:1';

String _pairHex(TagColors pair) => '${_hex(pair.fg)} / ${_hex(pair.bg)}';

String _hex(Color v) {
  final String h = v.toARGB32().toRadixString(16).padLeft(8, '0').toUpperCase();
  return v.a >= 1 ? '#${h.substring(2)}' : '#$h';
}

/// Every colour token of the current theme with its hex and live contrast, then the gradients,
/// chart series, lead temperatures, tag colours and department hues.
class _TokenSwatches extends StatelessWidget {
  const _TokenSwatches();

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final Map<String, List<_Swatch>> groups = <String, List<_Swatch>>{
      'surface': <_Swatch>[
        _Swatch('canvas', c.canvas),
        _Swatch('surface', c.surface),
        _Swatch('surfaceSunken', c.surfaceSunken),
        _Swatch('surfaceRaised', c.surfaceRaised),
        _Swatch('border', c.border),
        _Swatch('borderControl', c.borderControl, against: c.surface),
      ],
      'text': <_Swatch>[
        _Swatch('textPrimary', c.textPrimary, against: c.surface, onTop: true),
        _Swatch('textSecondary', c.textSecondary, against: c.surface, onTop: true),
        _Swatch('textMuted', c.textMuted, against: c.surface, onTop: true),
      ],
      'brand': <_Swatch>[
        _Swatch('primary', c.primary, against: c.surface),
        _Swatch('primaryHover', c.primaryHover),
        _Swatch('primaryPressed', c.primaryPressed),
        _Swatch('primarySoft', c.primarySoft),
        _Swatch('onPrimary', c.onPrimary, against: c.primary, onTop: true),
        _Swatch('accent', c.accent, against: c.surface),
        _Swatch('signal (= accent)', c.signal),
        _Swatch('onBrand', AppColors.onBrand, against: c.brandGradient.first, onTop: true),
      ],
      'rail': <_Swatch>[
        _Swatch('rail', c.rail),
        _Swatch('onRail', c.onRail, against: c.rail, onTop: true),
        _Swatch('onRailStrong', c.onRailStrong, against: c.rail, onTop: true),
        _Swatch('railActive', c.railActive),
      ],
      'meaning': <_Swatch>[
        _Swatch('success', c.success, against: c.successSoft, onTop: true),
        _Swatch('successSoft', c.successSoft),
        _Swatch('warning', c.warning, against: c.warningSoft, onTop: true),
        _Swatch('warningSoft', c.warningSoft),
        _Swatch('danger', c.danger, against: c.dangerSoft, onTop: true),
        _Swatch('dangerSoft', c.dangerSoft),
        _Swatch('info', c.info, against: c.infoSoft, onTop: true),
        _Swatch('infoSoft', c.infoSoft),
        _Swatch('care', c.care, against: c.careSoft, onTop: true),
        _Swatch('careSoft', c.careSoft),
        _Swatch('sales', c.sales, against: c.salesSoft, onTop: true),
        _Swatch('salesSoft', c.salesSoft),
        _Swatch('scrim', c.scrim),
        _Swatch('shadow', c.shadow),
      ],
      'glass': <_Swatch>[
        _Swatch('glassFill', c.glassFill),
        _Swatch('glassFillStrong', c.glassFillStrong),
        _Swatch('glassHighlight', c.glassHighlight),
        _Swatch('glassBorder', c.glassBorder),
        _Swatch('topBarFill', c.topBarFill),
        _Swatch('paneFill', c.paneFill),
        _Swatch('overlayFill', c.overlayFill),
        _Swatch('overlayFillOpaque', c.overlayFillOpaque),
        _Swatch('ambientA', c.ambientA),
        _Swatch('ambientB', c.ambientB),
        _Swatch('glow', c.glow),
        _Swatch('focusHalo', c.focusHalo),
      ],
      'hairline': <_Swatch>[
        _Swatch('hairline.hi', c.hairline.hi),
        _Swatch('hairline.edge', c.hairline.edge),
        _Swatch('hairline.mid', c.hairline.mid),
        _Swatch('hairline.lo', c.hairline.lo),
      ],
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        for (final MapEntry<String, List<_Swatch>> g in groups.entries) ...<Widget>[
          _Wrapped(<Widget>[for (final _Swatch s in g.value) _SwatchTile(s)]),
          const SizedBox(height: AppSizes.s16),
        ],
        Text(_gradientsCaption, style: t.caption),
        const SizedBox(height: AppSizes.s8),
        _Wrapped(<Widget>[
          _GradientTile('primaryGradient', AppGradients.primary(c), c.primaryGradient),
          _GradientTile(
            'primaryGradientHover',
            AppGradients.primary(c, hover: true),
            c.primaryGradientHover,
          ),
          _GradientTile('brandGradient', AppGradients.brand(c), c.brandGradient),
        ]),
        const SizedBox(height: AppSizes.s16),
        Text(_chartCaption, style: t.caption),
        const SizedBox(height: AppSizes.s8),
        _Wrapped(<Widget>[
          for (int i = 0; i < c.chart.length; i++)
            _SwatchTile(_Swatch('chart[$i]', c.chart[i], against: c.surface)),
        ]),
        const SizedBox(height: AppSizes.s16),
        Text(_temperatureCaption, style: t.caption),
        const SizedBox(height: AppSizes.s8),
        _Wrapped(<Widget>[
          for (int i = 0; i < c.temperature.length; i++)
            _PairTile('temperature[$i]', c.temperature[i]),
        ]),
        const SizedBox(height: AppSizes.s16),
        Text(_tagsCaption, style: t.caption),
        const SizedBox(height: AppSizes.s8),
        _Wrapped(<Widget>[
          for (int i = 0; i < c.tagPalette.length; i++) _PairTile('tag[$i]', c.tagPalette[i]),
        ]),
        const SizedBox(height: AppSizes.s16),
        Text(_huesCaption, style: t.caption),
        const SizedBox(height: AppSizes.s8),
        _Wrapped(<Widget>[
          for (int i = 0; i < AppColors.departmentHues.length; i++)
            _SwatchTile(_Swatch('hue[$i]', AppColors.departmentHues[i], against: c.surface)),
        ]),
        const SizedBox(height: AppSizes.s16),
        Text(_radiusCaption, style: t.caption),
        const SizedBox(height: AppSizes.s8),
        Wrap(
          spacing: AppSizes.s12,
          runSpacing: AppSizes.s12,
          children: <Widget>[
            for (final double r in <double>[
              AppSizes.rXs,
              AppSizes.rSm,
              AppSizes.rMd,
              AppSizes.rLg,
              AppSizes.rXl,
              AppSizes.rFull,
            ])
              Container(
                width: 72,
                height: 48,
                decoration: BoxDecoration(
                  color: c.primarySoft,
                  borderRadius: BorderRadius.circular(r),
                  border: Border.all(color: c.border),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _Wrapped extends StatelessWidget {
  const _Wrapped(this.children);

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Wrap(spacing: AppSizes.s12, runSpacing: AppSizes.s12, children: children);
  }
}

class _SwatchTile extends StatelessWidget {
  const _SwatchTile(this.swatch);

  final _Swatch swatch;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final Color? against = swatch.against;
    final double? ratio = against == null ? null : Contrast.ratio(swatch.color, against);
    return SizedBox(
      width: 132,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          // Translucent tokens are drawn over the canvas, as they are in the app.
          Container(
            height: 48,
            decoration: BoxDecoration(
              color: swatch.onTop ? against : c.canvas,
              borderRadius: BorderRadius.circular(AppSizes.rMd),
              border: Border.all(color: c.border),
            ),
            alignment: AlignmentDirectional.center,
            child: swatch.onTop
                ? Text(_sampleLetters, style: t.title.copyWith(color: swatch.color))
                : Container(
                    decoration: BoxDecoration(
                      color: swatch.color,
                      borderRadius: BorderRadius.circular(AppSizes.rMd),
                    ),
                  ),
          ),
          const SizedBox(height: AppSizes.s4),
          Text(swatch.name, style: t.caption.copyWith(color: c.textPrimary)),
          Text(
            _hex(swatch.color),
            textDirection: ui.TextDirection.ltr,
            style: t.caption.copyWith(color: c.textMuted),
          ),
          if (ratio != null)
            Text(
              _ratioText(ratio),
              textDirection: ui.TextDirection.ltr,
              style: t.caption.copyWith(color: c.textSecondary),
            ),
        ],
      ),
    );
  }
}

class _PairTile extends StatelessWidget {
  const _PairTile(this.name, this.pair);

  final String name;
  final TagColors pair;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    return SizedBox(
      width: 132,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            height: 48,
            decoration: BoxDecoration(
              color: pair.bg,
              borderRadius: BorderRadius.circular(AppSizes.rFull),
              border: Border.all(color: pair.fg.withValues(alpha: 0.35)),
            ),
            alignment: AlignmentDirectional.center,
            child: Text(_sampleLetters, style: t.bodyStrong.copyWith(color: pair.fg)),
          ),
          const SizedBox(height: AppSizes.s4),
          Text(name, style: t.caption.copyWith(color: c.textPrimary)),
          Text(
            _pairHex(pair),
            textDirection: ui.TextDirection.ltr,
            style: t.caption.copyWith(color: c.textMuted),
          ),
          Text(
            _ratioText(Contrast.ratio(pair.fg, pair.bg)),
            textDirection: ui.TextDirection.ltr,
            style: t.caption.copyWith(color: c.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _GradientTile extends StatelessWidget {
  const _GradientTile(this.name, this.gradient, this.stops);

  final String name;
  final LinearGradient gradient;
  final List<Color> stops;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    return SizedBox(
      width: 200,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            height: 48,
            decoration: BoxDecoration(
              gradient: gradient,
              borderRadius: BorderRadius.circular(AppSizes.rMd),
            ),
            alignment: AlignmentDirectional.center,
            child: Text(
              _sampleBrand,
              style: t.bodyStrong.copyWith(
                color: name == 'brandGradient' ? AppColors.onBrand : c.onPrimary,
              ),
            ),
          ),
          const SizedBox(height: AppSizes.s4),
          Text(name, style: t.caption.copyWith(color: c.textPrimary)),
          Text(
            stops.map(_hex).join(' → '),
            textDirection: ui.TextDirection.ltr,
            style: t.caption.copyWith(color: c.textMuted),
          ),
        ],
      ),
    );
  }
}
