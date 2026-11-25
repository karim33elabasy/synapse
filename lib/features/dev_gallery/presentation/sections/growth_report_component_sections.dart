import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/gallery_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/features/dev_gallery/presentation/sections/gallery_section.dart';
import 'package:synapse/features/dev_gallery/presentation/sections/growth_report_samples.dart';

/// The components of specs/019 (the change chip, the funnel, the suggestion card with and without loading) with
/// the growth sample's October figures, as in the mock-up (specs/019-reports/mockup/growth.html).
class GrowthReportComponentSections extends StatelessWidget {
  const GrowthReportComponentSections({super.key});

  @override
  Widget build(BuildContext context) {
    return GallerySection(
      title: GalleryStrings.growthReports.tr(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s24,
        children: <Widget>[
          GalleryExample(label: GalleryStrings.deltaChip.tr(), child: GrowthReportSamples.deltas()),
          GalleryExample(label: GalleryStrings.funnel.tr(), child: GrowthReportSamples.funnel()),
          GalleryExample(
            label: GalleryStrings.suggestionCard.tr(),
            child: GrowthReportSamples.suggestions(),
          ),
          GalleryExample(
            label: GalleryStrings.suggestionCard.tr(),
            child: GrowthReportSamples.suggestions(loading: true),
          ),
        ],
      ),
    );
  }
}
