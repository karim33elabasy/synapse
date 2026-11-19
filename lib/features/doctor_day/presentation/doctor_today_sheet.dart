import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/desk_strings.dart';
import 'package:synapse/core/strings/doctors_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/doctor_day/domain/entities/day_board.dart';
import 'package:synapse/features/doctor_day/presentation/absence_actions.dart';
import 'package:synapse/features/doctor_day/presentation/absence_flow.dart';
import 'package:synapse/features/doctor_day/presentation/doctor_day_actions.dart';
import 'package:synapse/features/doctor_day/presentation/manager/doctor_today_cubit.dart';
import 'package:synapse/features/doctor_day/presentation/widgets/absence_today_view.dart';
import 'package:synapse/features/doctor_day/presentation/widgets/call_list_view.dart';
import 'package:synapse/features/doctor_day/presentation/widgets/day_action_row.dart';
import 'package:synapse/features/doctor_day/presentation/widgets/day_sheet_common.dart';
import 'package:synapse/features/doctor_day/presentation/widgets/day_status_look.dart';
import 'package:synapse/features/doctor_day/presentation/widgets/doctor_absences_list.dart';
import 'package:synapse/features/doctor_day/presentation/widgets/late_view.dart';
import 'package:synapse/features/doctor_day/presentation/widgets/stop_bookings_view.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_day_status_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';

/// "Dr X today" (specs/011, first slice): the quick actions for one doctor of the Today view.
Future<void> showDoctorToday(
  BuildContext context, {
  required DoctorDayActions actions,
  required DoctorEntity doctor,
  required String branchId,
  required List<DoctorEntity> others,
  required DayBoard board,
  required VoidCallback onOpenProfile,
  required VoidCallback onOpenWeek,
  List<String> allBranchIds = const <String>[],
  Map<String, String> branchNames = const <String, String>{},
  int? shiftStartMin,
  int? shiftEndMin,
}) {
  return showAppSideSheet<void>(
    context,
    width: AppSizes.sheetWide,
    builder: (BuildContext sheet) => BlocProvider<DoctorTodayCubit>(
      create: (_) => DoctorTodayCubit(
        actions: actions,
        doctor: doctor,
        branchId: branchId,
        others: others,
        board: board,
        allBranchIds: allBranchIds,
        shiftStartMin: shiftStartMin,
        shiftEndMin: shiftEndMin,
      )..start(),
      child: DoctorTodaySheet(
        canManage: actions.canManage,
        canRecordAbsence: actions.canRecordAbsence,
        absence: actions.absence,
        onAway: actions.absence == null || !actions.canRecordAbsence
            ? null
            : () {
                Navigator.of(sheet).pop();
                unawaited(
                  recordAbsence(
                    context,
                    actions: actions.absence!,
                    doctor: doctor,
                    branchId: branchId,
                    allBranchIds: allBranchIds,
                    branchNames: branchNames,
                  ),
                );
              },
        onOpenAbsence: (String id) {
          Navigator.of(sheet).pop();
          unawaited(context.push<void>(AppRoutes.doctorAbsenceOf(id)));
        },
        others: others,
        branchNames: branchNames,
        onClose: () => Navigator.of(sheet).pop(),
        onOpenProfile: () {
          Navigator.of(sheet).pop();
          onOpenProfile();
        },
        onOpenWeek: () {
          Navigator.of(sheet).pop();
          onOpenWeek();
        },
      ),
    ),
  );
}

class DoctorTodaySheet extends StatelessWidget {
  const DoctorTodaySheet({
    required this.canManage,
    required this.others,
    this.canRecordAbsence = false,
    this.absence,
    this.onAway,
    this.onOpenAbsence,
    required this.onClose,
    required this.onOpenProfile,
    required this.onOpenWeek,
    this.branchNames = const <String, String>{},
    super.key,
  });

  final bool canManage;

  /// doctors.absence: "Away…", "Leaving now", "Not available" and ending an absence.
  final bool canRecordAbsence;

  /// The absence form and screen; null hides the doctor's absences.
  final AbsenceActions? absence;

  /// Opens the absence form ("Away…"); null hides it.
  final VoidCallback? onAway;
  final ValueChanged<String>? onOpenAbsence;
  final List<DoctorEntity> others;

  /// Branch names by id, shown on the rows of an absence at all his branches.
  final Map<String, String> branchNames;
  final VoidCallback onClose;
  final VoidCallback onOpenProfile;
  final VoidCallback onOpenWeek;

  @override
  Widget build(BuildContext context) {
    final DoctorTodayCubit cubit = context.read<DoctorTodayCubit>();
    return BlocConsumer<DoctorTodayCubit, DoctorTodayState>(
      listenWhen: (DoctorTodayState a, DoctorTodayState b) =>
          (b.failure != null && a.failure != b.failure) || a.saved != b.saved,
      listener: (BuildContext context, DoctorTodayState s) {
        if (s.failure != null) {
          AppToast.show(context, message: s.failure!.messageKey.tr(), tone: AppTone.danger);
        } else {
          AppToast.show(context, message: DoctorsStrings.saved.tr(), tone: AppTone.success);
        }
      },
      builder: (BuildContext context, DoctorTodayState s) {
        final DayNames names = DayNames(<DoctorEntity>[
          cubit.doctor,
          ...others,
          ...cubit.allDoctors,
        ]);
        return switch (s.mode) {
          TodaySheetMode.menu => AppSideSheet(
            key: const ValueKey<String>('doctor_today_sheet'),
            title: DeskStrings.deskDoctorToday.tr(args: <String>[cubit.doctor.displayName]),
            closeTooltip: CommonStrings.close.tr(),
            onCloseRequested: onClose,
            child: _Menu(
              state: s,
              canManage: canManage,
              canRecordAbsence: canRecordAbsence,
              absence: absence,
              onAway: onAway,
              onOpenAbsence: onOpenAbsence,
              onOpenProfile: onOpenProfile,
              onOpenWeek: onOpenWeek,
            ),
          ),
          TodaySheetMode.stopBookings => StopBookingsView(state: s, onClose: onClose),
          TodaySheetMode.absence => AbsenceTodayView(
            state: s,
            names: names,
            branchNames: branchNames,
            onClose: onClose,
          ),
          TodaySheetMode.late => LateView(state: s, names: names, onClose: onClose),
          TodaySheetMode.done => CallListView(state: s, names: names, onClose: onClose),
        };
      },
    );
  }
}

class _Menu extends StatelessWidget {
  const _Menu({
    required this.state,
    required this.canManage,
    required this.canRecordAbsence,
    required this.onOpenProfile,
    required this.onOpenWeek,
    this.absence,
    this.onAway,
    this.onOpenAbsence,
  });

  final DoctorTodayState state;
  final bool canManage;
  final bool canRecordAbsence;
  final AbsenceActions? absence;
  final VoidCallback? onAway;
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
          if (status == null || !status.isAbsent)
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
        if (canManage)
          if (status != null && (!status.isAbsent || canRecordAbsence))
            DayActionRow(
              key: const ValueKey<String>('day_act_back'),
              icon: AppIcons.checkCircle,
              title: DoctorsStrings.dayActBack.tr(),
              onPressed: state.busy
                  ? null
                  : () => unawaited(
                      cubit.saveStatus(cubit.statusOf(DayStatusKind.available, keepLate: false)),
                    ),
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
}
