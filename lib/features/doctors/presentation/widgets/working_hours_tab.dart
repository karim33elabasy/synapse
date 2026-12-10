import 'package:dartz/dartz.dart' show Either, Unit;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/doctors_strings.dart';
import 'package:synapse/core/strings/time_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_date_field.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_reason_dialog.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/doctors/domain/entities/clinic_calendar_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_branch_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/entities/period_entity.dart';
import 'package:synapse/features/doctors/domain/entities/schedule_entity.dart';
import 'package:synapse/features/doctors/domain/params/doctor_params.dart';
import 'package:synapse/features/doctors/domain/rules/period_rules.dart';
import 'package:synapse/features/doctors/domain/usecases/period_usecases.dart';
import 'package:synapse/features/doctors/presentation/doctor_actions.dart';
import 'package:synapse/features/doctors/presentation/manager/doctor_cubits.dart';
import 'package:synapse/features/doctors/presentation/widgets/period_dialog.dart';

/// The profile's "Working hours" tab (specs/003 T103): the regular week and the dated schedules, the seven
/// days from the clinic's week start, and the periods of the chosen schedule.
class WorkingHoursTab extends StatelessWidget {
  const WorkingHoursTab({required this.doctor, required this.actions, super.key});

  final DoctorEntity doctor;
  final DoctorActions actions;

  @override
  Widget build(BuildContext context) {
    return BlocProvider<BranchesCubit>(
      create: (_) => BranchesCubit(watchUsecase: actions.watchBranchesUsecase)..watch(),
      child: BlocProvider<ClinicCalendarCubit>(
        create: (_) => ClinicCalendarCubit(watchUsecase: actions.watchCalendarUsecase)..watch(),
        child: BlocProvider<SchedulesCubit>(
          create: (_) =>
              SchedulesCubit(watchUsecase: actions.watchSchedulesUsecase)..watch(doctor.id),
          child: _WorkingHoursBody(doctor: doctor, actions: actions),
        ),
      ),
    );
  }
}

class _WorkingHoursBody extends StatefulWidget {
  const _WorkingHoursBody({required this.doctor, required this.actions});

  final DoctorEntity doctor;
  final DoctorActions actions;

  @override
  State<_WorkingHoursBody> createState() => _WorkingHoursBodyState();
}

class _WorkingHoursBodyState extends State<_WorkingHoursBody> {
  /// The schedule chosen by the person; null means the regular week.
  String? _selectedId;

  @override
  Widget build(BuildContext context) {
    final ClinicCalendarEntity? calendar = switch (context.watch<ClinicCalendarCubit>().state) {
      SuccessStreamState<ClinicCalendarEntity>(:final data) => data,
      _ => null,
    };
    final StreamState<List<ScheduleEntity>> state = context.watch<SchedulesCubit>().state;
    final StreamState<List<DoctorBranchEntity>> branchState = context.watch<BranchesCubit>().state;
    if (calendar == null ||
        state is! SuccessStreamState<List<ScheduleEntity>> ||
        branchState is! SuccessStreamState<List<DoctorBranchEntity>>) {
      return const Center(child: CircularProgressIndicator());
    }
    // Only the branches the doctor works in are offered (all of them when the doctor has no list).
    final List<PeriodBranch> branches = <PeriodBranch>[
      for (final DoctorBranchEntity b in branchState.data)
        if (widget.doctor.branchIds == null || widget.doctor.branchIds!.contains(b.id))
          PeriodBranch(id: b.id, name: b.name),
    ];
    final List<ScheduleEntity> schedules = state.data;
    ScheduleEntity? regular;
    for (final ScheduleEntity s in schedules) {
      if (s.kind == ScheduleKind.regular) {
        regular = s;
      }
    }
    if (regular == null) {
      return Text(DoctorsStrings.hoursEmpty.tr());
    }
    ScheduleEntity selected = regular;
    for (final ScheduleEntity s in schedules) {
      if (s.id == _selectedId) {
        selected = s;
      }
    }
    return BlocProvider<PeriodsCubit>(
      key: ValueKey<String>(selected.id),
      create: (_) =>
          PeriodsCubit(watchUsecase: widget.actions.watchPeriodsUsecase)..watch(selected.id),
      child: _HoursContent(
        doctor: widget.doctor,
        actions: widget.actions,
        branches: branches,
        schedules: schedules,
        selected: selected,
        weekStart: calendar.weekStart,
        timezone: calendar.timezone,
        onSelect: (String id) => setState(() => _selectedId = id),
      ),
    );
  }
}

