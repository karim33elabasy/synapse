import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_list_tile.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/core/widgets/app_value_text.dart';
import 'package:synapse/features/patients/domain/entities/journey.dart';
import 'package:synapse/features/patients/domain/entities/patient_entity.dart';
import 'package:synapse/features/patients/domain/rules/family_rules.dart';
import 'package:synapse/features/patients/presentation/widgets/journeys_section.dart';
import 'package:synapse/features/patients/presentation/widgets/person_stage_chip.dart';

class PatientHeader extends StatelessWidget {
  const PatientHeader({
    super.key,
    required this.patient,
    required this.onEdit,
    this.adultAge = 18,
    this.nameTrailing,
    this.phoneTrailing,
  });

  final PatientEntity patient;
  final VoidCallback onEdit;

  /// Beside the name: the temperature (specs/016 US4).
  final Widget? nameTrailing;

  /// Beside the phone: WhatsApp on this number, with its menu (specs/016 US4).
  final Widget? phoneTrailing;

  /// Clinic rule: below this age a patient needs a guardian on file.
  final int adultAge;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final DateTime now = context.read<ClockService>().now();
    final int? age = patient.ageYears(now);
    final bool noGuardian = GuardianRule.missing(patient, now, adultAge: adultAge);
    return Row(
      children: <Widget>[
        AppIconButton(
          icon: AppIcons.back(context),
          tooltip: PatientsStrings.profileBack.tr(),
          onPressed: () => context.go(AppRoutes.patients),
        ),
        const SizedBox(width: AppSizes.s8),
        AppAvatar(name: patient.fullName, size: 48),
        const SizedBox(width: AppSizes.s16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Row(
                spacing: AppSizes.s12,
                children: <Widget>[
                  Flexible(
                    child: Tooltip(
                      message: patient.fullName,
                      waitDuration: const Duration(milliseconds: 800),
                      child: Text(
                        patient.fullName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.type.headline.copyWith(color: c.textPrimary),
                      ),
                    ),
                  ),
                  PersonStageChip(
                    stage: patient.stage,
                    reason: patient.stageManual == 'lost' && patient.stageReason != null
                        ? _lostReason(patient.stageReason!)
                        : null,
                  ),
                  ?nameTrailing,
                ],
              ),
              const SizedBox(height: AppSizes.s2),
              Wrap(
                spacing: AppSizes.s12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  AppCodeText(patient.code),
                  AppPhoneText(
                    patient.phone,
                    style: context.type.body.copyWith(color: c.textSecondary),
                  ),
                  ?phoneTrailing,
                  if (age != null)
                    Text(
                      PatientsStrings.ageYears.tr(args: <String>['$age']),
                      style: context.type.body.copyWith(color: c.textSecondary),
                    ),
                  if (noGuardian)
                    InkWell(
                      key: const ValueKey<String>('profile_no_guardian'),
                      onTap: onEdit,
                      borderRadius: BorderRadius.circular(AppSizes.rMd),
                      child: AppStatusChip(
                        tone: AppTone.warning,
                        label: PatientsStrings.noGuardian.tr(),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        AppIconButton(
          icon: AppIcons.copy,
          tooltip: PatientsStrings.profileCopyCode.tr(),
          onPressed: () {
            Clipboard.setData(ClipboardData(text: patient.code));
            AppToast.show(
              context,
              message: PatientsStrings.profileCodeCopied.tr(),
              tone: AppTone.info,
            );
          },
        ),
        const SizedBox(width: AppSizes.s8),
        AppButton(
          key: const ValueKey<String>('profile_edit'),
          label: PatientsStrings.profileEdit.tr(),
          icon: AppIcons.edit,
          onPressed: onEdit,
        ),
      ],
    );
  }
}

String _lostReason(String code) {
  final JourneyLostReason? r = JourneyLostReason.fromValue(code);
  return r == null ? code : lostReasonLabel(r).tr();
}
