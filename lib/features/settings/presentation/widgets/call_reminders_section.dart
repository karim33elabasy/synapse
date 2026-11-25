import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/region/call_reminders.dart';
import 'package:synapse/core/strings/task_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/features/settings/presentation/manager/clinic_rules_cubit.dart';

String reminderUnitLabel(ReminderUnit u) => switch (u) {
  ReminderUnit.minutes => TaskStrings.remUnitMinutes,
  ReminderUnit.hours => TaskStrings.remUnitHours,
  ReminderUnit.days => TaskStrings.remUnitDays,
}.tr();

/// Settings → Clinic: the calls reception makes before or after a booking (off by default).
class CallRemindersSection extends StatefulWidget {
  const CallRemindersSection({required this.initial, required this.busy, super.key});

  final List<CallReminder> initial;
  final bool busy;

  @override
  State<CallRemindersSection> createState() => _CallRemindersSectionState();
}

class _Row {
  _Row(CallReminder r)
    : when = r.when,
      unit = r.unit,
      amount = TextEditingController(text: '${r.amount}'),
      label = TextEditingController(text: r.label ?? '');

  ReminderWhen when;
  ReminderUnit unit;
  final TextEditingController amount;
  final TextEditingController label;

  int? get n => int.tryParse(amount.text.trim());

  bool get valid => n != null && n! >= 1 && n! <= unit.max && label.text.trim().length <= 80;

  CallReminder get value =>
      CallReminder(when: when, amount: n ?? 1, unit: unit, label: label.text.trim());

  void dispose() {
    amount.dispose();
    label.dispose();
  }
}

class _CallRemindersSectionState extends State<CallRemindersSection> {
  late final List<_Row> _rows = <_Row>[for (final CallReminder r in widget.initial) _Row(r)];

  @override
  void dispose() {
    for (final _Row r in _rows) {
      r.dispose();
    }
    super.dispose();
  }

  void _add(CallReminder r) => setState(() => _rows.add(_Row(r)));

  bool get _valid => _rows.every((_Row r) => r.valid) && _rows.length <= 10;

  List<CallReminder> get _value => <CallReminder>[for (final _Row r in _rows) r.value];

  bool get _changed {
    final List<CallReminder> now = _value;
    if (now.length != widget.initial.length) {
      return true;
    }
    for (int i = 0; i < now.length; i++) {
      final CallReminder a = now[i];
      final CallReminder b = widget.initial[i];
      if (a.key != b.key || (a.label ?? '') != (b.label ?? '')) {
        return true;
      }
    }
    return false;
  }

  Widget _row(int i) {
    final AppColors c = context.colors;
    final _Row r = _rows[i];
    final bool enabled = !widget.busy;
    return Container(
      key: ValueKey<String>('reminder_row_$i'),
      padding: const EdgeInsets.all(AppSizes.s12),
      decoration: BoxDecoration(
        color: c.surfaceSunken,
        borderRadius: BorderRadius.circular(AppSizes.rMd),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s8,
        children: <Widget>[
          Wrap(
            spacing: AppSizes.s12,
            runSpacing: AppSizes.s8,
            crossAxisAlignment: WrapCrossAlignment.end,
            children: <Widget>[
              SizedBox(
                width: 200,
                child: AppSegmented<ReminderWhen>(
                  key: ValueKey<String>('reminder_when_$i'),
                  segments: <AppSegment<ReminderWhen>>[
                    AppSegment<ReminderWhen>(
                      value: ReminderWhen.before,
                      label: TaskStrings.remBefore.tr(),
                    ),
                    AppSegment<ReminderWhen>(
                      value: ReminderWhen.after,
                      label: TaskStrings.remAfter.tr(),
                    ),
                  ],
                  value: r.when,
                  onChanged: (ReminderWhen w) {
                    if (enabled) {
                      setState(() => r.when = w);
                    }
                  },
                ),
              ),
              SizedBox(
                width: 110,
                child: AppTextField(
                  key: ValueKey<String>('reminder_amount_$i'),
                  controller: r.amount,
                  label: TaskStrings.remAmount.tr(),
                  kind: AppTextFieldKind.number,
                  ltr: true,
                  enabled: enabled,
                  errorText: r.n != null && r.n! >= 1 && r.n! <= r.unit.max
                      ? null
                      : TaskStrings.remTooMuch.tr(),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              SizedBox(
                width: 150,
                child: AppSelect<ReminderUnit>(
                  key: ValueKey<String>('reminder_unit_$i'),
                  items: ReminderUnit.values,
                  labelOf: reminderUnitLabel,
                  value: r.unit,
                  placeholder: TaskStrings.remUnitDays.tr(),
                  onChanged: (ReminderUnit u) => setState(() => r.unit = u),
                ),
              ),
              AppButton(
                key: ValueKey<String>('reminder_remove_$i'),
                label: TaskStrings.remRemove.tr(),
                variant: AppButtonVariant.ghost,
                onPressed: enabled ? () => setState(() => _rows.removeAt(i).dispose()) : null,
              ),
            ],
          ),
          AppTextField(
            key: ValueKey<String>('reminder_label_$i'),
            controller: r.label,
            label: TaskStrings.remLabel.tr(),
            placeholder:
                (r.when == ReminderWhen.before
                        ? TaskStrings.callBeforeDefault
                        : TaskStrings.callAfterDefault)
                    .tr(),
            maxLength: 80,
            enabled: enabled,
            onChanged: (_) => setState(() {}),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final ClinicRulesCubit cubit = context.read<ClinicRulesCubit>();
    final bool hasAfter = _rows.any((_Row r) => r.when == ReminderWhen.after);
    return AppSection(
      key: const ValueKey<String>('call_reminders_section'),
      title: TaskStrings.remTitle.tr(),
      help: TaskStrings.remHelp.tr(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s12,
        children: <Widget>[
          if (_rows.isEmpty) ...<Widget>[
            Text(
              TaskStrings.remOff.tr(),
              key: const ValueKey<String>('reminders_off'),
              style: context.type.body.copyWith(color: c.textSecondary),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              spacing: AppSizes.s8,
              children: <Widget>[
                Flexible(
                  child: AppButton(
                    key: const ValueKey<String>('reminders_recommended'),
                    label: TaskStrings.remRecommended.tr(),
                    variant: AppButtonVariant.soft,
                    onPressed: widget.busy ? null : () => _add(CallReminder.recommended),
                  ),
                ),
                AppInfoTip(body: TaskStrings.remRecommendedInfo.tr()),
              ],
            ),
          ],
          for (int i = 0; i < _rows.length; i++) _row(i),
          if (hasAfter) Text(TaskStrings.remAfterNote.tr(), style: context.type.caption),
          Row(
            children: <Widget>[
              if (_rows.length < 10)
                AppButton(
                  key: const ValueKey<String>('reminders_add'),
                  label: TaskStrings.remAdd.tr(),
                  icon: AppIcons.add,
                  variant: AppButtonVariant.ghost,
                  onPressed: widget.busy ? null : () => _add(CallReminder.recommended),
                ),
              const Spacer(),
              AppButton(
                key: const ValueKey<String>('reminders_save'),
                label: TaskStrings.save.tr(),
                isLoading: widget.busy,
                onPressed: widget.busy || !_valid || !_changed
                    ? null
                    : () => unawaited(
                        cubit.save(<String, dynamic>{
                          'call_reminders': <Map<String, dynamic>>[
                            for (final CallReminder r in _value) r.toMap(),
                          ],
                        }),
                      ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
