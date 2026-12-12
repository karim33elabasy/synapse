import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_value_text.dart';
import 'package:synapse/core/widgets/phone_country_button.dart';
import 'package:synapse/features/patients/domain/entities/patient_gender.dart';
import 'package:synapse/features/patients/domain/validators/patient_validators.dart';
import 'package:synapse/features/patients/presentation/widgets/edit_patient_form.dart';
import 'package:synapse/features/patients/presentation/widgets/guardian_section.dart';

/// The fields of the edit sheet, in one column. [phoneMatches] is placed right under
/// the phone field when the new number already belongs to someone.
class EditPatientFields extends StatelessWidget {
  const EditPatientFields({
    required this.form,
    required this.errors,
    required this.onChanged,
    required this.onPhoneChanged,
    this.phoneMatches,
    this.nationalIdLabel,
    this.nationalIdWarning,
    this.nationalIdMatches,
    this.onNationalIdChanged,
    this.heardField,
    super.key,
  });

  final EditPatientForm form;

  /// Field name to translated message.
  final Map<String, String> errors;

  /// A field changed: clear its error and rebuild.
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onPhoneChanged;
  final Widget? phoneMatches;

  /// The clinic's name for the national ID (e.g. Iqama); falls back to the default label.
  final String? nationalIdLabel;

  /// A soft warning under the ID field (loose mode, or an EG ID that does not add up).
  final String? nationalIdWarning;
  final Widget? nationalIdMatches;
  final ValueChanged<String>? onNationalIdChanged;

  /// "How did you hear about us?", shown under the ID; null when the clinic's list is empty.
  final Widget? heardField;

