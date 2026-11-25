import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/gallery_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/features/dev_gallery/presentation/sections/ad_cash_samples.dart';
import 'package:synapse/features/dev_gallery/presentation/sections/gallery_section.dart';

/// The components of specs/018 (value marks, key figures with and without loading, the tree table) with the
/// sample account's October figures, as in the mock-up (specs/018-ad-to-cash/mockup/ad-to-cash.html).
class AdCashComponentSections extends StatelessWidget {
  const AdCashComponentSections({super.key});

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return GallerySection(
      title: GalleryStrings.adCash.tr(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s24,
        children: <Widget>[
          GalleryExample(label: GalleryStrings.valueMark.tr(), child: AdCashSamples.marks()),
          GalleryExample(label: GalleryStrings.kpiTile.tr(), child: AdCashSamples.kpis(context)),
          GalleryExample(
            label: GalleryStrings.kpiTile.tr(),
            child: AdCashSamples.kpis(context, loading: true),
          ),
          GalleryExample(
            label: GalleryStrings.treeTable.tr(),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: c.surface,
                border: Border.all(color: c.border),
                borderRadius: BorderRadius.circular(AppSizes.rLg),
              ),
              child: AdCashSamples.tree(),
            ),
          ),
        ],
      ),
    );
  }
}
