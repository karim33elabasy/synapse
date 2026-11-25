import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/gallery_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/hairline/hairline_figure.dart';
import 'package:synapse/features/dev_gallery/presentation/sections/gallery_section.dart';

/// The five Hairline figures (specs/020 US6): each on its own plate, with an intensity slider and
/// a play switch, and the same figure on the three surfaces the app has, plate matching each.
class HairlineSections extends StatefulWidget {
  const HairlineSections({super.key});

  @override
  State<HairlineSections> createState() => _HairlineSectionsState();
}

class _HairlineSectionsState extends State<HairlineSections> {
  double _intensity = 0.5;
  bool _play = false;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return GallerySection(
      title: GalleryStrings.hairline.tr(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s16,
        children: <Widget>[
          Text(
            GalleryStrings.hairlineIntro.tr(),
            style: context.type.body.copyWith(color: c.textSecondary),
          ),
          Wrap(
            spacing: AppSizes.s24,
            runSpacing: AppSizes.s8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(GalleryStrings.hairlineIntensity.tr(), style: context.type.label),
                  SizedBox(
                    width: 220,
                    child: Slider(
                      value: _intensity,
                      onChanged: (double v) => setState(() => _intensity = v),
                    ),
                  ),
                  Text(_intensity.toStringAsFixed(2), style: context.type.mono),
                ],
              ),
              AppCheckbox(
                value: _play,
                label: GalleryStrings.hairlinePlay.tr(),
                onChanged: (bool v) => setState(() => _play = v),
              ),
            ],
          ),
          Wrap(
            spacing: AppSizes.s16,
            runSpacing: AppSizes.s16,
            children: <Widget>[
              for (final HairlineFigureKind kind in HairlineFigureKind.values)
                GalleryExample(
                  label: kind.name,
                  // A solid surface of its own: the section card is glass, and the plate must be
                  // the exact colour beneath.
                  child: Container(
                    width: 260,
                    padding: const EdgeInsets.all(AppSizes.s8),
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: BorderRadius.circular(AppSizes.rLg),
                      border: Border.all(color: c.border),
                    ),
                    child: HairlineFigure(
                      kind: kind,
                      intensity: _intensity,
                      play: _play,
                      plate: c.surface,
                    ),
                  ),
                ),
            ],
          ),
          Text(GalleryStrings.hairlineSurfaces.tr(), style: context.type.label),
          Wrap(
            spacing: AppSizes.s16,
            runSpacing: AppSizes.s16,
            children: <Widget>[
              _OnSurface(
                label: GalleryStrings.hairlineSurfaceCanvas.tr(),
                surface: c.canvas,
                border: c.border,
              ),
              _OnSurface(
                label: GalleryStrings.hairlineSurfaceCard.tr(),
                surface: c.surface,
                border: c.border,
              ),
              _OnSurface(
                label: GalleryStrings.hairlineSurfaceSunken.tr(),
                surface: c.surfaceSunken,
                border: c.border,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Terrain on a flat surface colour, its plate the same colour.
class _OnSurface extends StatelessWidget {
  const _OnSurface({required this.label, required this.surface, required this.border});

  final String label;
  final Color surface;
  final Color border;

  @override
  Widget build(BuildContext context) {
    return GalleryExample(
      label: label,
      child: Container(
        width: 260,
        padding: const EdgeInsets.all(AppSizes.s8),
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(AppSizes.rLg),
          border: Border.all(color: border),
        ),
        child: HairlineFigure(kind: HairlineFigureKind.terrain, plate: surface),
      ),
    );
  }
}