  Widget _field(
    String field,
    TextEditingController controller, {
    required String label,
    String? hint,
    AppTextFieldKind kind = AppTextFieldKind.text,
    bool optional = true,
    int? maxLength,
    ValueChanged<String>? alsoOnChanged,
    Widget? suffix,
  }) {
    return AppTextField(
      key: ValueKey<String>('edit_$field'),
      controller: controller,
      focusNode: form.focus[field],
      kind: kind,
      label: label,
      hint: hint,
      optionalTag: optional ? PatientsStrings.optional.tr() : null,
      errorText: errors[field],
      maxLength: maxLength,
      suffix: suffix,
      onChanged: (String v) {
        onChanged(field);
        alsoOnChanged?.call(v);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    const SizedBox gap = SizedBox(height: AppSizes.s16);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Container(
          padding: const EdgeInsets.all(AppSizes.s12),
          decoration: BoxDecoration(
            color: c.surfaceSunken,
            borderRadius: BorderRadius.circular(AppSizes.rMd),
          ),
          child: Row(
            children: <Widget>[
              Text(
                PatientsStrings.fieldCode.tr(),
                style: context.type.label.copyWith(color: c.textSecondary),
              ),
              const SizedBox(width: AppSizes.s12),
              AppCodeText(
                form.patient.code,
                style: context.type.bodyStrong.copyWith(color: c.textPrimary),
              ),
              const SizedBox(width: AppSizes.s12),
              Expanded(
                child: Text(
                  PatientsStrings.fieldCodeHint.tr(),
                  textAlign: TextAlign.end,
                  style: context.type.caption.copyWith(color: c.textMuted),
                ),
              ),
            ],
          ),
        ),
        gap,
        _field(
          PatientFields.name,
          form.name,
          label: PatientsStrings.nameLabel.tr(),
          optional: false,
          maxLength: PatientValidators.nameMax,
        ),
        gap,
        _field(
          PatientFields.phone,
          form.phone,
          label: PatientsStrings.phoneLabel.tr(),
          kind: AppTextFieldKind.phone,
          optional: false,
          alsoOnChanged: onPhoneChanged,
          suffix: PhoneCountryButton(
            controller: form.phone,
            onChanged: (String v) {
              onChanged(PatientFields.phone);
              onPhoneChanged(v);
            },
          ),
        ),
        if (phoneMatches != null) ...<Widget>[gap, phoneMatches!],
        gap,
        _field(
          PatientFields.phone2,
          form.phone2,
          label: PatientsStrings.fieldPhone2.tr(),
          kind: AppTextFieldKind.phone,
          suffix: PhoneCountryButton(
            controller: form.phone2,
            onChanged: (String _) => onChanged(PatientFields.phone2),
          ),
        ),
        gap,
        AppSegmented<PatientGender?>(
          label: PatientsStrings.fieldGender.tr(),
          value: form.gender,
          onChanged: (PatientGender? g) {
            form.gender = g;
            onChanged(PatientFields.name);
          },
          segments: <AppSegment<PatientGender?>>[
            AppSegment<PatientGender?>(value: null, label: PatientsStrings.genderNotSet.tr()),
            AppSegment<PatientGender?>(
              value: PatientGender.female,
              label: PatientsStrings.genderFemale.tr(),
            ),
            AppSegment<PatientGender?>(
              value: PatientGender.male,
              label: PatientsStrings.genderMale.tr(),
            ),
          ],
        ),
        gap,
        AppSegmented<BirthMode>(
          value: form.birthMode,
          onChanged: (BirthMode m) {
            form.birthMode = m;
            onChanged(PatientFields.birthDate);
          },
          segments: <AppSegment<BirthMode>>[
            AppSegment<BirthMode>(
              value: BirthMode.date,
              label: PatientsStrings.editUseBirthDate.tr(),
            ),
            AppSegment<BirthMode>(value: BirthMode.age, label: PatientsStrings.editUseAge.tr()),
          ],
        ),
        const SizedBox(height: AppSizes.s8),
        if (form.birthMode == BirthMode.date)
          _field(
            PatientFields.birthDate,
            form.birth,
            label: PatientsStrings.fieldBirthDate.tr(),
            hint: PatientsStrings.editBirthDateHint.tr(),
            kind: AppTextFieldKind.phone,
          )
        else
          _field(
            PatientFields.age,
            form.age,
            label: PatientsStrings.fieldAge.tr(),
            hint: PatientsStrings.editAgeHint.tr(),
            kind: AppTextFieldKind.number,
            maxLength: 3,
          ),
        gap,
        _field(
          PatientFields.area,
          form.area,
          label: PatientsStrings.fieldArea.tr(),
          maxLength: PatientValidators.areaMax,
        ),
        gap,
        _field(
          PatientFields.notes,
          form.notes,
          label: PatientsStrings.fieldNotes.tr(),
          kind: AppTextFieldKind.multiline,
          maxLength: PatientValidators.notesMax,
        ),
        gap,
        _field(
          PatientFields.nationalId,
          form.nationalId,
          label: nationalIdLabel ?? PatientsStrings.nationalId.tr(),
          kind: AppTextFieldKind.phone,
          maxLength: PatientValidators.nationalIdMax,
          alsoOnChanged: onNationalIdChanged,
        ),
        if (nationalIdWarning != null)
          Padding(
            key: const ValueKey<String>('edit_national_id_warning'),
            padding: const EdgeInsetsDirectional.only(top: AppSizes.s4),
            child: Text(nationalIdWarning!, style: context.type.caption.copyWith(color: c.warning)),
          ),
        if (nationalIdMatches != null) ...<Widget>[
          const SizedBox(height: AppSizes.s8),
          nationalIdMatches!,
        ],
        if (heardField != null) ...<Widget>[gap, heardField!],
        gap,
        _field(
          PatientFields.email,
          form.email,
          label: PatientsStrings.emailLabel.tr(),
          maxLength: PatientValidators.emailMax,
        ),
        gap,
        // Only in the edit form, empty by default (review A item 10): the voice says the written name.
        _field(
          PatientFields.spokenName,
          form.spokenName,
          label: PatientsStrings.spokenNameLabel.tr(),
          hint: PatientsStrings.spokenNameHint.tr(),
          maxLength: PatientValidators.nameMax,
        ),
        gap,
        GuardianSection(form: form, errors: errors, onChanged: onChanged),
      ],
    );
  }
}
