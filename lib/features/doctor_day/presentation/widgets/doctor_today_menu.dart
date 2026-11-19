import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/strings/desk_strings.dart';
import 'package:synapse/core/strings/doctors_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/features/doctor_day/domain/entities/day_board.dart';
import 'package:synapse/features/doctor_day/presentation/absence_actions.dart';
import 'package:synapse/features/doctor_day/presentation/manager/doctor_today_cubit.dart';
import 'package:synapse/features/doctor_day/presentation/today_absence_steps.dart';
import 'package:synapse/features/doctor_day/presentation/widgets/day_action_row.dart';
import 'package:synapse/features/doctor_day/presentation/widgets/day_status_look.dart';
import 'package:synapse/features/doctor_day/presentation/widgets/doctor_absences_list.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_day_status_entity.dart';

/// The "Dr X today" actions (specs/011): stop bookings, late, away, end the absence or come back
/// today only, his absences, his profile and week.
class DoctorTodayMenu extends StatelessWidget {
  const DoctorTodayMenu({
    super.key,
    required this.state,
    required this.canManage,
    required this.canRecordAbsence,
    required this.onOpenProfile,
    required this.onOpenWeek,
    this.absence,
    this.onAway,
    this.onShift,
    this.onOpenAbsence,
  });

  final DoctorTodayState state;
  final bool canManage;
  final bool canRecordAbsence;
  final AbsenceActions? absence;
  final VoidCallback? onAway;
  final VoidCallback? onShift;
  final ValueChanged<String>? onOpenAbsence;
  final VoidCallback onOpenProfile;
  final VoidCallback onOpenWeek;

