import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_value_text.dart';
import 'package:synapse/features/patients/domain/entities/patient_entity.dart';
import 'package:synapse/features/patients/domain/entities/patient_gender.dart';

class PatientDetailsSection extends StatelessWidget {
  const PatientDetailsSection({super.key, required this.patient, this.hijri = false});

  final PatientEntity patient;
  final bool hijri;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final PatientEntity p = patient;
    final Widget notSet = Text(
      PatientsStrings.profileNotSet.tr(),
      style: context.type.body.copyWith(color: c.textMuted),
    );
    Widget text(String? v) =>
        v == null ? notSet : Text(v, style: context.type.body.copyWith(color: c.textPrimary));
    final int? age = p.ageYears(context.read<ClockService>().now());

    final List<(String, Widget)> rows = <(String, Widget)>[
      (PatientsStrings.phoneLabel.tr(), AppPhoneText(p.phone)),
      (PatientsStrings.fieldPhone2.tr(), p.phone2 == null ? notSet : AppPhoneText(p.phone2!)),
      (
        PatientsStrings.fieldGender.tr(),
        text(
          p.gender == null
              ? null
              : (p.gender == PatientGender.male
                    ? PatientsStrings.genderMale.tr()
                    : PatientsStrings.genderFemale.tr()),
        ),
      ),
      (
        p.isBirthDateEstimate ? PatientsStrings.fieldAge.tr() : PatientsStrings.fieldBirthDate.tr(),
        p.birthDate == null
            ? notSet
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  if (p.isBirthDateEstimate)
                    Text(
                      PatientsStrings.ageYears.tr(args: <String>['$age']),
                      style: context.type.body.copyWith(color: c.textPrimary),
                    )
                  else
                    AppDateText(
                      p.birthDate!,
                      hijri: hijri,
                      style: context.type.body.copyWith(color: c.textPrimary),
                    ),
                  if (p.isBirthDateEstimate) ...<Widget>[
                    const SizedBox(width: AppSizes.s8),
                    AppStatusChip(label: PatientsStrings.approximate.tr()),
                  ],
                ],
              ),
      ),
      (PatientsStrings.fieldArea.tr(), text(p.area)),
      (PatientsStrings.fieldNotes.tr(), text(p.notes)),
    ];

    return AppSection(
      title: PatientsStrings.profileDetails.tr(),
      icon: AppIcons.user,
      child: Column(
        children: <Widget>[
          for (int i = 0; i < rows.length; i++)
            Container(
              padding: const EdgeInsetsDirectional.symmetric(vertical: AppSizes.s12),
              decoration: BoxDecoration(
                border: i == rows.length - 1
                    ? null
                    : BorderDirectional(bottom: BorderSide(color: c.border)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  SizedBox(
                    width: 140,
                    child: Text(
                      rows[i].$1,
                      style: context.type.label.copyWith(color: c.textSecondary),
                    ),
                  ),
                  Expanded(
                    child: Align(alignment: AlignmentDirectional.centerStart, child: rows[i].$2),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
