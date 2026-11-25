import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_list_tile.dart';
import 'package:synapse/core/widgets/app_value_text.dart';
import 'package:synapse/features/patients/domain/entities/patient_summary_entity.dart';

/// "Another patient has this ID": open that file or keep both. Merge is offered only
/// to staff who may merge.
class NationalIdMatchesPanel extends StatelessWidget {
  const NationalIdMatchesPanel({
    required this.matches,
    required this.onOpen,
    required this.onKeepBoth,
    this.canMerge = false,
    super.key,
  });

  final List<PatientSummaryEntity> matches;
  final ValueChanged<PatientSummaryEntity> onOpen;
  final VoidCallback onKeepBoth;
  final bool canMerge;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return Container(
      key: const ValueKey<String>('national_id_matches_panel'),
      padding: const EdgeInsets.all(AppSizes.s16),
      decoration: BoxDecoration(
        color: c.warningSoft,
        borderRadius: BorderRadius.circular(AppSizes.rLg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(AppIcons.family, size: 20, color: c.warning),
              const SizedBox(width: AppSizes.s8),
              Expanded(
                child: Text(
                  PatientsStrings.nationalIdDuplicate.tr(
                    args: <String>[matches.map((PatientSummaryEntity p) => p.code).join(', ')],
                  ),
                  style: context.type.bodyStrong.copyWith(color: c.textPrimary),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSizes.s12),
          for (final PatientSummaryEntity p in matches)
            Padding(
              padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s8),
              child: Container(
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(AppSizes.rMd),
                  border: Border.all(color: c.border),
                ),
                child: AppListTile(
                  title: p.fullName,
                  subtitle: AppCodeText(
                    p.code,
                    style: context.type.caption.copyWith(color: c.textMuted),
                  ),
                  trailing: AppButton(
                    key: ValueKey<String>('nid_open_${p.id}'),
                    label: PatientsStrings.nationalIdOpen.tr(),
                    variant: AppButtonVariant.secondary,
                    onPressed: () => onOpen(p),
                  ),
                ),
              ),
            ),
          Row(
            children: <Widget>[
              AppButton(
                key: const ValueKey<String>('nid_keep_both'),
                label: PatientsStrings.nationalIdKeepBoth.tr(),
                variant: AppButtonVariant.secondary,
                onPressed: onKeepBoth,
              ),
              if (canMerge) ...<Widget>[
                const SizedBox(width: AppSizes.s8),
                Text(
                  PatientsStrings.mergeAction.tr(),
                  key: const ValueKey<String>('nid_merge_hint'),
                  style: context.type.caption.copyWith(color: c.textSecondary),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