class _HoursContent extends StatelessWidget {
  const _HoursContent({
    required this.doctor,
    required this.actions,
    required this.branches,
    required this.schedules,
    required this.selected,
    required this.weekStart,
    required this.timezone,
    required this.onSelect,
  });

  final DoctorEntity doctor;
  final DoctorActions actions;
  final List<PeriodBranch> branches;
  final List<ScheduleEntity> schedules;
  final ScheduleEntity selected;
  final int weekStart;

  /// The clinic's time zone: "today" (for the in-use rule) is the clinic's day, not the PC's.
  final String timezone;
  final ValueChanged<String> onSelect;

  DateTime _today(BuildContext context) =>
      ClinicTime.at(context.read<ClockService>().now(), timezone).date;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final StreamState<List<PeriodEntity>> state = context.watch<PeriodsCubit>().state;
    final List<PeriodEntity> periods = state is SuccessStreamState<List<PeriodEntity>>
        ? state.data
        : const <PeriodEntity>[];
    final Set<String> clashing = <String>{};
    for (int i = 0; i < periods.length; i++) {
      for (int j = i + 1; j < periods.length; j++) {
        if (PeriodRules.overlaps(periods[i], periods[j])) {
          clashing
            ..add(periods[i].id)
            ..add(periods[j].id);
        }
      }
    }
    final List<int> days = <int>[for (int i = 0; i < 7; i++) ((weekStart - 1 + i) % 7) + 1];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Wrap(
          spacing: AppSizes.s8,
          runSpacing: AppSizes.s8,
          children: <Widget>[
            for (final ScheduleEntity s in schedules)
              AppChip(
                label: s.kind == ScheduleKind.regular
                    ? DoctorsStrings.scheduleRegular.tr()
                    : DoctorsStrings.scheduleRange.tr(
                        args: <String>[
                          '${s.validFrom!.day}/${s.validFrom!.month}',
                          '${s.validTo!.day}/${s.validTo!.month}',
                        ],
                      ),
                selected: s.id == selected.id,
                onPressed: () => onSelect(s.id),
              ),
            if (actions.canManageDoctors)
              AppButton(
                label: DoctorsStrings.scheduleAddDated.tr(),
                variant: AppButtonVariant.ghost,
                onPressed: () => _addDated(context),
              ),
          ],
        ),
        const SizedBox(height: AppSizes.s16),
        if (clashing.isNotEmpty) ...<Widget>[
          Text(
            DoctorsStrings.periodOverlapping.tr(),
            style: context.type.bodyStrong.copyWith(color: c.danger),
          ),
          const SizedBox(height: AppSizes.s12),
        ],
        for (final int day in days)
          _DayRow(
            weekday: day,
            periods: <PeriodEntity>[
              for (final PeriodEntity p in periods)
                if (p.weekday == day) p,
            ],
            clashing: clashing,
            canManage: actions.canManageDoctors,
            onAdd: () => _openPeriod(context, periods, weekday: day),
            onEdit: (PeriodEntity p) => _openPeriod(context, periods, period: p),
            onRemove: (PeriodEntity p) => _endPeriod(context, p),
            onCopy: (PeriodEntity p) => _copy(context, p, periods),
          ),
      ],
    );
  }

  Future<void> _openPeriod(
    BuildContext context,
    List<PeriodEntity> periods, {
    int? weekday,
    PeriodEntity? period,
  }) async {
    await showPeriodDialog(
      context,
      actions: actions,
      doctorId: doctor.id,
      schedule: selected,
      existing: periods,
      branches: branches,
      today: _today(context),
      doctorBranchIds: doctor.branchIds,
      weekday: weekday,
      period: period,
    );
  }

  Future<void> _endPeriod(BuildContext context, PeriodEntity p, {String? reason}) async {
    final Either<Failure, Unit> result = await actions.endPeriodUsecase(
      params: EndPeriodParams(
        period: p,
        schedule: selected,
        today: _today(context),
        reason: reason,
        member: actions.member,
      ),
    );
    if (!context.mounted) {
      return;
    }
    final Failure? failure = result.fold((Failure f) => f, (_) => null);
    if (failure is ReasonRequiredFailure) {
      final String? typed = await _askReason(context);
      if (typed != null && context.mounted) {
        await _endPeriod(context, p, reason: typed);
      }
      return;
    }
    if (failure != null) {
      AppToast.show(context, message: failure.messageKey.tr(), tone: AppTone.danger);
    }
  }

  Future<void> _copy(
    BuildContext context,
    PeriodEntity source,
    List<PeriodEntity> periods, {
    String? reason,
  }) async {
    final List<int>? picked = await showDialog<List<int>>(
      context: context,
      builder: (BuildContext dialogContext) => _CopyDialog(source: source),
    );
    if (picked == null || picked.isEmpty || !context.mounted) {
      return;
    }
    final Either<Failure, CopyResult> result = await actions.copyPeriodUsecase(
      params: CopyPeriodParams(
        source: source,
        weekdays: picked,
        schedule: selected,
        existing: periods,
        today: _today(context),
        doctorBranchIds: doctor.branchIds,
        reason: reason,
        member: actions.member,
      ),
    );
    if (!context.mounted) {
      return;
    }
    final Failure? failure = result.fold((Failure f) => f, (_) => null);
    if (failure is ReasonRequiredFailure) {
      final String? typed = await _askReason(context);
      if (typed != null && context.mounted) {
        await _copy(context, source, periods, reason: typed);
      }
      return;
    }
    if (failure != null) {
      AppToast.show(context, message: failure.messageKey.tr(), tone: AppTone.danger);
      return;
    }
    final CopyResult done = result.getOrElse(
      () => const CopyResult(added: <int>[], skipped: <int, Failure>{}),
    );
    if (done.skipped.isEmpty) {
      AppToast.show(
        context,
        message: DoctorsStrings.periodCopied.counted(done.added.length),
        tone: AppTone.success,
      );
    } else {
      final String days = done.skipped.keys.map((int d) => TimeStrings.weekday(d).tr()).join(', ');
      AppToast.show(
        context,
        message: DoctorsStrings.periodCopySkipped.tr(args: <String>[days]),
        tone: AppTone.warning,
      );
    }
  }

  Future<String?> _askReason(BuildContext context) {
    return showAppReasonDialog(
      context,
      title: DoctorsStrings.reasonTitle.tr(),
      body: DoctorsStrings.reasonBody.tr(),
      presets: <String>[
        DoctorsStrings.reasonNewContract.tr(),
        DoctorsStrings.reasonSeason.tr(),
        DoctorsStrings.reasonRequest.tr(),
        DoctorsStrings.reasonCorrection.tr(),
      ],
      confirmLabel: DoctorsStrings.reasonConfirm.tr(),
      cancelLabel: CommonStrings.cancel.tr(),
      typedLabel: CommonStrings.reasonTyped.tr(),
    );
  }

  Future<void> _addDated(BuildContext context) async {
    final String? id = await showDialog<String>(
      context: context,
      builder: (BuildContext _) => _DatedScheduleDialog(
        actions: actions,
        doctorId: doctor.id,
        others: <ScheduleEntity>[
          for (final ScheduleEntity s in schedules)
            if (s.kind == ScheduleKind.dated) s,
        ],
      ),
    );
    if (id != null) {
      onSelect(id);
    }
  }
}

