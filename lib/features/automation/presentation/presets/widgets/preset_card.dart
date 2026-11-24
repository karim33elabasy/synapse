import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/features/automation/domain/entities/preset.dart';

/// One preset (ui-contract "Presets"): name, description, what it holds, the draft-wording mark and
/// **Apply to this clinic**.
class PresetCard extends StatelessWidget {
  const PresetCard({required this.preset, required this.onApply, super.key});

  final Preset preset;
  final VoidCallback onApply;

  @override
  Widget build(BuildContext context) {
    final String lang = context.locale.languageCode;
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final String? description = preset.descriptionIn(lang);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSizes.s8,
        children: <Widget>[
          Row(
            spacing: AppSizes.s8,
            children: <Widget>[
              Expanded(
                child: Text(
                  preset.nameIn(lang),
                  style: t.bodyStrong,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (preset.draftWording) ...<Widget>[
                AppStatusChip(
                  label: AutomationStrings.presetsDraftWording.tr(),
                  tone: AppTone.warning,
                  icon: AppIcons.draft,
                ),
                AppInfoTip(body: AutomationStrings.presetsDraftWordingTip.tr()),
              ],
            ],
          ),
          if (description != null)
            Text(
              description,
              style: t.body.copyWith(color: c.textSecondary),
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
            ),
          Text(
            AutomationStrings.presetsHolds.tr(
              args: <String>[
                '${preset.flows}',
                '${preset.rules}',
                '${preset.templates}',
                '${preset.tags}',
              ],
            ),
            style: t.caption.copyWith(color: c.textSecondary),
          ),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: AppButton(
              key: ValueKey<String>('preset_apply_${preset.key}'),
              label: AutomationStrings.presetsApply.tr(),
              variant: AppButtonVariant.soft,
              icon: AppIcons.download,
              onPressed: onApply,
            ),
          ),
        ],
      ),
    );
  }
}
