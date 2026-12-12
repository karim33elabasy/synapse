import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/auth/system_member.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/licence/presentation/widgets/licence_write_scope.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/task_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_list_tile.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_tabs.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/desk/presentation/widgets/desk_block.dart';
import 'package:synapse/features/sync_issues/presentation/record_not_saved.dart';
import 'package:synapse/features/tasks/domain/task_entities.dart';
import 'package:synapse/features/tasks/presentation/manager/tasks_cubit.dart';
import 'package:synapse/features/tasks/presentation/widgets/task_labels.dart';
import 'package:synapse/features/tasks/presentation/widgets/task_sheet.dart';

enum _Tab { open, routines, history }

/// Tasks for the staff: open one-off tasks, daily routines, and what was done (with problems and
/// what happened). Owner and managers with "tasks.manage".
class TasksScreen extends StatefulWidget {
  const TasksScreen({required this.today, required this.branchId, super.key});

  /// The clinic's day (the default day of a new task).
  final DateTime today;
  final String branchId;

  @override
  State<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends State<TasksScreen> {
  _Tab _tab = _Tab.open;

  TasksCubit get _cubit => context.read<TasksCubit>();

  Future<void> _open({required bool routine, StaffTask? task, TaskRoutine? r}) => showTaskSheet(
    context,
    cubit: _cubit,
    routine: routine,
    today: widget.today,
    branchId: widget.branchId,
    task: task,
    editRoutine: r,
  );

  Future<void> _done(Future<Failure?> work) async {
    final Failure? f = await work;
    if (!mounted) {
      return;
    }
    AppToast.show(
      context,
      message: (f?.messageKey ?? TaskStrings.saved).tr(),
      tone: f == null ? AppTone.success : AppTone.danger,
    );
  }

  String _day(String date) {
    final DateTime? d = DateTime.tryParse(date);
    return d == null ? date : AppFormat.weekdayDate(d, context.locale.languageCode);
  }

  String _time(int? m) => m == null ? TaskStrings.anyTime.tr() : deskClock(m);

  String _days(TaskRoutine r) => r.weekdays.isEmpty
      ? TaskStrings.everyDay.tr()
      : r.weekdays
            .map(
              (int d) => AppFormat.weekday(
                DateTime.utc(2024, 1, d),
                context.locale.languageCode,
                short: true,
              ),
            )
            .join('، ');

  @override
  Widget build(BuildContext context) {
    final bool writable = LicenceWriteScope.canWrite(context);
    return BlocBuilder<TasksCubit, TasksState>(
      builder: (BuildContext context, TasksState s) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            AppPageHeader(
              title: TaskStrings.title.tr(),
              subtitle: TaskStrings.subtitle.tr(),
              primaryAction: Wrap(
                spacing: AppSizes.s8,
                runSpacing: AppSizes.s8,
                children: <Widget>[
                  AppButton(
                    key: const ValueKey<String>('tasks_new_routine'),
                    label: TaskStrings.newRoutine.tr(),
                    icon: AppIcons.add,
                    variant: AppButtonVariant.secondary,
                    onPressed: writable ? () => unawaited(_open(routine: true)) : null,
                  ),
                  AppButton(
                    key: const ValueKey<String>('tasks_new_task'),
                    label: TaskStrings.newTask.tr(),
                    icon: AppIcons.add,
                    onPressed: writable ? () => unawaited(_open(routine: false)) : null,
                  ),
                ],
              ),
            ),
            if (s.overdue > 0) ...<Widget>[
              const SizedBox(height: AppSizes.s12),
              AppBanner(
                key: const ValueKey<String>('tasks_overdue_replies'),
                message: TaskStrings.taskOverdueReplies.tr(args: <String>['${s.overdue}']),
                icon: AppIcons.chat,
                fg: context.colors.warning,
                bg: context.colors.warningSoft,
                action: AppButton(
                  label: TaskStrings.taskOverdueOpen.tr(),
                  variant: AppButtonVariant.secondary,
                  onPressed: () => context.go(AppRoutes.desk),
                ),
              ),
            ],
            const SizedBox(height: AppSizes.s12),
            AppTabs<_Tab>(
              tabs: <AppTab<_Tab>>[
                AppTab<_Tab>(
                  value: _Tab.open,
                  label: '${TaskStrings.tabOpen.tr()} (${s.open.length})',
                ),
                AppTab<_Tab>(
                  value: _Tab.routines,
                  label:
                      '${TaskStrings.tabRoutines.tr()} '
                      '(${(s.routines ?? const <TaskRoutine>[]).length})',
                ),
                AppTab<_Tab>(value: _Tab.history, label: TaskStrings.tabHistory.tr()),
              ],
              value: _tab,
              onChanged: (_Tab t) => setState(() => _tab = t),
            ),
            const SizedBox(height: AppSizes.s12),
            Expanded(child: _body(s, writable)),
          ],
        );
      },
    );
  }

  Widget _body(TasksState s, bool writable) {
    if (s.failure != null && !s.loaded) {
      return AppErrorState(
        message: s.failure!.messageKey.tr(),
        retryLabel: TaskStrings.close.tr(),
        onRetry: _cubit.start,
      );
    }
    if (!s.loaded) {
      return const AppSkeleton();
    }
    final List<Widget> rows = switch (_tab) {
      _Tab.open => <Widget>[for (final StaffTask t in s.open) _openRow(s, t, writable)],
      _Tab.routines => <Widget>[
        for (final TaskRoutine r in s.routines!) _routineRow(s, r, writable),
      ],
      _Tab.history => <Widget>[for (final StaffTask t in s.history) _historyRow(s, t)],
    };
    if (rows.isEmpty) {
      return AppEmptyState(
        key: ValueKey<String>('tasks_empty_${_tab.name}'),
        icon: AppIcons.checkCircle,
        title: switch (_tab) {
          _Tab.open => TaskStrings.emptyOpen,
          _Tab.routines => TaskStrings.emptyRoutines,
          _Tab.history => TaskStrings.emptyHistory,
        }.tr(),
      );
    }
    return ListView.separated(
      itemCount: rows.length,
      separatorBuilder: (_, _) => const SizedBox(height: AppSizes.s8),
      itemBuilder: (_, int i) => rows[i],
    );
  }

  Widget _line(List<String> parts, {bool urgent = false}) {
    final AppColors c = context.colors;
    return Wrap(
      spacing: AppSizes.s8,
      runSpacing: AppSizes.s4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        if (urgent) AppStatusChip(label: TaskStrings.urgentChip.tr(), tone: AppTone.danger),
        Text(
          parts.where((String p) => p.isNotEmpty).join(' · '),
          style: context.type.caption.copyWith(color: c.textSecondary),
        ),
      ],
    );
  }

  Widget _openRow(TasksState s, StaffTask t, bool writable) => AppCard(
    key: ValueKey<String>('tasks_open_${t.id}'),
    padding: const EdgeInsets.all(AppSizes.s4),
    child: AppListTile(
      title: t.title,
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          RecordNotSaved(recordIds: <String>{t.id}),
          _line(<String>[
            taskForLabel(t, s.people),
            _day(t.dueDate),
            _time(t.dueMin),
            t.note ?? '',
          ], urgent: t.urgent),
        ],
      ),
      onPressed: writable ? () => unawaited(_open(routine: false, task: t)) : null,
      trailing: AppButton(
        key: ValueKey<String>('tasks_take_off_${t.id}'),
        label: TaskStrings.takeOff.tr(),
        variant: AppButtonVariant.ghost,
        onPressed: writable ? () => unawaited(_done(_cubit.cancelTask(t.id))) : null,
      ),
    ),
  );

  Widget _routineRow(TasksState s, TaskRoutine r, bool writable) => AppCard(
    key: ValueKey<String>('tasks_routine_${r.id}'),
    padding: const EdgeInsets.all(AppSizes.s4),
    child: AppListTile(
      title: r.title,
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          RecordNotSaved(recordIds: <String>{r.id}),
          _line(<String>[
            taskForLabel(r, s.people),
            _days(r),
            _time(r.dueMin),
            if (!r.active) TaskStrings.off.tr(),
            r.note ?? '',
          ], urgent: r.urgent),
        ],
      ),
      onPressed: writable ? () => unawaited(_open(routine: true, r: r)) : null,
      trailing: AppButton(
        key: ValueKey<String>('tasks_routine_toggle_${r.id}'),
        label: (r.active ? TaskStrings.turnOff : TaskStrings.turnOn).tr(),
        variant: AppButtonVariant.ghost,
        onPressed: writable
            ? () => unawaited(_done(_cubit.setRoutineActive(r.id, active: !r.active)))
            : null,
      ),
    ),
  );

  Widget _historyRow(TasksState s, StaffTask t) {
    final AppColors c = context.colors;
    final (String label, AppTone tone) = switch (t.status) {
      TaskStatus.done => (TaskStrings.statusDone, AppTone.success),
      TaskStatus.problem => (TaskStrings.statusProblem, AppTone.danger),
      TaskStatus.cancelled || TaskStatus.open => (TaskStrings.statusTakenOff, AppTone.neutral),
    };
    final String who = memberNameLabelOrNull(s.people.memberName(t.doneBy)) ?? '';
    final String when = t.doneAt == null
        ? _day(t.dueDate)
        : '${AppFormat.weekdayDate(t.doneAt!.toLocal(), context.locale.languageCode)}, ${AppFormat.time(t.doneAt!.toLocal(), context.locale.languageCode)}';
    return AppCard(
      key: ValueKey<String>('tasks_history_${t.id}'),
      padding: const EdgeInsets.all(AppSizes.s4),
      child: AppListTile(
        title: t.title,
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          spacing: AppSizes.s4,
          children: <Widget>[
            _line(<String>[
              taskForLabel(t, s.people),
              if (who.isNotEmpty) TaskStrings.doneBy.tr(args: <String>[who, when]) else when,
            ]),
            if (t.problemNote != null)
              Text(
                t.problemNote!,
                key: ValueKey<String>('tasks_problem_${t.id}'),
                style: context.type.body.copyWith(color: c.textPrimary),
              ),
          ],
        ),
        trailing: AppStatusChip(label: label.tr(), tone: tone),
      ),
    );
  }
}
