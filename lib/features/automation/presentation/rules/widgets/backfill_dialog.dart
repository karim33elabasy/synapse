import 'dart:async';

import 'package:dartz/dartz.dart' hide State;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/features/automation/domain/entities/flow_editor_data.dart';
import 'package:synapse/features/automation/domain/entities/next_step.dart';
import 'package:synapse/features/automation/domain/entities/rule.dart';
import 'package:synapse/features/automation/domain/rules/rule_rules.dart';
import 'package:synapse/features/automation/presentation/rules/manager/rules_cubit.dart';

/// The answer to the backfill question: [days] for Yes, null for No.
class BackfillAnswer {
  const BackfillAnswer(this.days);

  final int? days;
}

/// Counts the patients of a period; the rules cubit's `backfillCount`.
typedef BackfillCounter = Future<Either<Failure, int>> Function(BackfillCountParams p);

/// Before a rule is switched on: the backfill question when the rule listens to a service or diagnosis it names,
/// otherwise No at once. Null when the question was closed without an answer. [rule] is the saved rule, if any.
Future<BackfillAnswer?> askBackfill(
  BuildContext context, {
  required RulesCubit cubit,
  required String? eventKey,
  required String? itemId,
  RuleEntity? rule,
}) async {
  if (!RuleRules.isTreatment(eventKey) || itemId == null) {
    return const BackfillAnswer(null);
  }
  final String lang = context.locale.languageCode;
  final EditorOption? item = cubit.state.options.items
      .where((EditorOption o) => o.id == itemId)
      .firstOrNull;
  return showBackfillDialog(
    context,
    count: cubit.backfillCount,
    eventKey: eventKey!,
    itemId: itemId,
    itemName: item?.nameIn(lang) ?? AutomationStrings.nextRemovedItem.tr(),
    // The server counts the saved rule; an edited event or item is counted on this PC.
    ruleId: rule != null && rule.eventKey == eventKey && rule.eventItemId == itemId
        ? rule.id
        : null,
  );
}

/// Switching on a service or diagnosis rule (decision 10, FR-038): "N patients had "X" in the last [30 / 60 / 90]
/// days. Add them?". The count comes first and follows the period before the answer; **No** is focused, so Enter
/// answers No. Returns null when closed without an answer (nothing is saved).
Future<BackfillAnswer?> showBackfillDialog(
  BuildContext context, {
  required BackfillCounter count,
  required String eventKey,
  required String itemId,
  required String itemName,
  String? ruleId,
}) => showAppDialog<BackfillAnswer>(
  context,
  builder: (_) => _BackfillDialog(
    count: count,
    eventKey: eventKey,
    itemId: itemId,
    itemName: itemName,
    ruleId: ruleId,
  ),
);

class _BackfillDialog extends StatefulWidget {
  const _BackfillDialog({
    required this.count,
    required this.eventKey,
    required this.itemId,
    required this.itemName,
    this.ruleId,
  });

  final BackfillCounter count;
  final String eventKey;
  final String itemId;
  final String itemName;
  final String? ruleId;

  @override
  State<_BackfillDialog> createState() => _BackfillDialogState();
}

class _BackfillDialogState extends State<_BackfillDialog> {
  int _days = BackfillPeriod.initial;
  final Map<int, int> _counts = <int, int>{};
  final Set<int> _failed = <int>{};

  @override
  void initState() {
    super.initState();
    unawaited(_load(_days));
  }

  Future<void> _load(int days) async {
    if (_counts.containsKey(days)) {
      return;
    }
    final Either<Failure, int> r = await widget.count(
      BackfillCountParams(
        ruleId: widget.ruleId,
        eventKey: widget.eventKey,
        itemId: widget.itemId,
        days: days,
      ),
    );
    if (mounted) {
      setState(() => r.fold((_) => _failed.add(days), (int n) => _counts[days] = n));
    }
  }

  void _no() => Navigator.of(context).pop(const BackfillAnswer(null));

  void _period(int days) {
    setState(() => _days = days);
    unawaited(_load(days));
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final int? n = _counts[_days];
    final bool failed = _failed.contains(_days);
    final String line = n != null
        ? AutomationStrings.bfQuestion.tr(args: <String>['$n', widget.itemName, '$_days'])
        : (failed ? AutomationStrings.bfCountFailed : AutomationStrings.bfCounting).tr();
    return AppDialog(
      key: const ValueKey<String>('backfill_dialog'),
      title: AutomationStrings.bfTitle.tr(),
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSizes.s12,
        children: <Widget>[
          Semantics(
            liveRegion: true,
            child: Text(
              line,
              key: const ValueKey<String>('backfill_question'),
              style: t.bodyStrong.copyWith(color: failed ? c.danger : c.textPrimary),
            ),
          ),
          AppSegmented<int>(
            key: const ValueKey<String>('backfill_period'),
            label: AutomationStrings.bfPeriod.tr(),
            help: AutomationStrings.bfPeriodHelp.tr(),
            segments: <AppSegment<int>>[
              for (final int d in BackfillPeriod.days)
                AppSegment<int>(
                  value: d,
                  label: AutomationStrings.bfDays.tr(args: <String>['$d']),
                ),
            ],
            value: _days,
            onChanged: _period,
          ),
          Text(AutomationStrings.bfDesc.tr()),
        ],
      ),
      actions: <Widget>[
        AppButton(
          key: const ValueKey<String>('backfill_yes'),
          label: AutomationStrings.bfYes.tr(),
          variant: AppButtonVariant.secondary,
          onPressed: n == null || n == 0
              ? null
              : () => Navigator.of(context).pop(BackfillAnswer(_days)),
          disabledReason: (n == 0 ? AutomationStrings.bfNone : AutomationStrings.bfYesWhy).tr(),
        ),
        AppButton(
          key: const ValueKey<String>('backfill_no'),
          label: AutomationStrings.bfNo.tr(),
          autofocus: true,
          onPressed: _no,
        ),
      ],
    );
  }
}
