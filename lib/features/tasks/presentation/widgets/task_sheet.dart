import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/auth/domain/entities/role_limits.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/licence/presentation/widgets/licence_write_scope.dart';
import 'package:synapse/core/strings/task_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/utils/date_input.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_date_field.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_time_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/sync_issues/presentation/record_not_saved.dart';
import 'package:synapse/features/tasks/domain/task_entities.dart';
import 'package:synapse/features/tasks/domain/task_people.dart';
import 'package:synapse/features/tasks/presentation/manager/tasks_cubit.dart';
import 'package:synapse/features/tasks/presentation/widgets/task_labels.dart';

/// "New task" / "New daily routine" (or change one): what to do, for whom, when. Few fields with
/// the usual answers already chosen: for Reception, today, any time.
Future<void> showTaskSheet(
  BuildContext context, {
  required TasksCubit cubit,
  required bool routine,
  required DateTime today,
  required String branchId,
  StaffTask? task,
  TaskRoutine? editRoutine,
}) {
  return showAppSideSheet<void>(
    context,
    builder: (BuildContext sheet) => _TaskSheet(
      cubit: cubit,
      routine: routine,
      today: today,
      branchId: branchId,
      task: task,
      editRoutine: editRoutine,
      onClose: () => Navigator.of(sheet).pop(),
    ),
  );
}

class _TaskSheet extends StatefulWidget {
  const _TaskSheet({
    required this.cubit,
    required this.routine,
    required this.today,
    required this.branchId,
    required this.onClose,
    this.task,
    this.editRoutine,
  });

  final TasksCubit cubit;
  final bool routine;
  final DateTime today;
  final String branchId;
  final VoidCallback onClose;
  final StaffTask? task;
  final TaskRoutine? editRoutine;

  @override
  State<_TaskSheet> createState() => _TaskSheetState();
}

class _TaskSheetState extends State<_TaskSheet> {
  /// The branches the member's role works in; null when no member is signed in (no lock).
  BranchScope? get _reach {
    final CurrentMember? m = widget.cubit.member;
    return m == null || m.roleKey == RoleKey.owner ? null : m.limits.branches;
  }

  late final TaskBase? _old = widget.routine ? widget.editRoutine : widget.task;
  late final TextEditingController _title = TextEditingController(text: _old?.title ?? '');
  late final TextEditingController _note = TextEditingController(text: _old?.note ?? '');
  late final TextEditingController _day = TextEditingController(
    text: DateInput.format(DateTime.tryParse(widget.task?.dueDate ?? '') ?? widget.today),
  );
  late DateTime? _date = DateTime.tryParse(widget.task?.dueDate ?? '') ?? widget.today;
  late int? _time = _old?.dueMin;
  late bool _urgent = _old?.urgent ?? false;
  late Set<int> _weekdays = <int>{...?widget.editRoutine?.weekdays};
  late bool _everyDay = _weekdays.isEmpty;
  TaskFor? _for;

