import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/growth_strings.dart';
import 'package:synapse/core/strings/plans_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/date_input.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_date_field.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_money.dart';
import 'package:synapse/core/widgets/app_money_field.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/core/widgets/app_tooth_chart.dart';
import 'package:synapse/features/patients/domain/entities/journey.dart';
import 'package:synapse/features/patients/presentation/widgets/journeys_section.dart';
import 'package:synapse/features/sync_issues/presentation/record_not_saved.dart';
import 'package:synapse/features/treatment_plans/domain/treatment_plan.dart';
import 'package:synapse/features/treatment_plans/presentation/treatment_plans_cubit.dart';

String planStatusLabel(PlanStatus s) => switch (s) {
  PlanStatus.proposed => PlansStrings.statusProposed,
  PlanStatus.accepted => PlansStrings.statusAccepted,
  PlanStatus.declined => PlansStrings.statusDeclined,
  PlanStatus.done => PlansStrings.statusDone,
  PlanStatus.cancelled => PlansStrings.statusCancelled,
};

AppTone _tone(PlanStatus s) => switch (s) {
  PlanStatus.proposed => AppTone.info,
  PlanStatus.accepted => AppTone.primary,
  PlanStatus.done => AppTone.success,
  PlanStatus.declined => AppTone.warning,
  PlanStatus.cancelled => AppTone.neutral,
};

void _report(BuildContext context, Failure? f) {
  if (!context.mounted || f == null) {
    return;
  }
  AppToast.show(context, message: f.messageKey.tr(), tone: AppTone.danger);
}

Future<void> _act(BuildContext context, Future<Failure?> pending) async {
  final Failure? f = await pending;
  if (!context.mounted) {
    return;
  }
  _report(context, f);
}

/// The person's treatment plans on the profile (dental first): proposed → accepted / declined with a reason →
/// done step by step, steps grouped in visits, teeth on an FDI chart, an estimate. Gives itself its cubit.
class TreatmentPlansSection extends StatefulWidget {
  const TreatmentPlansSection({
    required this.contactId,
    required this.create,
    required this.canEdit,
    this.money,
    super.key,
  });

  final String contactId;
  final TreatmentPlansCubit Function() create;

  /// The plan's money (specs/032 §D: "Agree on price and instalments" and the plan's instalments); [accept]
  /// accepts a proposed plan once the price is agreed. Null shows nothing.
  final Widget Function(TreatmentPlan plan, Future<void> Function()? accept)? money;

  /// `visits.record` and the licence allows writing.
  final bool canEdit;

  @override
  State<TreatmentPlansSection> createState() => _TreatmentPlansSectionState();
}

class _TreatmentPlansSectionState extends State<TreatmentPlansSection> {
  late final TreatmentPlansCubit _cubit = widget.create()..watch(widget.contactId);

  @override
  void didUpdateWidget(TreatmentPlansSection old) {
    super.didUpdateWidget(old);
    _cubit.watch(widget.contactId);
  }