class _DayRow extends StatelessWidget {
  const _DayRow({
    required this.weekday,
    required this.periods,
    required this.clashing,
    required this.canManage,
    required this.onAdd,
    required this.onEdit,
    required this.onRemove,
    required this.onCopy,
  });

  final int weekday;
  final List<PeriodEntity> periods;
  final Set<String> clashing;
  final bool canManage;
  final VoidCallback onAdd;
  final ValueChanged<PeriodEntity> onEdit;
  final ValueChanged<PeriodEntity> onRemove;
  final ValueChanged<PeriodEntity> onCopy;

  @override
  Widget build(BuildContext context) {
    final AppTypography t = context.type;
    final AppColors c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSizes.s16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: AppSizes.s16 * 8,
            child: Text(TimeStrings.weekday(weekday).tr(), style: t.bodyStrong),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (periods.isEmpty)
                  Text(
                    DoctorsStrings.periodDayEmpty.tr(),
                    style: t.caption.copyWith(color: c.textMuted),
                  ),
                for (final PeriodEntity p in periods)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSizes.s8),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            <String>[
                              '${clockText(p.startsMin)} – ${clockText(p.endsMin)}',
                              if (p.branchName != null) p.branchName!,
                              if (p.room != null && p.room!.isNotEmpty) p.room!,
                            ].join(' · '),
                            style: t.body.copyWith(
                              color: clashing.contains(p.id) ? c.danger : c.textPrimary,
                            ),
                          ),
                        ),
                        if (canManage) ...<Widget>[
                          AppButton(
                            label: DoctorsStrings.profileEdit.tr(),
                            variant: AppButtonVariant.ghost,
                            onPressed: () => onEdit(p),
                          ),
                          AppButton(
                            label: DoctorsStrings.periodCopy.tr(),
                            variant: AppButtonVariant.ghost,
                            onPressed: () => onCopy(p),
                          ),
                          AppButton(
                            label: DoctorsStrings.periodRemove.tr(),
                            variant: AppButtonVariant.ghost,
                            onPressed: () => onRemove(p),
                          ),
                        ],
                      ],
                    ),
                  ),
              ],
            ),
          ),
          if (canManage)
            AppButton(
              label: DoctorsStrings.periodAdd.tr(),
              variant: AppButtonVariant.ghost,
              onPressed: onAdd,
            ),
        ],
      ),
    );
  }
}

