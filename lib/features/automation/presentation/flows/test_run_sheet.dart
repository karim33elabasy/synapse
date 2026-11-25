import 'dart:async';

import 'package:dartz/dartz.dart' hide State;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_description.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_list_tile.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/core/widgets/app_value_text.dart';
import 'package:synapse/core/widgets/app_watch_builder.dart';
import 'package:synapse/features/automation/domain/entities/flow_editor_data.dart';
import 'package:synapse/features/automation/domain/entities/flow_run.dart';
import 'package:synapse/features/automation/presentation/flows/manager/flow_editor_cubit.dart';
import 'package:synapse/features/automation/presentation/flows/widgets/flow_labels.dart';

/// "Test on my number" (ui-contract "Test run view", decision 5): picks whose details the test uses, starts the
/// test run on the clinic's test number, and follows it live; tags, stages, tasks and scores are "would do" lines,
/// never applied to the real person.
abstract final class TestRun {
  static Future<void> start(BuildContext context, FlowEditorCubit cubit) async {
    final EditorOption? person = await showAppDialog<EditorOption>(
      context,
      builder: (_) => _PersonPicker(search: cubit.uc.searchPeople.call),
    );
    if (person == null || !context.mounted) {
      return;
    }
    final Either<Failure, String> r = await cubit.test(person.id);
    if (!context.mounted) {
      return;
    }
    await r.fold(
      (Failure f) async => AppToast.show(context, message: f.messageKey.tr(), tone: AppTone.danger),
      (String runId) => showAppSideSheet<void>(
        context,
        builder: (_) => TestRunSheet(runId: runId, cubit: cubit, person: person.nameEn),
      ),
    );
  }
}

class _PersonPicker extends StatefulWidget {
  const _PersonPicker({required this.search});

  final Future<Either<Failure, List<EditorOption>>> Function({required String params}) search;

  @override
  State<_PersonPicker> createState() => _PersonPickerState();
}

class _PersonPickerState extends State<_PersonPicker> {
  List<EditorOption> _found = const <EditorOption>[];

  Future<void> _find(String q) async {
    final Either<Failure, List<EditorOption>> r = await widget.search(params: q);
    if (mounted) {
      setState(() => _found = r.getOrElse(() => const <EditorOption>[]));
    }
  }

  @override
  Widget build(BuildContext context) => AppDialog(
    title: AutomationStrings.flowTestPickTitle.tr(),
    body: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s12,
      children: <Widget>[
        AppDescription(AutomationStrings.flowTestPickDesc.tr()),
        AppTextField(
          key: const ValueKey<String>('test_person_search'),
          kind: AppTextFieldKind.search,
          label: AutomationStrings.flowTestPickField.tr(),
          help: AutomationStrings.flowTestPickHelp.tr(),
          autofocus: true,
          onChanged: (String q) => unawaited(_find(q)),
        ),
        for (final EditorOption p in _found)
          AppListTile(
            title: p.nameEn,
            description: p.detail,
            onPressed: () => Navigator.of(context).pop(p),
          ),
      ],
    ),
    actions: <Widget>[
      AppButton(
        label: CommonStrings.cancel.tr(),
        variant: AppButtonVariant.ghost,
        onPressed: () => Navigator.of(context).pop(),
      ),
    ],
  );
}

class TestRunSheet extends StatefulWidget {
  const TestRunSheet({required this.runId, required this.cubit, required this.person, super.key});

  final String runId;
  final FlowEditorCubit cubit;
  final String person;

  @override
  State<TestRunSheet> createState() => _TestRunSheetState();
}

class _TestRunSheetState extends State<TestRunSheet> {
  bool _stopping = false;

  Future<void> _stop() async {
    setState(() => _stopping = true);
    final Either<Failure, dynamic> r = await widget.cubit.uc.stopTest(params: widget.runId);
    if (!mounted) {
      return;
    }
    setState(() => _stopping = false);
    r.fold(
      (Failure f) => AppToast.show(context, message: f.messageKey.tr(), tone: AppTone.danger),
      (_) {},
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppWatchBuilder<Either<Failure, FlowRunEntity?>>(
      watch: () => widget.cubit.uc.watchRun(params: widget.runId),
      watchKey: widget.runId,
      builder: (BuildContext context, AsyncSnapshot<Either<Failure, FlowRunEntity?>> snap) {
        final FlowRunEntity? run = snap.data?.fold((_) => null, (FlowRunEntity? r) => r);
        final bool live = run?.isLive ?? true;
        return AppSideSheet(
          title: AutomationStrings.flowTestTitle.tr(args: <String>[widget.person]),
          closeTooltip: CommonStrings.close.tr(),
          onCloseRequested: () => Navigator.of(context).pop(),
          footer: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: <Widget>[
              AppButton(
                key: const ValueKey<String>('test_stop'),
                label: AutomationStrings.flowTestStop.tr(),
                variant: AppButtonVariant.danger,
                isLoading: _stopping,
                onPressed: live && !_stopping && run != null ? _stop : null,
                disabledReason: AutomationStrings.flowTestEnded.tr(),
              ),
            ],
          ),
          child: run == null ? const AppSkeleton(rows: 3) : _timeline(context, run),
        );
      },
    );
  }

  Widget _timeline(BuildContext context, FlowRunEntity run) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final Map<String, int> numbers =
        widget.cubit.state.data?.graph.numbers() ?? const <String, int>{};
    final List<(DateTime, Widget)> lines = <(DateTime, Widget)>[
      for (final RunLogLine l in run.log)
        (
          l.at,
          Text(switch (l) {
            RunLogLine(result: 'started') => AutomationStrings.flowTestStarted.tr(
              args: <String>[l.to ?? ''],
            ),
            RunLogLine(would: final String w) => AutomationStrings.flowTestWould.tr(
              args: <String>['${numbers[l.stepId] ?? ''}', FlowLabels.would(w)],
            ),
            _ => FlowLabels.reason(l.reason),
          }, style: t.body.copyWith(color: l.would != null ? c.textMuted : c.textSecondary)),
        ),
      for (final RunMessage m in run.messages)
        (m.at, Text(AutomationStrings.flowTestSent.tr(args: <String>[m.body]), style: t.body)),
    ]..sort(((DateTime, Widget) a, (DateTime, Widget) b) => a.$1.compareTo(b.$1));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s12,
      children: <Widget>[
        AppDescription(AutomationStrings.flowTestDesc.tr()),
        AppStatusChip(
          label: run.isLive
              ? AutomationStrings.flowTestRunning.tr()
              : AutomationStrings.flowTestEndedAt.tr(
                  args: <String>[FlowLabels.reason(run.endReason ?? run.status)],
                ),
          tone: run.isLive ? AppTone.info : AppTone.neutral,
        ),
        for (final (DateTime at, Widget line) in lines)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSizes.s12,
            children: <Widget>[
              AppDateText(
                at.toLocal(),
                withTime: true,
                style: t.caption.copyWith(color: c.textMuted),
              ),
              Expanded(child: line),
            ],
          ),
      ],
    );
  }
}