  @override
  void dispose() {
    unawaited(_cubit.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider<TreatmentPlansCubit>.value(
      value: _cubit,
      child: BlocBuilder<TreatmentPlansCubit, TreatmentPlansState>(
        builder: (BuildContext context, TreatmentPlansState s) {
          final AppColors c = context.colors;
          return Padding(
            padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s16),
            child: AppSection(
              key: const ValueKey<String>('treatment_plans'),
              title: PlansStrings.title.tr(),
              help: PlansStrings.help.tr(),
              icon: AppIcons.stepStage,
              action: widget.canEdit
                  ? AppButton(
                      key: const ValueKey<String>('plan_new'),
                      label: PlansStrings.newPlan.tr(),
                      icon: AppIcons.add,
                      variant: AppButtonVariant.soft,
                      onPressed: () => unawaited(_newPlan(context)),
                    )
                  : null,
              child: s.plans.isEmpty
                  ? Text(
                      s.loading ? '' : PlansStrings.none.tr(),
                      style: context.type.body.copyWith(color: c.textSecondary),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: AppSizes.s12,
                      children: <Widget>[
                        for (final TreatmentPlan p in s.plans)
                          _PlanCard(
                            plan: p,
                            currency: CurrencyCode.of(s.currency),
                            canEdit: widget.canEdit,
                            money: widget.money,
                          ),
                      ],
                    ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _newPlan(BuildContext context) async {
    final TreatmentPlansCubit cubit = context.read<TreatmentPlansCubit>();
    final List<PlanDoctor> doctors = await cubit.doctors();
    if (!context.mounted) {
      return;
    }
    await showAppDialog<void>(
      context,
      builder: (_) => BlocProvider<TreatmentPlansCubit>.value(
        value: cubit,
        child: _NewPlanDialog(doctors: doctors),
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({required this.plan, required this.currency, required this.canEdit, this.money});

  final TreatmentPlan plan;
  final CurrencyCode currency;
  final bool canEdit;
  final Widget Function(TreatmentPlan plan, Future<void> Function()? accept)? money;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final TreatmentPlansCubit cubit = context.read<TreatmentPlansCubit>();
    final bool open = plan.status.isOpen;
    final bool doing = plan.status == PlanStatus.accepted || plan.status == PlanStatus.done;
    final String? reason = plan.declineReason;
    final JourneyLostReason? why = JourneyLostReason.fromValue(reason);
    return AppCard(
      key: ValueKey<String>('plan_${plan.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s8,
        children: <Widget>[
          // A change the server refused stays on this PC: say so on the plan itself (QA2 F26).
          RecordNotSaved(recordIds: <String>{plan.id, for (final PlanStep st in plan.steps) st.id}),
          Wrap(
            spacing: AppSizes.s8,
            runSpacing: AppSizes.s4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Text(plan.title, style: context.type.bodyStrong.copyWith(color: c.textPrimary)),
              AppStatusChip(label: planStatusLabel(plan.status).tr(), tone: _tone(plan.status)),
              if (plan.doctorName != null)
                Text(
                  plan.doctorName!,
                  style: context.type.caption.copyWith(color: c.textSecondary),
                ),
              if (plan.status == PlanStatus.declined && why != null)
                Text(
                  lostReasonLabel(why).tr(),
                  style: context.type.caption.copyWith(color: c.textSecondary),
                ),
            ],
          ),
          if (plan.steps.isNotEmpty)
            Wrap(
              spacing: AppSizes.s12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                Text(
                  PlansStrings.progress.counted(
                    plan.countedSteps,
                    args: <String>['${plan.doneCount}', '${plan.countedSteps}'],
                  ),
                  style: context.type.caption.copyWith(color: c.textSecondary),
                ),
                Text(
                  PlansStrings.total.tr(),
                  style: context.type.caption.copyWith(color: c.textSecondary),
                ),
                AppMoney(Money(plan.totalMinor, currency)),
              ],
            ),
          for (final MapEntry<int, List<PlanStep>> v in plan.byStage.entries) ...<Widget>[
            Text(
              PlansStrings.visitNo.tr(args: <String>['${v.key}']),
              style: context.type.caption.copyWith(color: c.textMuted),
            ),
            for (final PlanStep st in v.value)
              _StepRow(step: st, currency: currency, canTick: canEdit && doing),
          ],
          if (money != null &&
              plan.status != PlanStatus.declined &&
              plan.status != PlanStatus.cancelled)
            money!(
              plan,
              plan.status == PlanStatus.proposed && canEdit
                  ? () async => _act(context, cubit.accept(plan.id))
                  : null,
            ),
          if (canEdit && open)
            Wrap(
              spacing: AppSizes.s8,
              runSpacing: AppSizes.s8,
              children: <Widget>[
                AppButton(
                  key: ValueKey<String>('plan_add_${plan.id}'),
                  label: PlansStrings.addStep.tr(),
                  icon: AppIcons.add,
                  variant: AppButtonVariant.secondary,
                  onPressed: () => unawaited(_addStep(context, cubit)),
                ),
                if (plan.status == PlanStatus.proposed) ...<Widget>[
                  AppButton(
                    key: ValueKey<String>('plan_accept_${plan.id}'),
                    label: PlansStrings.accept.tr(),
                    icon: AppIcons.check,
                    variant: AppButtonVariant.soft,
                    onPressed: () => unawaited(_act(context, cubit.accept(plan.id))),
                  ),
                  AppButton(
                    key: ValueKey<String>('plan_decline_${plan.id}'),
                    label: PlansStrings.decline.tr(),
                    variant: AppButtonVariant.ghost,
                    onPressed: () => unawaited(
                      showAppDialog<void>(
                        context,
                        builder: (_) => BlocProvider<TreatmentPlansCubit>.value(
                          value: cubit,
                          child: _DeclineDialog(planId: plan.id),
                        ),
                      ),
                    ),
                  ),
                ],
                AppButton(
                  key: ValueKey<String>('plan_cancel_${plan.id}'),
                  label: PlansStrings.cancel.tr(),
                  variant: AppButtonVariant.ghost,
                  onPressed: () async {
                    final bool sure = await showAppConfirm(
                      context,
                      title: PlansStrings.cancel.tr(),
                      body: plan.title,
                      confirmLabel: PlansStrings.cancel.tr(),
                      cancelLabel: CommonStrings.cancel.tr(),
                      danger: true,
                    );
                    if (sure && context.mounted) {
                      await _act(context, cubit.cancel(plan.id));
                    }
                  },
                ),
              ],
            ),
        ],
      ),
    );
  }

  Future<void> _addStep(BuildContext context, TreatmentPlansCubit cubit) async {
    final List<PlanService> services = await cubit.services();
    if (!context.mounted) {
      return;
    }
    final int nextStage = plan.steps.isEmpty
        ? 1
        : plan.steps.map((PlanStep s) => s.stage).reduce((int a, int b) => a > b ? a : b);
    await showAppDialog<void>(
      context,
      builder: (_) => BlocProvider<TreatmentPlansCubit>.value(
        value: cubit,
        child: _AddStepDialog(
          planId: plan.id,
          services: services,
          currency: currency,
          stage: nextStage,
        ),
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({required this.step, required this.currency, required this.canTick});

  final PlanStep step;
  final CurrencyCode currency;
  final bool canTick;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final TreatmentPlansCubit cubit = context.read<TreatmentPlansCubit>();
    final String teeth = (step.site ?? '').isEmpty ? '' : ' · ${step.site}';
    final String label = '${step.name}$teeth';
    final bool skipped = step.status == StepStatus.skipped;
    return Row(
      children: <Widget>[
        Expanded(
          child: canTick && !skipped
              ? AppCheckbox(
                  key: ValueKey<String>('plan_step_${step.id}'),
                  value: step.status == StepStatus.done,
                  label: label,
                  onChanged: (bool v) => unawaited(
                    _act(context, cubit.setStep(step, v ? StepStatus.done : StepStatus.planned)),
                  ),
                )
              : Text(
                  skipped ? '$label · ${PlansStrings.stepSkip.tr()}' : label,
                  style: context.type.body.copyWith(
                    color: skipped ? c.textMuted : c.textPrimary,
                    decoration: skipped ? TextDecoration.lineThrough : null,
                  ),
                ),
        ),
        if (step.labDueOn != null)
          Padding(
            padding: const EdgeInsetsDirectional.only(end: AppSizes.s8),
            child: AppStatusChip(
              label: PlansStrings.labDue.tr(
                args: <String>[AppFormat.dayMonth(step.labDueOn!, context.locale.languageCode)],
              ),
              tone: AppTone.warning,
            ),
          ),
        AppMoney(Money(step.priceMinor, currency)),
        if (canTick && step.status != StepStatus.skipped)
          AppButton(
            key: ValueKey<String>('plan_lab_${step.id}'),
            label: PlansStrings.lab.tr(),
            variant: AppButtonVariant.ghost,
            onPressed: () => unawaited(
              showAppDialog<void>(
                context,
                builder: (_) => BlocProvider<TreatmentPlansCubit>.value(
                  value: cubit,
                  child: _LabDialog(step: step),
                ),
              ),
            ),
          ),
        if (canTick && step.status == StepStatus.planned)
          AppButton(
            key: ValueKey<String>('plan_skip_${step.id}'),
            label: PlansStrings.stepSkip.tr(),
            variant: AppButtonVariant.ghost,
            onPressed: () => unawaited(_act(context, cubit.setStep(step, StepStatus.skipped))),
          ),
      ],
    );
  }
}

class _NewPlanDialog extends StatefulWidget {
  const _NewPlanDialog({required this.doctors});

  final List<PlanDoctor> doctors;

  @override
  State<_NewPlanDialog> createState() => _NewPlanDialogState();
}

class _NewPlanDialogState extends State<_NewPlanDialog> {
  final TextEditingController _title = TextEditingController();
  PlanDoctor? _doctor;
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty) {
      return;
    }
    setState(() => _saving = true);
    final Failure? f = await context.read<TreatmentPlansCubit>().createPlan(
      title: _title.text,
      doctorId: _doctor?.id,
    );
    if (!mounted) {
      return;
    }
    setState(() => _saving = false);
    _report(context, f);
    if (f == null) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      title: PlansStrings.newPlan.tr(),
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s16,
        children: <Widget>[
          AppTextField(
            key: const ValueKey<String>('plan_title'),
            controller: _title,
            label: PlansStrings.planTitle.tr(),
            hint: PlansStrings.planTitleHint.tr(),
            maxLength: 120,
            autofocus: true,
            onChanged: (_) => setState(() {}),
          ),
          if (widget.doctors.isNotEmpty)
            AppSelect<PlanDoctor>(
              key: const ValueKey<String>('plan_doctor'),
              items: widget.doctors,
              labelOf: (PlanDoctor d) => d.name,
              value: _doctor,
              label: PlansStrings.doctor.tr(),
              placeholder: PlansStrings.doctor.tr(),
              onChanged: (PlanDoctor d) => setState(() => _doctor = d),
            ),
        ],
      ),
      actions: <Widget>[
        AppButton(
          label: CommonStrings.cancel.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: () => Navigator.of(context).pop(),
        ),
        AppButton(
          key: const ValueKey<String>('plan_save'),
          label: CommonStrings.save.tr(),
          isLoading: _saving,
          onPressed: _title.text.trim().isEmpty ? null : () => unawaited(_save()),
        ),
      ],
    );
  }
}

class _AddStepDialog extends StatefulWidget {
  const _AddStepDialog({
    required this.planId,
    required this.services,
    required this.currency,
    required this.stage,
  });

  final String planId;
  final List<PlanService> services;
  final CurrencyCode currency;
  final int stage;

  @override
  State<_AddStepDialog> createState() => _AddStepDialogState();
}

class _AddStepDialogState extends State<_AddStepDialog> {
  PlanService? _service;
  final TextEditingController _words = TextEditingController();
  Set<int> _teeth = <int>{};
  late int _stage = widget.stage;
  int _price = 0;
  bool _saving = false;

  @override
  void dispose() {
    _words.dispose();
    super.dispose();
  }

  bool get _ok => _service != null || _words.text.trim().isNotEmpty;

  Future<void> _save() async {
    if (!_ok) {
      return;
    }
    setState(() => _saving = true);
    final Failure? f = await context.read<TreatmentPlansCubit>().addStep(
      planId: widget.planId,
      stage: _stage,
      // The price is per tooth when teeth are chosen.
      priceMinor: _price * (_teeth.isEmpty ? 1 : _teeth.length),
      qty: _teeth.isEmpty ? 1 : _teeth.length,
      itemId: _service?.id,
      label: _service == null ? _words.text : null,
      site: _teeth.isEmpty ? null : ToothNumbers.format(_teeth),
    );
    if (!mounted) {
      return;
    }
    setState(() => _saving = false);
    _report(context, f);
    if (f == null) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      title: PlansStrings.addStep.tr(),
      body: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSizes.s16,
          children: <Widget>[
            if (widget.services.isNotEmpty)
              AppSelect<PlanService>(
                key: const ValueKey<String>('step_service'),
                items: widget.services,
                labelOf: (PlanService s) => s.name,
                value: _service,
                label: PlansStrings.service.tr(),
                placeholder: PlansStrings.service.tr(),
                onChanged: (PlanService s) => setState(() {
                  _service = s;
                  _price = s.priceMinor;
                }),
              ),
            if (_service == null)
              AppTextField(
                key: const ValueKey<String>('step_words'),
                controller: _words,
                label: PlansStrings.orWords.tr(),
                maxLength: 120,
                onChanged: (_) => setState(() {}),
              ),
            Text(PlansStrings.teeth.tr(), style: context.type.bodyStrong),
            AppToothChart(selected: _teeth, onChanged: (Set<int> t) => setState(() => _teeth = t)),
            AppSelect<int>(
              key: const ValueKey<String>('step_stage'),
              items: <int>[for (int i = 1; i <= 12; i++) i],
              labelOf: (int i) => PlansStrings.visitNo.tr(args: <String>['$i']),
              value: _stage,
              label: PlansStrings.visitLabel.tr(),
              placeholder: PlansStrings.visitLabel.tr(),
              onChanged: (int i) => setState(() => _stage = i),
            ),
            AppMoneyField(
              key: ValueKey<String>('step_price_${_service?.id}'),
              currency: widget.currency,
              initial: Money(_price, widget.currency),
              label: PlansStrings.price.tr(),
              onChanged: (Money? m) => _price = m?.minor ?? 0,
            ),
          ],
        ),
      ),
      actions: <Widget>[
        AppButton(
          label: CommonStrings.cancel.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: () => Navigator.of(context).pop(),
        ),
        AppButton(
          key: const ValueKey<String>('step_save'),
          label: CommonStrings.save.tr(),
          isLoading: _saving,
          disabledReason: _ok ? null : PlansStrings.needWhat.tr(),
          onPressed: _ok ? () => unawaited(_save()) : null,
        ),
      ],
    );
  }
}

class _DeclineDialog extends StatefulWidget {
  const _DeclineDialog({required this.planId});

  final String planId;

  @override
  State<_DeclineDialog> createState() => _DeclineDialogState();
}

class _DeclineDialogState extends State<_DeclineDialog> {
  JourneyLostReason? _reason;
  final TextEditingController _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final JourneyLostReason? r = _reason;
    if (r == null) {
      return;
    }
    final Failure? f = await context.read<TreatmentPlansCubit>().decline(
      widget.planId,
      reason: r.value,
      note: _note.text,
    );
    if (!mounted) {
      return;
    }
    _report(context, f);
    if (f == null) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    // A plan's decline reasons are the journeys' list without "wrong number".
    final List<JourneyLostReason> reasons = JourneyLostReason.values
        .where((JourneyLostReason r) => r != JourneyLostReason.wrongNumber)
        .toList();
    return AppDialog(
      title: PlansStrings.declineTitle.tr(),
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s16,
        children: <Widget>[
          AppSelect<JourneyLostReason>(
            key: const ValueKey<String>('plan_decline_reason'),
            items: reasons,
            labelOf: (JourneyLostReason r) => lostReasonLabel(r).tr(),
            value: _reason,
            label: GrowthStrings.lostReasonLabel.tr(),
            placeholder: GrowthStrings.lostReasonLabel.tr(),
            onChanged: (JourneyLostReason r) => setState(() => _reason = r),
          ),
          AppTextField(controller: _note, label: GrowthStrings.lostNoteLabel.tr(), maxLength: 300),
        ],
      ),
      actions: <Widget>[
        AppButton(
          label: CommonStrings.cancel.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: () => Navigator.of(context).pop(),
        ),
        AppButton(
          key: const ValueKey<String>('plan_decline_save'),
          label: CommonStrings.save.tr(),
          disabledReason: _reason == null ? GrowthStrings.lostNeedReason.tr() : null,
          onPressed: _reason == null ? null : () => unawaited(_save()),
        ),
      ],
    );
  }
}

