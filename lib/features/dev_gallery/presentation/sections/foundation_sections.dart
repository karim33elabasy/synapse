import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/gallery_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/features/dev_gallery/presentation/sections/gallery_section.dart';

/// Colour tokens, type styles, spacing and radius.
class FoundationSections extends StatelessWidget {
  const FoundationSections({super.key});

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final Map<String, Color> swatches = <String, Color>{
      'canvas': c.canvas,
      'surface': c.surface,
      'surfaceSunken': c.surfaceSunken,
      'border': c.border,
      'primary': c.primary,
      'primarySoft': c.primarySoft,
      'rail': c.rail,
      'signal': c.signal,
      'success': c.success,
      'successSoft': c.successSoft,
      'warning': c.warning,
      'warningSoft': c.warningSoft,
      'danger': c.danger,
      'dangerSoft': c.dangerSoft,
      'info': c.info,
      'infoSoft': c.infoSoft,
      'textPrimary': c.textPrimary,
      'textSecondary': c.textSecondary,
      'textMuted': c.textMuted,
    };
    final Map<String, TextStyle> styles = <String, TextStyle>{
      'display 32': t.display,
      'headline 24': t.headline,
      'title 18': t.title,
      'subtitle 16': t.subtitle,
      'body 14': t.body,
      'bodyStrong 14': t.bodyStrong,
      'label 13': t.label,
      'caption 12': t.caption,
    };
    return Column(
      children: <Widget>[
        GallerySection(
          title: GalleryStrings.colors.tr(),
          child: Wrap(
            spacing: AppSizes.s12,
            runSpacing: AppSizes.s12,
            children: <Widget>[
              for (final MapEntry<String, Color> e in swatches.entries)
                SizedBox(
                  width: 120,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Container(
                        height: 48,
                        decoration: BoxDecoration(
                          color: e.value,
                          borderRadius: BorderRadius.circular(AppSizes.r8),
                          border: Border.all(color: c.border),
                        ),
                      ),
                      const SizedBox(height: AppSizes.s4),
                      Text(e.key, style: t.caption.copyWith(color: c.textSecondary)),
                    ],
                  ),
                ),
            ],
          ),
        ),
        GallerySection(
          title: GalleryStrings.type.tr(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              for (final MapEntry<String, TextStyle> e in styles.entries)
                Padding(
                  padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s8),
                  child: Text(
                    '${e.key} · ${GalleryStrings.sampleName.tr()} 0123456789',
                    style: e.value.copyWith(color: c.textPrimary),
                  ),
                ),
              Text(
                '0101 234 5678 · LOC-A-000123',
                textDirection: ui.TextDirection.ltr,
                style: t.numeric(t.title).copyWith(color: c.textPrimary),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
