import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_list_tile.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_value_text.dart';
import 'package:synapse/features/patients/domain/entities/patient_summary_entity.dart';
import 'package:synapse/features/patients/domain/entities/person_stage.dart';
import 'package:synapse/features/patients/presentation/widgets/person_stage_chip.dart';

/// Shown when the phone being typed already belongs to registered people:
/// "Same person, or a family member?" (specs/031 shared numbers: a family member is reached through the
/// number's owner with a relation; or the number changed hands and is the new person's now).
class PhoneMatchesPanel extends StatefulWidget {
  const PhoneMatchesPanel({
    required this.matches,
    required this.onSamePerson,
    required this.onFamilyMember,
    this.onChangedHands,
    this.isSaving = false,
    super.key,
  });

  final List<PatientSummaryEntity> matches;
  final ValueChanged<PatientSummaryEntity> onSamePerson;

  /// A family member on the number, with their relation to its owner.
  final ValueChanged<PhoneRelation> onFamilyMember;

  /// The number changed hands (null where it does not apply, as when editing).
  final VoidCallback? onChangedHands;
  final bool isSaving;

  @override
  State<PhoneMatchesPanel> createState() => _PhoneMatchesPanelState();
}

class _PhoneMatchesPanelState extends State<PhoneMatchesPanel> {
  PhoneRelation _relation = PhoneRelation.other;

  @override
  Widget build(BuildContext context) {
    final List<PatientSummaryEntity> matches = widget.matches;
    final ValueChanged<PatientSummaryEntity> onSamePerson = widget.onSamePerson;
    final bool isSaving = widget.isSaving;
    final AppColors c = context.colors;
    return Container(
      key: const ValueKey<String>('phone_matches_panel'),
      padding: const EdgeInsets.all(AppSizes.s16),
      decoration: BoxDecoration(
        color: c.infoSoft,
        borderRadius: BorderRadius.circular(AppSizes.rLg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(AppIcons.family, size: 20, color: c.info),
              const SizedBox(width: AppSizes.s8),
              Expanded(
                child: Text(
                  PatientsStrings.samePhoneQuestion.tr(),
                  style: context.type.bodyStrong.copyWith(color: c.textPrimary),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSizes.s4),
          Text(
            PatientsStrings.samePhoneExplain.tr(),
            style: context.type.caption.copyWith(color: c.textSecondary),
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
                  subtitle: AppCodeText(
                    p.code,
                    style: context.type.caption.copyWith(color: c.textMuted),
                  ),
                  trailing: AppButton(
                    key: ValueKey<String>('same_person_${p.id}'),
                    label: PatientsStrings.samePerson.tr(),
                    variant: AppButtonVariant.secondary,
                    onPressed: () => onSamePerson(p),
                  ),
                ),
              ),
            ),
          const SizedBox(height: AppSizes.s4),
          AppSelect<PhoneRelation>(
            key: const ValueKey<String>('family_relation'),
            items: PhoneRelation.choices,
            labelOf: (PhoneRelation r) => phoneRelationLabel(r).tr(),
            value: _relation,
            label: PatientsStrings.familyRelationLabel.tr(),
            placeholder: PatientsStrings.relOther.tr(),
            onChanged: (PhoneRelation r) => setState(() => _relation = r),
          ),
          const SizedBox(height: AppSizes.s8),
          AppButton(
            key: const ValueKey<String>('family_member'),
            label: PatientsStrings.familyMember.tr(),
            icon: AppIcons.add,
            expand: true,
            isLoading: isSaving,
            onPressed: () => widget.onFamilyMember(_relation),
          ),
          if (widget.onChangedHands != null) ...<Widget>[
            const SizedBox(height: AppSizes.s8),
            AppButton(
              key: const ValueKey<String>('number_changed_hands'),
              label: PatientsStrings.phonesChangedHands.tr(),
              variant: AppButtonVariant.ghost,
              expand: true,
              onPressed: isSaving ? null : widget.onChangedHands,
            ),
            Text(
              PatientsStrings.phonesChangedHandsBody.tr(),
              style: context.type.caption.copyWith(color: c.textMuted),
            ),
          ],
        ],
      ),
    );
  }
}
