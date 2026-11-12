import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/strings/doctors_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_branch_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_day_entity.dart';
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
                  child: _TodayBody(onSeeWeek: widget.onSeeWeek),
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
  const _TodayBody({required this.onSeeWeek});

  final VoidCallback onSeeWeek;

  @override
  Widget build(BuildContext context) {
    final StreamState<TodayView> state = context.watch<TodayCubit>().state;
    if (state is FailureStreamState<TodayView>) {
      return AppEmptyState(icon: AppIcons.doctors, title: state.failure.messageKey.tr());
    }
    if (state is! SuccessStreamState<TodayView>) {
      return const Center(child: CircularProgressIndicator());
    }
    final List<DoctorDay> days = state.data.days;
    if (days.isEmpty) {
      return AppEmptyState(
        icon: AppIcons.doctors,
        title: DoctorsStrings.todayEmpty.tr(),
        action: AppButton(label: DoctorsStrings.todaySeeWeek.tr(), onPressed: onSeeWeek),
      );
    }
    return ListView(
      children: <Widget>[
        _Group(title: DoctorsStrings.todayNow.tr(), days: days, group: DayGroup.now),
        _Group(title: DoctorsStrings.todayLater.tr(), days: days, group: DayGroup.later),
        _Group(title: DoctorsStrings.todayFinished.tr(), days: days, group: DayGroup.finished),
      ],
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.title, required this.days, required this.group});

  final String title;
  final List<DoctorDay> days;
  final DayGroup group;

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
              child: _DayCard(day: d),
            ),
        ],
      ),
    );
  }
}

class _DayCard extends StatelessWidget {
  const _DayCard({required this.day});

  final DoctorDay day;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final String name = day.doctor.displayName;
    final Color hue =
        AppColors.departmentHues[day.doctor.departmentColorIndex % AppColors.departmentHues.length];
    final String hours = switch (day.group) {
      DayGroup.now => DoctorsStrings.todayUntil.tr(args: <String>[clockText(day.endsMin % 1440)]),
      DayGroup.later => DoctorsStrings.todayFrom.tr(
        args: <String>[clockText(day.startsMin % 1440)],
      ),
      DayGroup.finished => '${clockText(day.period.startsMin)} – ${clockText(day.period.endsMin)}',
    };
    return Container(
      padding: const EdgeInsets.all(AppSizes.s16),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(AppSizes.r6),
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
              children: <Widget>[
                Text(name, style: t.bodyStrong),
                Text(
                  <String>[
                    if (day.doctor.departmentName != null) day.doctor.departmentName!,
                    if (day.period.room != null && day.period.room!.isNotEmpty) day.period.room!,
                  ].join(' · '),
                  style: t.caption.copyWith(color: c.textMuted),
                ),
              ],
            ),
          ),
          Text(hours, style: t.body),
        ],
      ),
    );
  }
}