/// specs/031 F-08: the lab case of one step: which lab, sent, due back, back, try-in. The lab's bill is recorded
/// on the lab's account (Expenses > Vendors), which this links to on PCs that hold it.
class _LabDialog extends StatefulWidget {
  const _LabDialog({required this.step});

  final PlanStep step;

  @override
  State<_LabDialog> createState() => _LabDialogState();
}

class _LabDialogState extends State<_LabDialog> {
  late final TextEditingController _name = TextEditingController(text: widget.step.labName ?? '');
  late final TextEditingController _sentText = TextEditingController(
    text: _fmt(widget.step.labSentOn),
  );
  late final TextEditingController _dueText = TextEditingController(
    text: _fmt(widget.step.labDueOn),
  );
  late final TextEditingController _backText = TextEditingController(
    text: _fmt(widget.step.labReceivedOn),
  );
  late final TextEditingController _tryText = TextEditingController(
    text: _fmt(widget.step.labTryInOn),
  );
  late DateTime? _sent = widget.step.labSentOn;
  late DateTime? _due = widget.step.labDueOn;
  late DateTime? _back = widget.step.labReceivedOn;
  late DateTime? _try = widget.step.labTryInOn;
  List<({String id, String name})> _labs = const <({String id, String name})>[];
  bool _saving = false;

