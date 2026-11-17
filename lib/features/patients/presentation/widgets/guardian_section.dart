import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/phone_country_button.dart';
import 'package:synapse/features/patients/presentation/widgets/edit_patient_form.dart';

/// Who brings the patient: name, phone and relation. Optional; never blocks saving.
class GuardianSection extends StatelessWidget {
  const GuardianSection({
    required this.form,
    required this.errors,
    required this.onChanged,
    super.key,
  });

  final EditPatientForm form;
  final Map<String, String> errors;
  final ValueChanged<String> onChanged;

  Widget _field(
    String key,
    TextEditingController controller,
    String label, {
    AppTextFieldKind kind = AppTextFieldKind.text,
    Widget? suffix,
    String? errorText,
  }) {
    return AppTextField(
      key: ValueKey<String>(key),
      controller: controller,
      kind: kind,
      label: label,
      optionalTag: PatientsStrings.optional.tr(),
      suffix: suffix,
      errorText: errorText,
      onChanged: (String _) => onChanged(EditPatientForm.guardianField),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    const SizedBox gap = SizedBox(height: AppSizes.s12);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          PatientsStrings.guardianTitle.tr(),
          style: context.type.bodyStrong.copyWith(color: c.textPrimary),
        ),
        const SizedBox(height: AppSizes.s4),
        Text(
          PatientsStrings.guardianHelp.tr(),
          style: context.type.caption.copyWith(color: c.textMuted),
        ),
        gap,
        _field('guardian_name', form.guardianName, PatientsStrings.guardianNameLabel.tr()),
        gap,
        _field(
          'guardian_phone',
          form.guardianPhone,
          PatientsStrings.guardianPhoneLabel.tr(),
          kind: AppTextFieldKind.phone,
          suffix: PhoneCountryButton(
            controller: form.guardianPhone,
            onChanged: (String _) => onChanged(EditPatientForm.guardianField),
          ),
        ),
        gap,
        _field(
          'guardian_relation',
          form.guardianRelation,
          PatientsStrings.guardianRelationLabel.tr(),
          errorText: errors[EditPatientForm.guardianField],
        ),
      ],
    );
  }
}