/// Picks the days to copy a period to (the source's own day is not offered).
class _CopyDialog extends StatefulWidget {
  const _CopyDialog({required this.source});

  final PeriodEntity source;

  @override
  State<_CopyDialog> createState() => _CopyDialogState();
}

class _CopyDialogState extends State<_CopyDialog> {
  final Set<int> _picked = <int>{};

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      title: DoctorsStrings.periodCopyTitle.tr(),
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          for (int d = 1; d <= 7; d++)
            if (d != widget.source.weekday)
              AppCheckbox(
                value: _picked.contains(d),
                label: TimeStrings.weekday(d).tr(),
                onChanged: (bool v) => setState(() => v ? _picked.add(d) : _picked.remove(d)),
              ),
        ],
      ),
      actions: <Widget>[
        AppButton(
          label: CommonStrings.cancel.tr(),
          variant: AppButtonVariant.secondary,
          onPressed: () => Navigator.of(context).pop(),
        ),
        AppButton(
          label: DoctorsStrings.periodCopyConfirm.tr(),
          onPressed: _picked.isEmpty
              ? null
              : () => Navigator.of(context).pop(_picked.toList()..sort()),
        ),
      ],
    );
  }
}

/// A dated schedule: a range of days that replaces the regular week (specs/003 T103).
class _DatedScheduleDialog extends StatefulWidget {
  const _DatedScheduleDialog({required this.actions, required this.doctorId, required this.others});

  final DoctorActions actions;
  final String doctorId;
  final List<ScheduleEntity> others;

  @override
  State<_DatedScheduleDialog> createState() => _DatedScheduleDialogState();
}

class _DatedScheduleDialogState extends State<_DatedScheduleDialog> {
  DateTime? _from;
  DateTime? _to;
  final TextEditingController _label = TextEditingController();
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _label.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final DateTime? from = _from;
    final DateTime? to = _to;
    if (from == null || to == null) {
      setState(() => _error = DoctorsStrings.validationDatedRange.tr());
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final Either<Failure, String> result = await widget.actions.saveDatedScheduleUsecase(
      params: SaveDatedScheduleParams(
        doctorId: widget.doctorId,
        from: from,
        to: to,
        label: _label.text,
        others: widget.others,
        member: widget.actions.member,
      ),
    );
    if (!mounted) {
      return;
    }
    final Failure? failure = result.fold((Failure f) => f, (_) => null);
    if (failure != null) {
      setState(() {
        _saving = false;
        _error = failure.messageKey.tr();
      });
      return;
    }
    Navigator.of(context).pop(result.getOrElse(() => ''));
  }

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      title: DoctorsStrings.scheduleAddDated.tr(),
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          AppDateField(
            label: DoctorsStrings.scheduleFrom.tr(),
            help: DoctorsStrings.infoScheduleFrom.tr(),
            description: DoctorsStrings.descScheduleFrom.tr(),
            onDateParsed: (DateTime? d) => _from = d,
          ),
          const SizedBox(height: AppSizes.s12),
          AppDateField(
            label: DoctorsStrings.scheduleTo.tr(),
            help: DoctorsStrings.infoScheduleTo.tr(),
            description: DoctorsStrings.descScheduleTo.tr(),
            onDateParsed: (DateTime? d) => _to = d,
          ),
          const SizedBox(height: AppSizes.s12),
          AppTextField(
            controller: _label,
            label: DoctorsStrings.scheduleLabel.tr(),
            help: DoctorsStrings.infoScheduleLabel.tr(),
            description: DoctorsStrings.descScheduleLabel.tr(),
          ),
          if (_error != null) ...<Widget>[const SizedBox(height: AppSizes.s12), Text(_error!)],
        ],
      ),
      actions: <Widget>[
        AppButton(
          label: CommonStrings.cancel.tr(),
          variant: AppButtonVariant.secondary,
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
        ),
        AppButton(
          label: DoctorsStrings.scheduleSave.tr(),
          isLoading: _saving,
          onPressed: _saving ? null : _save,
        ),
      ],
    );
  }
}
