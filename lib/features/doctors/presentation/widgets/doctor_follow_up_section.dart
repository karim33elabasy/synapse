import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:synapse/core/strings/booking_strings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/doctors_strings.dart';
import 'package:synapse/core/strings/time_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/features/booking/domain/rules/follow_up_policy.dart';
import 'package:synapse/features/catalog/domain/entities/department_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/presentation/doctor_actions.dart';
import 'package:synapse/features/doctors/presentation/manager/doctor_cubits.dart';
import 'package:synapse/features/doctors/presentation/widgets/doctor_follow_up_dialog.dart';

/// Where the follow-up rule in force comes from.
enum FollowUpSource { doctor, specialty, clinic }

/// The follow-up rule in force for a doctor and where it comes from: the doctor's own, else the specialty's,
/// else the clinic's (specs/visit-flow §3).
({FollowUpPolicy policy, FollowUpSource source}) followUpInForce({
  required DoctorEntity doctor,
  DepartmentEntity? specialty,
  FollowUpPolicy? clinic,
}) {
  final FollowUpPolicy? own = FollowUpPolicy.fromMap(doctor.followUp);
  if (own != null) {
    return (policy: own, source: FollowUpSource.doctor);
  }
  final FollowUpPolicy? dep = FollowUpPolicy.fromMap(specialty?.followUp);
  if (dep != null) {
    return (policy: dep, source: FollowUpSource.specialty);
  }
  return (policy: clinic ?? const FollowUpPolicy(), source: FollowUpSource.clinic);
}

/// The rule in plain words, with its numbers (review B item 3: «تلقائي» explained, not just named).
String followUpExplained(FollowUpPolicy p, String doctorName) {
  final String fee = switch (p.fee) {
    FollowUpFee.free => BookingStrings.fuFeeFree,
    FollowUpFee.paid => BookingStrings.fuFeePaid,
    FollowUpFee.full => BookingStrings.fuFeeFull,
  }.tr();
  return switch (p.mode) {
    FollowUpMode.auto => DoctorsStrings.fuExplainAuto.tr(
      args: <String>[doctorName, TimeStrings.unitDay.counted(p.days), fee],
    ),
    FollowUpMode.doctorDecides => DoctorsStrings.fuExplainDoctor.tr(args: <String>[fee]),
    FollowUpMode.none => DoctorsStrings.fuExplainNone.tr(),
  };
}

/// The follow-up part of the doctor's «الحجز والمتابعة» tab: the rule in force, where it comes from, what it
/// means with its numbers, and «غيّري» (the doctor's own rule, or back to the specialty's).
class DoctorFollowUpSection extends StatelessWidget {
  const DoctorFollowUpSection({required this.doctor, required this.actions, super.key});

  final DoctorEntity doctor;
  final DoctorActions actions;

  @override
  Widget build(BuildContext context) {
    final StreamState<List<DepartmentEntity>> deps = context.watch<DepartmentsCubit>().state;
    final DepartmentEntity? specialty = deps is SuccessStreamState<List<DepartmentEntity>>
        ? deps.data.where((DepartmentEntity d) => d.id == doctor.departmentId).firstOrNull
        : null;
    final FollowUpPolicy? clinic = actions.clinicFollowUp?.call();
    final ({FollowUpPolicy policy, FollowUpSource source}) f = followUpInForce(
      doctor: doctor,
      specialty: specialty,
      clinic: clinic,
    );
    // What the doctor follows when set to «زي التخصص».
    final ({FollowUpPolicy policy, FollowUpSource source}) inherited = followUpInForce(
      doctor: DoctorEntity(
        id: doctor.id,
        name: doctor.name,
        departmentId: doctor.departmentId,
        offersAllOfSpecialty: doctor.offersAllOfSpecialty,
        isActive: doctor.isActive,
      ),
      specialty: specialty,
      clinic: clinic,
    );
    final String lang = context.locale.languageCode;
    final String specialtyName = specialty?.displayName(lang) ?? doctor.departmentName ?? '';
    final String source = switch (f.source) {
      FollowUpSource.doctor => DoctorsStrings.bookingSrcDoctor.tr(),
      FollowUpSource.specialty => DoctorsStrings.fuSrcSpecialty.tr(args: <String>[specialtyName]),
      FollowUpSource.clinic => DoctorsStrings.fuSrcClinic.tr(),
    };
    final String inheritHint = DoctorsStrings.fuInheritShows.tr(
      args: <String>[
        inherited.source == FollowUpSource.specialty
            ? DoctorsStrings.fuSrcSpecialty.tr(args: <String>[specialtyName])
            : DoctorsStrings.fuSrcClinic.tr(),
        followUpExplained(inherited.policy, doctor.displayName),
      ],
    );
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSizes.s8,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  doctorFollowUpSummary(doctor, inForce: f.policy),
                  key: const ValueKey<String>('doctor_fu_summary'),
                  style: context.type.bodyStrong,
                ),
              ),
              AppStatusChip(
                label: source,
                tone: f.source == FollowUpSource.doctor ? AppTone.info : AppTone.neutral,
              ),
            ],
          ),
          Text(
            followUpExplained(f.policy, doctor.displayName),
            key: const ValueKey<String>('doctor_fu_explained'),
            style: context.type.body.copyWith(color: context.colors.textSecondary),
          ),
          if (actions.canManageDoctors && actions.setFollowUpUsecase != null)
            AppButton(
              key: const ValueKey<String>('doctor_follow_up'),
              label: BookingStrings.fuDoctorButton.tr(),
              variant: AppButtonVariant.ghost,
              onPressed: () => showDoctorFollowUpDialog(
                context,
                doctor: doctor,
                actions: actions,
                inheritHint: inheritHint,
              ),
            ),
        ],
      ),
    );
  }
}
