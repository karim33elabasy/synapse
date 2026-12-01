import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:synapse/core/failure/failure_text.dart';
import 'package:synapse/core/region/booking_policy.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/strings/doctors_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/online_booking_block.dart';
import 'package:synapse/core/widgets/policy_key_row.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_branch_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/presentation/doctor_actions.dart';
import 'package:synapse/features/doctors/presentation/manager/doctor_booking_cubit.dart';
import 'package:synapse/features/doctors/presentation/widgets/doctor_follow_up_section.dart';

/// The rules on the tab, in the order reception thinks about them.
const List<(String, List<PolicyKey>)> _sections = <(String, List<PolicyKey>)>[
  (DoctorsStrings.bookingSectionWay, <PolicyKey>[PolicyKey.policy, PolicyKey.estimateTimes]),
  (
    DoctorsStrings.bookingSectionSlots,
    <PolicyKey>[
      PolicyKey.slotMinutes,
      PolicyKey.periodMax,
      PolicyKey.allowOver,
      PolicyKey.overMax,
      PolicyKey.walkInsBetween,
      PolicyKey.walkInCutoffMin,
      PolicyKey.lateAfterMin,
    ],
  ),
  (
    DoctorsStrings.bookingSectionCalls,
    <PolicyKey>[PolicyKey.confirmBookings, PolicyKey.attendanceCheck],
  ),
];

/// «الحجز والمتابعة» (review B item 3): each rule in force for the doctor, where it comes from («خاص
/// بالدكتور», «من التخصص: باطنة», «من الفرع», «من العيادة») and the doctor's own value; then the follow-up.
class DoctorBookingTab extends StatelessWidget {
  const DoctorBookingTab({required this.doctor, required this.actions, super.key});

  final DoctorEntity doctor;
  final DoctorActions actions;

  String _source(DoctorBookingState s, BookingSettings inForce, PolicyKey k) {
    final String? branch = s.branches
        .where((DoctorBranchEntity b) => b.id == s.branchId)
        .map((DoctorBranchEntity b) => b.name)
        .firstOrNull;
    return switch (PolicyLevel.fromWire(inForce.from[k])) {
      PolicyLevel.doctor => DoctorsStrings.bookingSrcDoctor.tr(),
      PolicyLevel.department => DoctorsStrings.bookingSrcSpecialty.tr(
        args: <String>[doctor.departmentName ?? ''],
      ),
      PolicyLevel.branch =>
        branch == null
            ? DoctorsStrings.bookingSrcBranchAny.tr()
            : DoctorsStrings.bookingSrcBranch.tr(args: <String>[branch]),
      PolicyLevel.institution => DoctorsStrings.bookingSrcClinic.tr(),
      null => DoctorsStrings.bookingSrcDefault.tr(),
    };
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<DoctorBookingCubit, DoctorBookingState>(
      builder: (BuildContext context, DoctorBookingState s) {
        final DoctorBookingCubit cubit = context.read<DoctorBookingCubit>();
        final BookingSettings inForce = cubit.inForce;
        final BookingSettings above = cubit.above;
        final bool canEdit = actions.canBookingSettings;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSizes.s16,
          children: <Widget>[
            if (s.branches.length > 1)
              AppSelect<String>(
                key: const ValueKey<String>('doctor_booking_branch'),
                items: <String>['', for (final DoctorBranchEntity b in s.branches) b.id],
                labelOf: (String id) => id.isEmpty
                    ? DoctorsStrings.bookingAllBranches.tr()
                    : s.branches.firstWhere((DoctorBranchEntity b) => b.id == id).name,
                value: s.branchId ?? '',
                placeholder: '',
                label: DoctorsStrings.bookingBranch.tr(),
                description: DoctorsStrings.bookingBranchDesc.tr(),
                onChanged: (String id) => cubit.chooseBranch(id.isEmpty ? null : id),
              ),
            if (!canEdit)
              AppStatusChip(label: DoctorsStrings.bookingReadOnly.tr(), tone: AppTone.info),
            if (s.failure != null)
              AppStatusChip(
                label: s.failure!.text(context.locale.languageCode),
                tone: AppTone.danger,
              ),
            for (final (String title, List<PolicyKey> keys) in _sections) ...<Widget>[
              Text(title.tr(), style: context.type.subtitle),
              for (final PolicyKey k in keys)
                AppCard(
                  child: PolicyKeyRow(
                    key: ValueKey<String>('doctor_booking_${k.wire}'),
                    keyId: k,
                    value: policyValueOf(inForce, k),
                    sourceText: _source(s, inForce, k),
                    ownLevel: PolicyLevel.doctor,
                    overridden: cubit.overrides(k),
                    aboveHasNoLimit: policyValueOf(above, k) == null,
                    busy: s.busy || !canEdit,
                    onSet: (Object v) => cubit.set(k, v),
                    onFollow: () => cubit.follow(k),
                  ),
                ),
            ],
            OnlineBookingBlock(
              inForce: inForce,
              above: above,
              sourceText: (PolicyKey k) => _source(s, inForce, k),
              overridden: cubit.overrides,
              level: PolicyLevel.doctor,
              canEdit: canEdit && actions.canOnlineSettings,
              busy: s.busy,
              onSet: (PolicyKey k, Object v) => cubit.set(k, v),
              onFollow: cubit.follow,
              onPreset: cubit.applyPreset,
              doctors: <OnlineDoctorFit>[
                OnlineDoctorFit(name: doctor.name, policy: inForce.policy),
              ],
            ),
            Text(DoctorsStrings.bookingSectionFollowUp.tr(), style: context.type.subtitle),
            DoctorFollowUpSection(doctor: doctor, actions: actions),
          ],
        );
      },
    );
  }
}
