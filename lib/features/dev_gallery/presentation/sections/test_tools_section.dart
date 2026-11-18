import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/gallery_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/features/dev_gallery/presentation/sections/gallery_section.dart';

/// Gallery › Test tools: pages for trying parts of the app on this PC (the speech test).
class TestToolsSection extends StatelessWidget {
  const TestToolsSection({super.key});

  @override
  Widget build(BuildContext context) {
    return GallerySection(
      title: GalleryStrings.testTools.tr(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSizes.s12,
        children: <Widget>[
          Text(
            GalleryStrings.testToolsIntro.tr(),
            style: context.type.body.copyWith(color: context.colors.textSecondary),
          ),
          AppButton(
            key: const ValueKey<String>('gallery_speech_test'),
            label: GalleryStrings.openSpeechTest.tr(),
            icon: AppIcons.testTools,
            variant: AppButtonVariant.secondary,
            onPressed: () => context.push(AppRoutes.speechTest),
          ),
        ],
      ),
    );
  }
}
