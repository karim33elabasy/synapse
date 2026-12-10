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

/// "A patient with a similar name is already registered": a warning, never a block. **Open existing** goes to that
/// file; **Create anyway** registers the new person.
class NameMatchesPanel extends StatelessWidget {
  const NameMatchesPanel({
    required this.matches,
    required this.onOpen,
    required this.onCreateAnyway,
    this.isSaving = false,
    super.key,
  });

  final List<PatientSummaryEntity> matches;
  final ValueChanged<PatientSummaryEntity> onOpen;
  final VoidCallback onCreateAnyway;
  final bool isSaving;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    return Container(
      key: const ValueKey<String>('name_matches_panel'),
      padding: const EdgeInsets.all(AppSizes.s16),
      decoration: BoxDecoration(
        color: c.warningSoft,
        borderRadius: BorderRadius.circular(AppSizes.rLg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(AppIcons.warning, size: 20, color: c.warning),
              const SizedBox(width: AppSizes.s8),
              Expanded(
                child: Text(
                  PatientsStrings.nameMatchTitle.tr(),
                  style: t.bodyStrong.copyWith(color: c.textPrimary),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSizes.s4),
          Text(
            PatientsStrings.nameMatchBody.tr(),
            style: t.caption.copyWith(color: c.textSecondary),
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
                  leading: AppAvatar(name: p.fullName),
                  title: p.fullName,
                  subtitle: Wrap(
                    spacing: AppSizes.s8,
                    children: <Widget>[
                      AppPhoneText(p.phone, style: t.caption.copyWith(color: c.textMuted)),
                      Text(p.code, style: t.caption.copyWith(color: c.textMuted)),
                    ],
                  ),
                  trailing: AppButton(
                    key: ValueKey<String>('name_match_open_${p.id}'),
                    label: PatientsStrings.nameMatchOpen.tr(),
                    variant: AppButtonVariant.secondary,
                    onPressed: isSaving ? null : () => onOpen(p),
                  ),
                ),
              ),
            ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton(
              key: const ValueKey<String>('name_match_create_anyway'),
              label: PatientsStrings.nameMatchCreate.tr(),
              variant: AppButtonVariant.ghost,
              onPressed: isSaving ? null : onCreateAnyway,
            ),
          ),
        ],
      ),
    );
  }
}
