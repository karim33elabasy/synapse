import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/gallery_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/features/dev_gallery/presentation/sections/ad_cash_component_sections.dart';
import 'package:synapse/features/dev_gallery/presentation/sections/catalog_widget_sections.dart';
import 'package:synapse/features/dev_gallery/presentation/sections/engine_component_sections.dart';
import 'package:synapse/features/dev_gallery/presentation/sections/foundation_sections.dart';
import 'package:synapse/features/dev_gallery/presentation/sections/frame_meter_section.dart';
import 'package:synapse/features/dev_gallery/presentation/sections/glass_sections.dart';
import 'package:synapse/features/dev_gallery/presentation/sections/growth_component_sections.dart';
import 'package:synapse/features/dev_gallery/presentation/sections/growth_report_component_sections.dart';
import 'package:synapse/features/dev_gallery/presentation/sections/hairline_sections.dart';
import 'package:synapse/features/dev_gallery/presentation/sections/input_sections.dart';
import 'package:synapse/features/dev_gallery/presentation/sections/surface_sections.dart';
import 'package:synapse/features/dev_gallery/presentation/sections/test_tools_section.dart';

/// Every shared component in every state. Language and appearance switches are in the top
/// bar. Reachable only when dev tools are on (debug builds and the review build).
class GalleryScreen extends StatelessWidget {
  const GalleryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          AppPageHeader(title: GalleryStrings.title.tr()),
          Padding(
            padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s16),
            child: Text(
              GalleryStrings.intro.tr(),
              style: context.type.body.copyWith(color: context.colors.textSecondary),
            ),
          ),
          const FoundationSections(),
          const InputSections(),
          const CatalogWidgetSections(),
          const SurfaceSections(),
          const GlassSections(),
          const HairlineSections(),
          const GrowthComponentSections(),
          const EngineComponentSections(),
          const AdCashComponentSections(),
          const GrowthReportComponentSections(),
          const FrameMeterSection(),
          const TestToolsSection(),
        ],
      ),
    );
  }
}
