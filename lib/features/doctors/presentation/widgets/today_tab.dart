import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/desk_strings.dart';
import 'package:synapse/core/strings/doctors_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_pressable.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/features/doctor_day/domain/entities/day_board.dart';
import 'package:synapse/features/doctor_day/presentation/doctor_day_actions.dart';
import 'package:synapse/features/doctor_day/presentation/doctor_today_sheet.dart';
import 'package:synapse/features/doctor_day/presentation/manager/day_board_cubit.dart';
import 'package:synapse/features/doctor_day/presentation/widgets/day_status_look.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_branch_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_day_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_day_status_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/usecases/day_week_usecases.dart';
import 'package:synapse/features/doctors/presentation/doctor_actions.dart';
import 'package:synapse/features/doctors/presentation/manager/doctor_cubits.dart';
import 'package:synapse/features/doctors/presentation/widgets/period_dialog.dart';

/// Today (specs/003 T108): who works now, who is still to come, and who has finished, in one branch.
class TodayTab extends StatefulWidget {
  const TodayTab({required this.actions, required this.onSeeWeek, super.key});

  final DoctorActions actions;
  final VoidCallback onSeeWeek;

  @override
  State<TodayTab> createState() => _TodayTabState();
}

class _TodayTabState extends State<TodayTab> {
  String? _branchId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider<BranchesCubit>(
      create: (_) => BranchesCubit(watchUsecase: widget.actions.watchBranchesUsecase)..watch(),
      child: BlocBuilder<BranchesCubit, StreamState<List<DoctorBranchEntity>>>(
        builder: (BuildContext context, StreamState<List<DoctorBranchEntity>> state) {
          if (state is! SuccessStreamState<List<DoctorBranchEntity>>) {
            return const Center(child: CircularProgressIndicator());
          }
          final List<DoctorBranchEntity> branches = state.data;
          if (branches.isEmpty) {
            return AppEmptyState(
              icon: AppIcons.doctors,
              title: DoctorsStrings.todayEmpty.tr(),
              action: AppButton(
                label: DoctorsStrings.todaySeeWeek.tr(),
                onPressed: widget.onSeeWeek,
              ),
            );
          }
          final String branchId = _pick(branches);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (branches.length > 1) ...<Widget>[
                SizedBox(
                  width: AppSizes.s16 * 20,
                  child: AppSelect<DoctorBranchEntity>(
                    items: branches,
                    labelOf: (DoctorBranchEntity b) => b.name,
                    value: _branchOf(branches, branchId),
                    placeholder: '',
                    label: DoctorsStrings.branchPick.tr(),
                    onChanged: (DoctorBranchEntity b) => setState(() => _branchId = b.id),
                  ),
                ),
                const SizedBox(height: AppSizes.s16),
              ],
              Expanded(
                child: BlocProvider<TodayCubit>(
                  key: ValueKey<String>(branchId),
                  create: (_) =>
                      TodayCubit(watchUsecase: widget.actions.watchTodayUsecase)..watch(branchId),
                  child: _TodayBody(
                    actions: widget.actions,
                    branchId: branchId,
                    branches: <String, String>{
                      for (final DoctorBranchEntity b in branches) b.id: b.name,
                    },
                    onSeeWeek: widget.onSeeWeek,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  String _pick(List<DoctorBranchEntity> branches) {
    for (final DoctorBranchEntity b in branches) {
      if (b.id == _branchId) {
        return b.id;
      }
    }
    return branches.first.id;
  }

  DoctorBranchEntity _branchOf(List<DoctorBranchEntity> branches, String id) {
    for (final DoctorBranchEntity b in branches) {
      if (b.id == id) {
        return b;
      }
    }
    return branches.first;
  }
}

class _TodayBody extends StatelessWidget {
  const _TodayBody({
    required this.actions,
    required this.branchId,
    required this.onSeeWeek,
    this.branches = const <String, String>{},
  });

  final DoctorActions actions;
  final String branchId;
  final VoidCallback onSeeWeek;

  /// Every branch of the clinic, names by id.
  final Map<String, String> branches;

  static String _key(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final StreamState<TodayView> state = context.watch<TodayCubit>().state;
    if (state is FailureStreamState<TodayView>) {
      return AppEmptyState(icon: AppIcons.doctors, title: state.failure.messageKey.tr());
    }
    if (state is! SuccessStreamState<TodayView>) {
      return const Center(child: CircularProgressIndicator());
    }
    final TodayView view = state.data;
    if (view.days.isEmpty) {
      return AppEmptyState(
        icon: AppIcons.doctors,
        title: DoctorsStrings.todayEmpty.tr(),
        action: AppButton(label: DoctorsStrings.todaySeeWeek.tr(), onPressed: onSeeWeek),
      );
    }
    final DoctorDayActions? day = actions.dayActions;
    if (day == null) {
      return _Groups(view: view, branchId: branchId);
    }
    final String date = _key(view.now.date);
    // The day's patients and overrides (specs/011): one live query per branch and day.
    return BlocProvider<DayBoardCubit>(
      key: ValueKey<String>('$branchId|$date'),
      create: (_) => DayBoardCubit(watchUsecase: day.watchBoard)..watch(branchId, date),
      child: BlocBuilder<DayBoardCubit, StreamState<DayBoard>>(
        builder: (BuildContext context, StreamState<DayBoard> b) => _Groups(
          view: view,
          branchId: branchId,
          branches: branches,
          board: b is SuccessStreamState<DayBoard> ? b.data : null,
          dayActions: day,
        ),
      ),
    );
  }
}

class _Groups extends StatelessWidget {
  const _Groups({
    required this.view,
    required this.branchId,
    this.board,
    this.dayActions,
    this.branches = const <String, String>{},
  });

  final TodayView view;
  final String branchId;
  final Map<String, String> branches;
  final DayBoard? board;
  final DoctorDayActions? dayActions;

  void _open(BuildContext context, DoctorDay d) {
    final DoctorDayActions? a = dayActions;
    if (a == null) {
      return;
    }
    final Map<String, DoctorEntity> doctors = <String, DoctorEntity>{
      for (final DoctorDay x in view.days) x.doctor.id: x.doctor,
    };
    // The doctor's first start and last end today (he may have several periods).
    final List<DoctorDay> his = <DoctorDay>[
      for (final DoctorDay x in view.days)
        if (x.doctor.id == d.doctor.id) x,
    ];
    final int start = his.map((DoctorDay x) => x.startsMin).reduce((int a, int b) => a < b ? a : b);
    final int end = his.map((DoctorDay x) => x.endsMin).reduce((int a, int b) => a > b ? a : b);
    unawaited(
      showDoctorToday(
        context,
        actions: a,
        doctor: d.doctor,
        branchId: branchId,
        others: doctors.values.where((DoctorEntity x) => x.id != d.doctor.id).toList(),
        board: board ?? const DayBoard(),
        allBranchIds: branches.keys.toList(),
        branchNames: branches,
        shiftStartMin: start,
        shiftEndMin: end,
        onOpenProfile: () => context.go(AppRoutes.doctorOf(d.doctor.id)),
        onOpenWeek: () => context.go(AppRoutes.doctorHoursOf(d.doctor.id)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      children: <Widget>[
        for (final (String, DayGroup) g in <(String, DayGroup)>[
          (DoctorsStrings.todayNow.tr(), DayGroup.now),
          (DoctorsStrings.todayLater.tr(), DayGroup.later),
          (DoctorsStrings.todayFinished.tr(), DayGroup.finished),
        ])
          _Group(
            title: g.$1,
            days: view.days,
            group: g.$2,
            board: board,
            nowMin: view.now.minutes,
            onOpen: dayActions == null ? null : (DoctorDay d) => _open(context, d),
          ),
      ],
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({
    required this.title,
    required this.days,
    required this.group,
    required this.nowMin,
    this.board,
    this.onOpen,
  });

  final String title;
  final List<DoctorDay> days;
  final DayGroup group;
  final int nowMin;
  final DayBoard? board;
  final ValueChanged<DoctorDay>? onOpen;

  @override
  Widget build(BuildContext context) {
    final List<DoctorDay> mine = <DoctorDay>[
      for (final DoctorDay d in days)
        if (d.group == group) d,
    ];
    if (mine.isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSizes.s24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(title, style: context.type.bodyStrong),
          const SizedBox(height: AppSizes.s8),
          for (final DoctorDay d in mine)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSizes.s8),
              child: _DayCard(
                day: d,
                board: board,
                nowMin: nowMin,
                onTap: onOpen == null ? null : () => onOpen!(d),
              ),
            ),
        ],
      ),
    );
  }
}

class _DayCard extends StatelessWidget {
  const _DayCard({required this.day, required this.nowMin, this.board, this.onTap});

  final DoctorDay day;
  final int nowMin;
  final DayBoard? board;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final String name = day.doctor.displayName;
    final Color hue =
        AppColors.departmentHues[day.doctor.departmentColorIndex % AppColors.departmentHues.length];
    final DayBoard? b = board;
    final DoctorDayStatus? status = b?.statusOf(day.doctor.id);
    // Coming late: the expected start moves by the delay until he is due.
    final int? late = status != null && status.isLate ? (status.lateMin ?? 0) : null;
    // specs/011 US4: a later start is a clock time; old rows hold the minutes late.
    final int lateStart = status?.startMin ?? day.startsMin + (late ?? 0);
    final bool notYet = late != null && day.group != DayGroup.finished && nowMin < lateStart;
    final String hours = notYet
        ? DoctorsStrings.dayFromLate.tr(args: <String>[clockText(lateStart % 1440)])
        : switch (day.group) {
            DayGroup.now => DoctorsStrings.todayUntil.tr(
              args: <String>[clockText(day.endsMin % 1440)],
            ),
            DayGroup.later => DoctorsStrings.todayFrom.tr(
              args: <String>[clockText(day.startsMin % 1440)],
            ),
            DayGroup.finished =>
              '${clockText(day.period.startsMin)} – ${clockText(day.period.endsMin)}',
          };
    final DoctorDayLoad? load = b?.loadOf(day.doctor.id);
    final (String, AppTone)? state = load == null
        ? null
        : todayStateLook(
            TodayDoctorRule.of(group: day.group, status: status, load: load, nowMin: nowMin),
          );
    final (String, AppTone)? override = dayKindLook(status);
    final (String, AppTone)? lateChip = dayLateLook(status);
    return AppPressable(
      key: ValueKey<String>('today_doctor_${day.doctor.id}_${day.period.id}'),
      onPressed: onTap,
      radius: AppSizes.rSm,
      semanticLabel: name,
      builder: (BuildContext context, PressState p) => Container(
        padding: const EdgeInsets.all(AppSizes.s16),
        decoration: BoxDecoration(
          color: p.hovered ? c.surfaceSunken : c.surface,
          borderRadius: BorderRadius.circular(AppSizes.rSm),
          border: Border.all(color: c.border),
        ),
        child: Row(
          children: <Widget>[
            Container(
              width: AppSizes.s32,
              height: AppSizes.s32,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: hue, shape: BoxShape.circle),
              child: Text(
                name.isEmpty ? '' : name.characters.first,
                style: t.bodyStrong.copyWith(color: c.onPrimary),
              ),
            ),
            const SizedBox(width: AppSizes.s12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSizes.s4,
                children: <Widget>[
                  Wrap(
                    spacing: AppSizes.s8,
                    runSpacing: AppSizes.s4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      Text(name, style: t.bodyStrong),
                      if (state != null) AppStatusChip(label: state.$1, tone: state.$2),
                      if (override != null && override.$1 != state?.$1)
                        AppStatusChip(label: override.$1, tone: override.$2),
                      if (lateChip != null)
                        AppStatusChip(
                          key: ValueKey<String>('today_late_${day.doctor.id}'),
                          label: lateChip.$1,
                          tone: lateChip.$2,
                        ),
                    ],
                  ),
                  Text(
                    <String>[
                      if (day.doctor.departmentName != null) day.doctor.departmentName!,
                      if (day.period.room != null && day.period.room!.isNotEmpty) day.period.room!,
                    ].join(' · '),
                    style: t.caption.copyWith(color: c.textMuted),
                  ),
                  if (load != null)
                    Text(
                      <String>[
                        DoctorsStrings.dayLoad.tr(
                          args: <String>['${load.booked}', '${load.waiting}'],
                        ),
                        if (load.inRoomName != null)
                          '${DeskStrings.deskInRoom.tr()}: ${load.inRoomName}',
                      ].join(' · '),
                      style: t.caption.copyWith(color: c.textSecondary),
                    ),
                ],
              ),
            ),
            Text(hours, style: t.body),
          ],
        ),
      ),
    );
  }
}