  /// The branch picked in "Branch" ('' = all branches); null until the member picks one.
  String? _branchPick;
  Failure? _failure;
  bool _busy = false;

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    _day.dispose();
    super.dispose();
  }

  TaskFor? _chosen(List<TaskFor> options) {
    if (_for != null) {
      return _for;
    }
    for (final TaskFor o in options) {
      if (_old != null && o.matches(_old)) {
        return o;
      }
    }
    // New: Reception (all receptionists) by default.
    return _old == null && options.isNotEmpty ? options.first : null;
  }

  static String _iso(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  /// The branch the task is kept to: the one picked, or the old one, or (for "Everyone") this
  /// branch; null = every branch. With one branch only, as before: "Everyone" is this branch.
  String? _branchOf(TaskFor? who, TaskPeople people) {
    final String? picked = _branchPick;
    if (picked != null && people.branches.length > 1) {
      return picked.isEmpty ? null : picked;
    }
    if (_old != null && people.branches.length > 1) {
      return _old.branchId;
    }
    return who?.assign == TaskAssign.branch ? widget.branchId : _old?.branchId;
  }

  Future<void> _save(TaskFor? who) async {
    final String? branch = _branchOf(who, widget.cubit.state.people);
    final Failure? f;
    setState(() => _busy = true);
    if (widget.routine) {
      final TaskRoutine? r = widget.editRoutine;
      f = await widget.cubit.saveRoutine(
        TaskRoutine(
          id: r?.id ?? '',
          title: _title.text,
          note: _note.text,
          assignTo: who?.assign ?? TaskAssign.role,
          memberId: who?.assign == TaskAssign.member ? who?.id : null,
          roleId: who?.assign == TaskAssign.role ? who?.id : null,
          branchId: branch,
          dueMin: _time,
          urgent: _urgent,
          weekdays: _everyDay ? const <int>[] : (_weekdays.toList()..sort()),
          active: r?.active ?? true,
          startsOn: r?.startsOn,
          endsOn: r?.endsOn,
        ),
      );
    } else {
      f = await widget.cubit.saveTask(
        StaffTask(
          id: widget.task?.id ?? '',
          title: _title.text,
          note: _note.text,
          assignTo: who?.assign ?? TaskAssign.role,
          memberId: who?.assign == TaskAssign.member ? who?.id : null,
          roleId: who?.assign == TaskAssign.role ? who?.id : null,
          branchId: branch,
          dueDate: _iso(_date ?? widget.today),
          dueMin: _time,
          urgent: _urgent,
        ),
      );
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _busy = false;
      _failure = f;
    });
    if (f == null) {
      widget.onClose();
      AppToast.show(context, message: TaskStrings.saved.tr(), tone: AppTone.success);
    }
  }

  String? _error(String field) {
    final Failure? f = _failure;
    return f is ValidationFailure && f.field == field ? f.messageKey.tr() : null;
  }

  /// Monday … Sunday in the clinic's language.
  String _weekdayName(int iso) =>
      AppFormat.weekday(DateTime.utc(2024, 1, iso), context.locale.languageCode, short: true);

  @override
  Widget build(BuildContext context) {
    final TaskPeople people = widget.cubit.state.people;
    final List<TaskFor> options = TaskFor.options(people);
    final TaskFor? who = _chosen(options);
    final bool editing = _old != null;
    final AppColors c = context.colors;
    return AppSideSheet(
      title:
          (widget.routine
                  ? (editing ? TaskStrings.editRoutine : TaskStrings.newRoutine)
                  : (editing ? TaskStrings.editTask : TaskStrings.newTask))
              .tr(),
      closeTooltip: TaskStrings.close.tr(),
      onCloseRequested: widget.onClose,
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s8,
        children: <Widget>[
          // Any refusal shows here, next to Save, where the eyes are (the sheet may be scrolled).
          if (_failure != null)
            Text(
              key: const ValueKey<String>('task_error'),
              _failure!.messageKey.tr(),
              style: context.type.body.copyWith(color: c.danger),
            ),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: <Widget>[
              AppButton(
                key: const ValueKey<String>('task_save'),
                label: TaskStrings.save.tr(),
                isLoading: _busy,
                onPressed: _busy || !LicenceWriteScope.canWrite(context)
                    ? null
                    : () => unawaited(_save(who)),
                disabledReason: LicenceWriteScope.canWrite(context)
                    ? null
                    : TaskStrings.taskReadOnly.tr(),
              ),
            ],
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s16,
        children: <Widget>[
          // A task or routine this PC saved but the clinic's server refused says so, with Retry (F25 / F26).
          if (_old != null) RecordNotSaved(recordIds: <String>{_old.id}),
          AppTextField(
            key: const ValueKey<String>('task_title'),
            controller: _title,
            label: TaskStrings.fieldTitle.tr(),
            autofocus: !editing,
            maxLength: 120,
            errorText: _error('title'),
          ),
          AppSelect<TaskFor>(
            key: const ValueKey<String>('task_for'),
            items: options,
            labelOf: (TaskFor o) => o.text,
            value: who,
            label: TaskStrings.fieldFor.tr(),
            help: TaskStrings.fieldForHelp.tr(),
            placeholder: TaskStrings.fieldFor.tr(),
            onChanged: (TaskFor o) => setState(() => _for = o),
          ),
          if (_error('assignee') != null)
            Text(_error('assignee')!, style: context.type.caption.copyWith(color: c.danger)),
          if (people.branches.length > 1)
            AppSelect<String>(
              key: const ValueKey<String>('task_branch'),
              // Only the branches this member's role reaches; "All branches" needs them all.
              items: <String>[
                if (_reach == null || _reach!.isAll) '',
                for (final TaskBranch b in people.branches)
                  if (_reach == null || _reach!.covers(b.id)) b.id,
              ],
              labelOf: (String id) =>
                  id.isEmpty ? TaskStrings.everyBranch.tr() : (people.branchName(id) ?? id),
              value: _branchOf(who, people) ?? '',
              label: TaskStrings.fieldBranch.tr(),
              help: TaskStrings.fieldBranchHelp.tr(),
              placeholder: TaskStrings.fieldBranch.tr(),
              onChanged: (String id) => setState(() => _branchPick = id),
            ),
          if (widget.routine) ...<Widget>[
            AppSegmented<bool>(
              key: const ValueKey<String>('task_every_day'),
              label: TaskStrings.fieldDays.tr(),
              segments: <AppSegment<bool>>[
                AppSegment<bool>(value: true, label: TaskStrings.everyDay.tr()),
                AppSegment<bool>(value: false, label: TaskStrings.someDays.tr()),
              ],
              value: _everyDay,
              onChanged: (bool v) => setState(() => _everyDay = v),
            ),
            if (!_everyDay)
              Wrap(
                spacing: AppSizes.s8,
                runSpacing: AppSizes.s8,
                children: <Widget>[
                  for (int d = 1; d <= 7; d++)
                    AppChip(
                      key: ValueKey<String>('task_day_$d'),
                      label: _weekdayName(d),
                      selected: _weekdays.contains(d),
                      onPressed: () => setState(() {
                        _weekdays = <int>{..._weekdays};
                        if (!_weekdays.remove(d)) {
                          _weekdays.add(d);
                        }
                      }),
                    ),
                ],
              ),
          ] else
            AppDateField(
              key: const ValueKey<String>('task_day'),
              controller: _day,
              label: TaskStrings.fieldDay.tr(),
              firstDate: widget.today,
              onDateParsed: (DateTime? d) => _date = d,
            ),
          AppTimeField(
            key: const ValueKey<String>('task_time'),
            value: _time,
            label: TaskStrings.fieldTime.tr(),
            help: TaskStrings.fieldTimeHelp.tr(),
            onChanged: (int? m) => setState(() => _time = m),
          ),
          AppTextField(
            key: const ValueKey<String>('task_note'),
            controller: _note,
            label: TaskStrings.fieldNote.tr(),
            maxLength: 500,
          ),
          AppCheckbox(
            key: const ValueKey<String>('task_urgent'),
            value: _urgent,
            label: TaskStrings.fieldUrgent.tr(),
            onChanged: (bool v) => setState(() => _urgent = v),
          ),
        ],
      ),
    );
  }
}
