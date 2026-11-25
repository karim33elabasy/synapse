import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/strings/doctors_strings.dart';
import 'package:synapse/core/sync/domain/entities/sync_status_entity.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_week_grid.dart';
import 'package:synapse/features/doctors/domain/entities/clinic_calendar_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_branch_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_week_entry_entity.dart';
import 'package:synapse/features/doctors/domain/entities/schedule_entity.dart';
import 'package:synapse/features/doctors/domain/rules/schedule_resolver.dart';
import 'package:synapse/features/doctors/presentation/doctor_actions.dart';
import 'package:synapse/features/doctors/presentation/manager/doctor_cubits.dart';
import 'package:synapse/features/doctors/presentation/widgets/period_dialog.dart';

/// This week (specs/003 T109): one row per doctor, one column per day from the clinic's week start.
class WeekTab extends StatefulWidget {
  const WeekTab({required this.actions, super.key});

  final DoctorActions actions;

  @override
  State<WeekTab> createState() => _WeekTabState();
}

class _WeekTabState extends State<WeekTab> {
  String? _branchId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider<BranchesCubit>(
      create: (_) => BranchesCubit(watchUsecase: widget.actions.watchBranchesUsecase)..watch(),
      child: BlocProvider<ClinicCalendarCubit>(
        create: (_) =>
            ClinicCalendarCubit(watchUsecase: widget.actions.watchCalendarUsecase)..watch(),
        child: BlocBuilder<BranchesCubit, StreamState<List<DoctorBranchEntity>>>(
          builder: (BuildContext context, StreamState<List<DoctorBranchEntity>> state) {
            final StreamState<ClinicCalendarEntity> calendar = context
                .watch<ClinicCalendarCubit>()
                .state;
            if (state is! SuccessStreamState<List<DoctorBranchEntity>> ||
                calendar is! SuccessStreamState<ClinicCalendarEntity>) {
              return const Center(child: CircularProgressIndicator());
            }
            final List<DoctorBranchEntity> branches = state.data;
            if (branches.isEmpty) {
              return AppEmptyState(icon: AppIcons.doctors, title: DoctorsStrings.weekEmpty.tr());
            }
            String branchId = branches.first.id;
            for (final DoctorBranchEntity b in branches) {
              if (b.id == _branchId) {
                branchId = b.id;
              }
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (branches.length > 1) ...<Widget>[
                  SizedBox(
                    width: AppSizes.s16 * 20,
                    child: AppSelect<DoctorBranchEntity>(
                      items: branches,
                      labelOf: (DoctorBranchEntity b) => b.name,
                      value: branches.firstWhere((DoctorBranchEntity b) => b.id == branchId),
                      placeholder: '',
                      label: DoctorsStrings.branchPick.tr(),
                      onChanged: (DoctorBranchEntity b) => setState(() => _branchId = b.id),
                    ),
                  ),
                  const SizedBox(height: AppSizes.s16),
                ],
                Expanded(
                  child: BlocProvider<WeekCubit>(
                    key: ValueKey<String>(branchId),
                    create: (_) =>
                        WeekCubit(watchUsecase: widget.actions.watchBranchWeekUsecase)
                          ..watch(branchId),
                    child: _WeekBody(
                      calendar: calendar.data,
                      actions: widget.actions,
                      branchId: branchId,
                      branches: branches,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _WeekBody extends StatefulWidget {
  const _WeekBody({
    required this.calendar,
    required this.actions,
    required this.branchId,
    required this.branches,
  });

  final ClinicCalendarEntity calendar;
  final DoctorActions actions;
  final String branchId;
  final List<DoctorBranchEntity> branches;

  @override
  State<_WeekBody> createState() => _WeekBodyState();
}

class _WeekBodyState extends State<_WeekBody> {
  /// A day of the week shown; null means the week of today.
  DateTime? _anchor;

  DateTime _today(BuildContext context) =>
      ClinicTime.at(context.read<ClockService>().now(), widget.calendar.timezone).date;

  /// The first day of the shown week: the clinic's week start on or before the anchor.
  DateTime _weekStart(DateTime anchor) {
    final int offset = (anchor.weekday - widget.calendar.weekStart + 7) % 7;
    return anchor.subtract(Duration(days: offset));
  }

  @override
  Widget build(BuildContext context) {
    final DateTime today = _today(context);
    final DateTime anchor = _anchor ?? today;
    final DateTime first = _weekStart(anchor);
    final DateTime currentFirst = _weekStart(today);
    final bool isCurrentWeek = first == currentFirst;
    final StreamState<List<DoctorWeekEntry>> state = context.watch<WeekCubit>().state;
    if (state is FailureStreamState<List<DoctorWeekEntry>>) {
      return AppEmptyState(icon: AppIcons.doctors, title: state.failure.messageKey.tr());
    }
    if (state is! SuccessStreamState<List<DoctorWeekEntry>>) {
      return const Center(child: CircularProgressIndicator());
    }
    final List<DoctorWeekEntry> rows = state.data;
    final DateTime last = first.add(const Duration(days: 6));
    final List<ScheduleEntity> datedInWeek = <ScheduleEntity>[
      for (final DoctorWeekEntry e in rows)
        for (final ScheduleEntity s in e.schedules)
          if (s.kind == ScheduleKind.dated &&
              !s.validTo!.isBefore(first) &&
              !s.validFrom!.isAfter(last))
            s,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            AppIconButton(
              icon: AppIcons.chevronStart(context),
              tooltip: DoctorsStrings.weekThis.tr(),
              onPressed: () => setState(() => _anchor = first.subtract(const Duration(days: 7))),
            ),
            Text(
              '${first.day}/${first.month} – ${last.day}/${last.month}',
              style: context.type.subtitle,
            ),
            AppIconButton(
              icon: AppIcons.chevronEnd(context),
              tooltip: DoctorsStrings.weekThis.tr(),
              onPressed: () => setState(() => _anchor = first.add(const Duration(days: 7))),
            ),
            const SizedBox(width: AppSizes.s12),
            if (!isCurrentWeek)
              AppButton(
                label: DoctorsStrings.weekThis.tr(),
                variant: AppButtonVariant.secondary,
                onPressed: () => setState(() => _anchor = null),
              ),
          ],
        ),
        const SizedBox(height: AppSizes.s12),
        if (datedInWeek.isNotEmpty)
          Wrap(
            spacing: AppSizes.s8,
            children: <Widget>[
              for (final ScheduleEntity s in datedInWeek)
                AppChip(
                  label: DoctorsStrings.scheduleRange.tr(
                    args: <String>[
                      '${s.validFrom!.day}/${s.validFrom!.month}',
                      '${s.validTo!.day}/${s.validTo!.month}',
                    ],
                  ),
                ),
            ],
          ),
        const SizedBox(height: AppSizes.s12),
        Expanded(
          child: rows.isEmpty
              ? AppEmptyState(icon: AppIcons.doctors, title: DoctorsStrings.weekEmpty.tr())
              : SingleChildScrollView(
                  child: AppWeekGrid<DoctorWeekEntry>(
                    rows: rows,
                    rowLabel: (DoctorWeekEntry e) => e.doctor.displayName,
                    weekStart: widget.calendar.weekStart,
                    today: today,
                    blocksFor: (DoctorWeekEntry e, int isoWeekday) {
                      final int index = (isoWeekday - widget.calendar.weekStart + 7) % 7;
                      final DateTime date = first.add(Duration(days: index));
                      return <Widget>[
                        for (final p in ScheduleResolver.periodsOn(e.schedules, e.periods, date))
                          Padding(
                            padding: const EdgeInsets.only(bottom: AppSizes.s4),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSizes.s8,
                                vertical: AppSizes.s4,
                              ),
                              decoration: BoxDecoration(
                                color: context.colors.primarySoft,
                                borderRadius: BorderRadius.circular(AppSizes.rSm),
                              ),
                              child: Text(
                                '${clockText(p.startsMin)} – ${clockText(p.endsMin)}',
                                style: context.type.caption,
                              ),
                            ),
                          ),
                      ];
                    },
                  ),
                ),
        ),
        _SyncLine(actions: widget.actions, timezone: widget.calendar.timezone),
      ],
    );
  }
}

/// "Brought up to date at …" while the PC is offline (specs/003 T109), from the sync status.
class _SyncLine extends StatelessWidget {
  const _SyncLine({required this.actions, required this.timezone});

  final DoctorActions actions;
  final String timezone;

  @override
  Widget build(BuildContext context) {
    final bool hasStatus = actions.watchSyncStatusUsecase != null;
    if (!hasStatus) {
      return const SizedBox.shrink();
    }
    return BlocProvider<SyncStatusCubit>(
      create: (_) => SyncStatusCubit(watchUsecase: actions.watchSyncStatusUsecase!)..watch(),
      child: BlocBuilder<SyncStatusCubit, StreamState<SyncStatusEntity>>(
        builder: (BuildContext context, StreamState<SyncStatusEntity> state) {
          if (state is! SuccessStreamState<SyncStatusEntity>) {
            return const SizedBox.shrink();
          }
          final SyncStatusEntity status = state.data;
          final DateTime? at = status.lastContactAt;
          if (status.state != SyncState.offline || at == null) {
            return const SizedBox.shrink();
          }
          final ClinicNow local = ClinicTime.at(at, timezone);
          final String time = clockText(local.minutes);
          return Padding(
            padding: const EdgeInsets.only(top: AppSizes.s8),
            child: Text(
              DoctorsStrings.weekSyncedAt.tr(args: <String>[time]),
              style: context.type.caption.copyWith(color: context.colors.textMuted),
            ),
          );
        },
      ),
    );
  }
}