  static String _fmt(DateTime? d) => d == null ? '' : DateInput.format(d);

  @override
  void initState() {
    super.initState();
    unawaited(
      context.read<TreatmentPlansCubit>().labs().then((List<({String id, String name})> l) {
        if (mounted) {
          setState(() => _labs = l);
        }
      }),
    );
  }

  @override
  void dispose() {
    for (final TextEditingController c in <TextEditingController>[
      _name,
      _sentText,
      _dueText,
      _backText,
      _tryText,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _orderOk => _sent == null || _back == null || !_back!.isBefore(_sent!);

  ({String id, String name})? get _vendor {
    final String n = _name.text.trim();
    for (final ({String id, String name}) l in _labs) {
      if (l.name.trim() == n) {
        return l;
      }
    }
    return null;
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final Failure? f = await context.read<TreatmentPlansCubit>().setLab(
      widget.step,
      labName: _name.text,
      sent: _sent,
      due: _due,
      received: _back,
      tryIn: _try,
    );
    if (!mounted) {
      return;
    }
    setState(() => _saving = false);
    if (f != null) {
      _report(context, f);
      return;
    }
    AppToast.show(context, message: PlansStrings.labSaved.tr(), tone: AppTone.success);
    Navigator.of(context).pop();
  }

  Widget _date(String key, String label, TextEditingController c, ValueChanged<DateTime?> set) =>
      AppDateField(
        key: ValueKey<String>(key),
        controller: c,
        label: label,
        onDateParsed: (DateTime? d) => setState(() => set(d)),
      );

  @override
  Widget build(BuildContext context) {
    final ({String id, String name})? vendor = _vendor;
    return AppDialog(
      title: PlansStrings.labTitle.tr(args: <String>[widget.step.name]),
      body: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSizes.s16,
          children: <Widget>[
            if (_labs.isNotEmpty)
              AppSelect<({String id, String name})>(
                key: const ValueKey<String>('lab_pick'),
                items: _labs,
                labelOf: (({String id, String name}) l) => l.name,
                value: vendor,
                label: PlansStrings.labPick.tr(),
                placeholder: PlansStrings.labPick.tr(),
                onChanged: (({String id, String name}) l) => setState(() => _name.text = l.name),
              ),
            AppTextField(
              key: const ValueKey<String>('lab_name'),
              controller: _name,
              label: PlansStrings.labName.tr(),
              maxLength: 80,
              onChanged: (_) => setState(() {}),
            ),
            _date('lab_sent', PlansStrings.labSent.tr(), _sentText, (DateTime? d) => _sent = d),
            _date('lab_due', PlansStrings.labDueBack.tr(), _dueText, (DateTime? d) => _due = d),
            _date('lab_back', PlansStrings.labReceived.tr(), _backText, (DateTime? d) => _back = d),
            _date('lab_try', PlansStrings.labTryIn.tr(), _tryText, (DateTime? d) => _try = d),
            if (vendor != null)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: AppButton(
                  key: const ValueKey<String>('lab_account'),
                  label: PlansStrings.labOpenAccount.tr(),
                  variant: AppButtonVariant.ghost,
                  onPressed: () {
                    Navigator.of(context).pop();
                    context.go(AppRoutes.vendorOf(vendor.id));
                  },
                ),
              ),
          ],
        ),
      ),
      actions: <Widget>[
        AppButton(
          label: CommonStrings.cancel.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: () => Navigator.of(context).pop(),
        ),
        AppButton(
          key: const ValueKey<String>('lab_save'),
          label: CommonStrings.save.tr(),
          isLoading: _saving,
          disabledReason: _orderOk ? null : PlansStrings.labDateOrder.tr(),
          onPressed: _orderOk ? () => unawaited(_save()) : null,
        ),
      ],
    );
  }
}
