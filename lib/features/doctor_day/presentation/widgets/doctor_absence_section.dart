import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/doctors_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/features/doctor_day/presentation/absence_actions.dart';
import 'package:synapse/features/doctor_day/presentation/absence_flow.dart';
import 'package:synapse/features/doctor_day/presentation/shift_change_sheet.dart';
import 'package:synapse/features/doctor_day/presentation/widgets/doctor_absences_list.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';

/// The doctor's profile (specs/011 T073): "Away…" and "Late / leaves early…" for members with
/// `doctors.absence`, and his absences ahead, each opening its screen.
class DoctorAbsenceSection extends StatelessWidget {
  const DoctorAbsenceSection({
    required this.actions,
    required this.doctor,
    required this.branchId,
    super.key,
  });

  final AbsenceActions actions;
  final DoctorEntity doctor;

  /// This PC's branch.
  final String branchId;

  @override
  Widget build(BuildContext context) {
    final bool can = actions.canRecord && doctor.isActive;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s12,
      children: <Widget>[
        if (can)
          Wrap(
            spacing: AppSizes.s8,
            runSpacing: AppSizes.s8,
            children: <Widget>[
              AppButton(
                key: const ValueKey<String>('doctor_profile_away'),
                label: DoctorsStrings.absActAway.tr(),
                variant: AppButtonVariant.secondary,
                onPressed: () => unawaited(
                  recordAbsence(context, actions: actions, doctor: doctor, branchId: branchId),
                ),
              ),
              if (actions.saveShift != null)
                AppButton(
                  key: const ValueKey<String>('doctor_profile_shift'),
                  label: DoctorsStrings.shiftAct.tr(),
                  variant: AppButtonVariant.secondary,
                  onPressed: () => unawaited(
                    showShiftChange(context, actions: actions, doctor: doctor, branchId: branchId),
                  ),
                ),
            ],
          ),
        DoctorAbsencesList(
          actions: actions,
          doctorId: doctor.id,
          onOpen: (String id) => unawaited(context.push<void>(AppRoutes.doctorAbsenceOf(id))),
        ),
      ],
    );
  }
}
