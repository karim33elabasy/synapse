import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/gallery_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/features/dev_gallery/presentation/sections/engine_samples.dart';
import 'package:synapse/features/dev_gallery/presentation/sections/gallery_section.dart';

/// The Automation components of specs/017 in their main states (step cards with lanes, condition builder, coach,
/// funnel, rating card, template states), as in the approved mock-up.
class EngineComponentSections extends StatefulWidget {
  const EngineComponentSections({super.key});

  @override
  State<EngineComponentSections> createState() => _EngineComponentSectionsState();
}

class _EngineComponentSectionsState extends State<EngineComponentSections> {
  bool _any = false;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    void noop() {}
    return GallerySection(
      title: GalleryStrings.engine.tr(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s24,
        children: <Widget>[
          GalleryExample(
            label: GalleryStrings.templateStatus.tr(),
            child: EngineSamples.templateStatuses(),
          ),
          GalleryExample(
            label: GalleryStrings.stepCard.tr(),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: AppSizes.formMax),
              child: EngineSamples.steps(context, onPressed: noop),
            ),
          ),
          GalleryExample(
            label: GalleryStrings.conditionBuilder.tr(),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: AppSizes.sheetWide),
              child: EngineSamples.conditions(
                context,
                any: _any,
                onJoin: (bool v) => setState(() => _any = v),
              ),
            ),
          ),
          GalleryExample(
            label: GalleryStrings.coachPanel.tr(),
            child: Container(
              width: AppSizes.coachPanel,
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(AppSizes.r12),
                border: Border.all(color: c.border),
              ),
              child: EngineSamples.coach(context),
            ),
          ),
          GalleryExample(
            label: GalleryStrings.stepFunnel.tr(),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: AppSizes.sheetWide),
              child: EngineSamples.funnel(context),
            ),
          ),
          GalleryExample(
            label: GalleryStrings.ratingCard.tr(),
            child: SizedBox(width: AppSizes.inboxPane, child: EngineSamples.ratings(context)),
          ),
        ],
      ),
    );
  }
}