  @override
  Widget build(BuildContext context) {
    final DoctorTodayCubit cubit = context.read<DoctorTodayCubit>();
    final AppColors c = context.colors;
    final DoctorDayStatus? status = state.board.statusOf(cubit.doctor.id);
    final (String, AppTone)? look = dayKindLook(status);
    final (String, AppTone)? late = dayLateLook(status);
    final DoctorDayLoad load = state.board.loadOf(cubit.doctor.id);
    final String? ofAbsence = status != null && status.isAbsent && canRecordAbsence
        ? status.absenceId
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s12,
      children: <Widget>[
        Wrap(
          spacing: AppSizes.s8,
          runSpacing: AppSizes.s4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            if (look != null)
              AppStatusChip(
                key: const ValueKey<String>('doctor_today_status'),
                label: look.$1,
                tone: look.$2,
              ),
            if (late != null)
              AppStatusChip(
                key: const ValueKey<String>('doctor_today_late'),
                label: late.$1,
                tone: late.$2,
              ),
            Text(
              DoctorsStrings.dayLoad.tr(args: <String>['${load.booked}', '${load.waiting}']),
              style: context.type.body.copyWith(color: c.textSecondary),
            ),
            if (load.inRoomName != null)
              Text(
                '${DeskStrings.deskInRoom.tr()}: ${load.inRoomName}',
                style: context.type.body.copyWith(color: c.textSecondary),
              ),
          ],
        ),
        if (canManage) ...<Widget>[
          DayActionRow(
            key: const ValueKey<String>('day_act_stop'),
            icon: AppIcons.lock,
            title: DoctorsStrings.dayActStop.tr(),
            subtitle: DoctorsStrings.dayActStopHint.tr(),
            onPressed: cubit.openStopBookings,
          ),
          if (onShift != null)
            DayActionRow(
              key: const ValueKey<String>('day_act_shift'),
              icon: AppIcons.clock,
              title: DoctorsStrings.shiftAct.tr(),
              subtitle: DoctorsStrings.shiftActHint.tr(),
              onPressed: onShift,
            )
          else if (status == null || !status.isAbsent)
            DayActionRow(
              key: const ValueKey<String>('day_act_late'),
              icon: AppIcons.clock,
              title: DoctorsStrings.dayActLate.tr(),
              subtitle: DoctorsStrings.dayActLateHint.tr(),
              onPressed: () => unawaited(cubit.openLate()),
            ),
          if (onAway != null)
            DayActionRow(
              key: const ValueKey<String>('day_act_away'),
              icon: AppIcons.calendar,
              title: DoctorsStrings.absActAway.tr(),
              subtitle: DoctorsStrings.absActAwayHint.tr(),
              onPressed: onAway,
            ),
        ],
        if (canManage && canRecordAbsence) ...<Widget>[
          DayActionRow(
            key: const ValueKey<String>('day_act_leaving'),
            icon: AppIcons.warning,
            title: DoctorsStrings.dayActLeaving.tr(),
            subtitle: DoctorsStrings.dayActLeavingHint.tr(),
            danger: true,
            onPressed: () => unawaited(cubit.openAbsence(emergency: true)),
          ),
          DayActionRow(
            key: const ValueKey<String>('day_act_absent'),
            icon: AppIcons.calendar,
            title: DoctorsStrings.dayActAbsent.tr(),
            subtitle: DoctorsStrings.dayActLeavingHint.tr(),
            onPressed: () => unawaited(cubit.openAbsence(emergency: false)),
          ),
        ],
        if (canManage && ofAbsence != null && absence?.end != null) ...<Widget>[
          // specs/011 US6: a day of a recorded absence ends the whole absence, or today only.
          DayActionRow(
            key: const ValueKey<String>('day_act_end_absence'),
            icon: AppIcons.checkCircle,
            title: DoctorsStrings.absEnd.tr(),
            subtitle: DoctorsStrings.dayActEndHint.tr(),
            onPressed: state.busy
                ? null
                : () => unawaited(
                    endAbsenceFromToday(
                      context,
                      actions: absence!,
                      absenceId: ofAbsence,
                      doctorName: cubit.doctor.displayName,
                    ),
                  ),
          ),
          DayActionRow(
            key: const ValueKey<String>('day_act_back'),
            icon: AppIcons.calendar,
            title: DoctorsStrings.dayActBackOnly.tr(),
            subtitle: DoctorsStrings.dayActBackOnlyHint.tr(),
            onPressed: state.busy ? null : () => unawaited(_backTodayOnly(context, ofAbsence)),
          ),
        ] else if (canManage)
          if (status != null && (!status.isAbsent || canRecordAbsence))
            DayActionRow(
              key: const ValueKey<String>('day_act_back'),
              icon: AppIcons.checkCircle,
              title: DoctorsStrings.dayActBack.tr(),
              onPressed: state.busy ? null : () => unawaited(_back(cubit)),
            ),
        if (absence != null && onOpenAbsence != null)
          DoctorAbsencesList(actions: absence!, doctorId: cubit.doctor.id, onOpen: onOpenAbsence!),
        DayActionRow(
          key: const ValueKey<String>('day_act_profile'),
          icon: AppIcons.user,
          title: DoctorsStrings.dayActProfile.tr(),
          onPressed: onOpenProfile,
        ),
        DayActionRow(
          key: const ValueKey<String>('day_act_week'),
          icon: AppIcons.clock,
          title: DoctorsStrings.dayActWeek.tr(),
          onPressed: onOpenWeek,
        ),
      ],
    );
  }

  static Future<bool> _back(DoctorTodayCubit cubit) =>
      cubit.saveStatus(cubit.statusOf(DayStatusKind.available, keepLate: false));

  /// Today only: an absence starting today starts tomorrow; one that started before keeps its
  /// days and only today's row goes back to normal.
  Future<void> _backTodayOnly(BuildContext context, String absenceId) async {
    final DoctorTodayCubit cubit = context.read<DoctorTodayCubit>();
    final bool? done = await backTodayOnly(context, actions: absence!, absenceId: absenceId);
    if (done == null) {
      await _back(cubit);
    }
  }
}
