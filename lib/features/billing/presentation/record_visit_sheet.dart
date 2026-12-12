import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/approvals/domain/entities/approval.dart';
import 'package:synapse/core/region/visit_settings.dart';
import 'package:synapse/core/strings/approval_strings.dart';
import 'package:synapse/core/strings/billing_strings.dart';
import 'package:synapse/core/strings/booking_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/plans_strings.dart';
import 'package:synapse/core/strings/visit_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/money_format.dart';
import 'package:synapse/core/widgets/app_alert_strip.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_money.dart';
import 'package:synapse/core/widgets/app_money_field.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/core/widgets/app_tooth_chart.dart';
import 'package:synapse/features/billing/domain/entities/billing_entities.dart';
import 'package:synapse/features/billing/domain/params/billing_params.dart';
import 'package:synapse/features/billing/domain/rules/discount_math.dart';
import 'package:synapse/features/billing/presentation/manager/record_visit_cubit.dart';
import 'package:synapse/features/billing/presentation/method_label.dart';
import 'package:synapse/features/billing/presentation/widgets/assistant_field.dart';
import 'package:synapse/features/billing/presentation/widgets/discount_dialog.dart';
import 'package:synapse/features/billing/presentation/widgets/failure_line.dart';
import 'package:synapse/features/billing/presentation/widgets/save_reason.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/booking/domain/rules/follow_up_policy.dart';
import 'package:synapse/features/booking/presentation/widgets/visit_advice_card.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';
import 'package:synapse/features/sync_issues/presentation/record_not_saved.dart';
import 'package:synapse/features/treatment_plans/data/plan_visit_ticks.dart';

/// Opens the record-and-collect sheet. Returns what was saved, or null when closed.
Future<RecordVisitResult?> showRecordVisitSheet(
  BuildContext context, {
  required RecordVisitCubit Function() createCubit,
}) {
  return showAppSideSheet<RecordVisitResult>(
    context,
    width: 960,
    builder: (_) => OpenDayAction.provide(
      context,
      BlocProvider<RecordVisitCubit>(create: (_) => createCubit(), child: const RecordVisitSheet()),
    ),
  );
}

/// Services on the start side, the bill on the end side, the money below (specs/005 ui-contract
/// "Record visit and collect"). Enter saves and prints; Esc closes.
class RecordVisitSheet extends StatelessWidget {
  const RecordVisitSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final RecordVisitCubit cubit = context.read<RecordVisitCubit>();
    return BlocConsumer<RecordVisitCubit, RecordVisitState>(
      listenWhen: (RecordVisitState a, RecordVisitState b) =>
          a.result != b.result && b.result != null,
      listener: (BuildContext context, RecordVisitState s) => Navigator.of(context).pop(s.result),
      builder: (BuildContext context, RecordVisitState s) {
        final CurrencyCode cur = CurrencyCode.of(cubit.args.currency);
        return AppSideSheet(
          title: '${BillingStrings.recordTitle.tr()} · ${cubit.args.patientName}',
          closeTooltip: BillingStrings.closeSheet.tr(),
          onCloseRequested: () => Navigator.of(context).pop(),
          footer: _Footer(cur: cur),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              RecordNotSaved(
                recordIds: <String>{
                  cubit.invoiceId,
                  if (cubit.args.appointmentId != null) cubit.args.appointmentId!,
                },
              ),
              _MoneyStrips(cur: cur),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(child: _ServicesPane(cur: cur)),
                  const SizedBox(width: AppSizes.s24),
                  Expanded(child: _BillPane(cur: cur)),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

/// «كشف جديد» or «متابعة».
String _kindWord(AppointmentKind k) =>
    k == AppointmentKind.followUp ? BookingStrings.kindFollowUp : BookingStrings.kindNew;

class _ServicesPane extends StatelessWidget {
  const _ServicesPane({required this.cur});

  final CurrencyCode cur;

  @override
  Widget build(BuildContext context) {
    final RecordVisitCubit cubit = context.read<RecordVisitCubit>();
    final AppColors c = context.colors;
    return BlocBuilder<RecordVisitCubit, RecordVisitState>(
      builder: (BuildContext context, RecordVisitState s) {
        final List<ServiceEntity> shown = cubit.filtered;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            // Review A item 17: new visit or follow-up for the visit day, with the last visit's date.
            if (s.advice != null) ...<Widget>[
              VisitAdviceCard(
                advice: s.advice!,
                doctorName: s.doctorName,
                today: cubit.today?.call(),
                chosen: s.advice!.kind,
                keyPrefix: 'record',
              ),
              if (s.advice!.kind != cubit.bookedKind)
                Padding(
                  padding: const EdgeInsetsDirectional.only(top: AppSizes.s8),
                  child: AppStatusChip(
                    key: const ValueKey<String>('record_kind_differs'),
                    label: BillingStrings.kindDiffers.tr(
                      args: <String>[
                        _kindWord(cubit.bookedKind).tr(),
                        _kindWord(s.advice!.kind).tr(),
                      ],
                    ),
                    tone: AppTone.warning,
                  ),
                ),
              const SizedBox(height: AppSizes.s16),
            ],
            if (cubit.clinical && s.rules.visit.diagnosis != DiagnosisRule.off) ...<Widget>[
              const _DiagnosisBlock(),
              const SizedBox(height: AppSizes.s24),
            ],
            if (cubit.clinical && cubit.loadPlanSteps != null) const _PlanSteps(),
            Text(BillingStrings.servicesTitle.tr(), style: context.type.subtitle),
            const SizedBox(height: AppSizes.s8),
            AppTextField(
              key: const ValueKey<String>('record_search'),
              autofocus: !cubit.clinical || s.rules.visit.diagnosis == DiagnosisRule.off,
              placeholder: BillingStrings.searchServices.tr(),
              help: BillingStrings.servicesSearchHelp.tr(),
              prefixIcon: AppIcons.search,
              onChanged: cubit.search,
            ),
            const SizedBox(height: AppSizes.s12),
            if (s.servicesLoaded && shown.isEmpty)
              Text(
                BillingStrings.noServicesYet.tr(),
                style: context.type.body.copyWith(color: c.textMuted),
              )
            else ...<Widget>[
              for (final ServiceEntity svc in shown)
                Padding(
                  padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s8),
                  child: AppCheckbox(
                    key: ValueKey<String>('svc_${svc.id}'),
                    value: cubit.isPicked(svc.id),
                    label: svc.name,
                    onChanged: (bool _) => cubit.toggle(svc),
                  ),
                ),
            ],
          ],
        );
      },
    );
  }
}

/// specs/031 F-07: the steps left on the person's accepted treatment plans; a tap adds the service with its teeth.
class _PlanSteps extends StatefulWidget {
  const _PlanSteps();

  @override
  State<_PlanSteps> createState() => _PlanStepsState();
}

class _PlanStepsState extends State<_PlanSteps> {
  Future<List<OpenPlanStep>>? _steps;

  @override
  void initState() {
    super.initState();
    final RecordVisitCubit cubit = context.read<RecordVisitCubit>();
    _steps = cubit.loadPlanSteps?.call(cubit.args.contactId);
  }

  Future<void> _use(OpenPlanStep step) async {
    final bool ok = await context.read<RecordVisitCubit>().useStep(step);
    if (!ok && mounted) {
      AppToast.show(
        context,
        message: PlansStrings.stepNotOffered.tr(args: <String>[step.name]),
        tone: AppTone.warning,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<OpenPlanStep>>(
      future: _steps,
      builder: (BuildContext context, AsyncSnapshot<List<OpenPlanStep>> snap) {
        final List<OpenPlanStep> steps = snap.data ?? const <OpenPlanStep>[];
        if (steps.isEmpty) {
          return const SizedBox.shrink();
        }
        return Padding(
          padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSizes.s8,
            children: <Widget>[
              Text(PlansStrings.fromPlan.tr(), style: context.type.subtitle),
              Text(
                PlansStrings.fromPlanHelp.tr(),
                style: context.type.caption.copyWith(color: context.colors.textMuted),
              ),
              Wrap(
                spacing: AppSizes.s8,
                runSpacing: AppSizes.s8,
                children: <Widget>[
                  for (final OpenPlanStep st in steps)
                    AppChip(
                      key: ValueKey<String>('plan_step_${st.id}'),
                      label: <String>[st.name, if (st.site != null) st.site!].join(' · '),
                      onPressed: () => unawaited(_use(st)),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Where on the body the service was done: free words, or teeth picked on the chart (FDI, `16,26`).
class _SiteField extends StatefulWidget {
  const _SiteField({
    required this.serviceName,
    required this.value,
    required this.onChanged,
    this.showChart = true,
    super.key,
  });

  final String serviceName;
  final String value;
  final ValueChanged<String> onChanged;

  /// The tooth chart button: only for dental work (specs/031 W-11).
  final bool showChart;

  @override
  State<_SiteField> createState() => _SiteFieldState();
}

class _SiteFieldState extends State<_SiteField> {
  late final TextEditingController _text = TextEditingController(text: widget.value);

  @override
  void didUpdateWidget(_SiteField old) {
    super.didUpdateWidget(old);
    // A plan step or the chart changed the line: show it (typing keeps its own text).
    if (widget.value != _text.text && widget.value != old.value) {
      _text.text = widget.value;
    }
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _chart() async {
    Set<int> teeth = ToothNumbers.parse(_text.text);
    final bool? ok = await showAppDialog<bool>(
      context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, StateSetter set) => AppDialog(
          title: PlansStrings.teethFor.tr(args: <String>[widget.serviceName]),
          body: AppToothChart(selected: teeth, onChanged: (Set<int> t) => set(() => teeth = t)),
          actions: <Widget>[
            AppButton(
              label: CommonStrings.cancel.tr(),
              variant: AppButtonVariant.ghost,
              onPressed: () => Navigator.of(ctx).pop(false),
            ),
            AppButton(
              key: const ValueKey<String>('teeth_ok'),
              label: CommonStrings.save.tr(),
              onPressed: () => Navigator.of(ctx).pop(true),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) {
      return;
    }
    final String v = ToothNumbers.format(teeth);
    _text.text = v;
    widget.onChanged(v);
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      spacing: AppSizes.s8,
      children: <Widget>[
        Expanded(
          child: AppTextField(
            controller: _text,
            label: VisitStrings.siteLabel.tr(),
            help: VisitStrings.siteHelp.tr(),
            placeholder: VisitStrings.siteHint.tr(),
            maxLength: 40,
            onChanged: widget.onChanged,
          ),
        ),
        if (widget.showChart)
          Padding(
            padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s24),
            child: AppButton(
              label: PlansStrings.chooseTeeth.tr(),
              variant: AppButtonVariant.secondary,
              onPressed: () => unawaited(_chart()),
            ),
          ),
      ],
    );
  }
}

class _BillPane extends StatelessWidget {
  const _BillPane({required this.cur});

  final CurrencyCode cur;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    // Without billing.issue (a doctor or room assistant by default) the services are recorded with no
    // prices, discounts or total: reception issues the invoice.
    final bool issues = context.read<RecordVisitCubit>().issues;
    return BlocBuilder<RecordVisitCubit, RecordVisitState>(
      builder: (BuildContext context, RecordVisitState s) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              (issues ? BillingStrings.billTitle : BillingStrings.doneServices).tr(),
              style: context.type.subtitle,
            ),
            const SizedBox(height: AppSizes.s12),
            for (final AlreadyBilled b in s.billed)
              _BilledRow(key: ValueKey<String>('billed_${b.line.id}'), billed: b, cur: cur),
            if (s.freeFollowUp && s.billed.isEmpty)
              _ReadOnlyRow(
                key: const ValueKey<String>('entry_free'),
                label: BillingStrings.entryFreeFollowUp.tr(),
                trailing: AppMoney(Money(0, cur)),
              ),
            if (s.billed.isNotEmpty || s.freeFollowUp)
              Padding(
                padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s12),
                child: Text(
                  BillingStrings.entryNothingElse.tr(),
                  key: const ValueKey<String>('entry_hint'),
                  style: context.type.caption.copyWith(color: c.textSecondary),
                ),
              ),
            if (s.picked.isEmpty && s.billed.isEmpty && !s.freeFollowUp)
              Text(
                (context.read<RecordVisitCubit>().isFollowUpVisit
                        ? VisitStrings.fuIsFollowUp
                        : BillingStrings.emptyBill)
                    .tr(),
                style: context.type.body.copyWith(color: c.textMuted),
              )
            else
              for (final LineDraft l in s.picked)
                _LineRow(key: ValueKey<String>('line_${l.service.id}'), line: l, cur: cur),
            const SizedBox(height: AppSizes.s12),
            Divider(color: c.border),
            if (!issues)
              Text(
                BillingStrings.noInvoiceHere.tr(),
                key: const ValueKey<String>('no_invoice_hint'),
                style: context.type.caption.copyWith(color: c.textSecondary),
              ),
            if (issues && s.picked.isNotEmpty)
              Row(
                children: <Widget>[
                  Expanded(
                    child: AppButton(
                      key: const ValueKey<String>('invoice_discount'),
                      label: s.invoiceDiscount == null
                          ? BillingStrings.invoiceDiscount.tr()
                          : '${BillingStrings.invoiceDiscount.tr()}: ${_discountText(s.invoiceDiscount!, cur)}',
                      variant: AppButtonVariant.ghost,
                      onPressed: () => _askInvoiceDiscount(context),
                    ),
                  ),
                  if (s.discountMinor > 0)
                    Text(
                      BillingStrings.discountedBy.tr(args: <String>[_fmt(s.discountMinor, cur)]),
                      style: context.type.caption.copyWith(color: c.textMuted),
                    ),
                ],
              ),
            if (issues && s.overLimit && s.approvalId != null)
              AppStatusChip(
                key: const ValueKey<String>('discount_approved'),
                label: ApprovalStrings.approvalsStatusApproved.tr(),
                tone: AppTone.success,
              )
            else if (issues && s.overLimit) ...<Widget>[
              Text(
                BillingStrings.aboveLimit.tr(args: <String>['${s.maxDiscountPct}']),
                style: context.type.body.copyWith(color: c.danger),
              ),
              if (context.read<RecordVisitCubit>().approvals != null)
                AppButton(
                  key: const ValueKey<String>('ask_discount_approval'),
                  label: ApprovalStrings.approvalsAsk.tr(),
                  variant: AppButtonVariant.secondary,
                  onPressed: () => _askApproval(context),
                ),
            ],
            // With only what was billed before (or a free follow-up) there is no new total to show.
            if (issues && (s.picked.isNotEmpty || (s.billed.isEmpty && !s.freeFollowUp)))
              Row(
                children: <Widget>[
                  Expanded(child: Text(BillingStrings.total.tr(), style: context.type.subtitle)),
                  AppMoney(
                    Money(s.subtotalMinor, cur),
                    style: context.type.numeric(context.type.title),
                  ),
                ],
              ),
            const SizedBox(height: AppSizes.s24),
            const _FollowUpBlock(),
          ],
        );
      },
    );
  }
}

/// Block 1: diagnosis chips (the doctor's specialty first), search, add, and the doctor's words.
class _DiagnosisBlock extends StatefulWidget {
  const _DiagnosisBlock();

  @override
  State<_DiagnosisBlock> createState() => _DiagnosisBlockState();
}

class _DiagnosisBlockState extends State<_DiagnosisBlock> {
  final TextEditingController _search = TextEditingController();
  final TextEditingController _notes = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _add(RecordVisitCubit cubit) async {
    await cubit.addTypedDiagnosis();
    if (mounted) {
      _search.clear();
      if (_notes.text != cubit.state.notes) {
        _notes.text = cubit.state.notes;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final RecordVisitCubit cubit = context.read<RecordVisitCubit>();
    final AppColors c = context.colors;
    return BlocBuilder<RecordVisitCubit, RecordVisitState>(
      builder: (BuildContext context, RecordVisitState s) {
        final bool required = s.rules.visit.diagnosis == DiagnosisRule.required;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSizes.s8,
          children: <Widget>[
            Text(VisitStrings.diagnosesTitle.tr(), style: context.type.subtitle),
            AppTextField(
              key: const ValueKey<String>('dx_search'),
              controller: _search,
              autofocus: true,
              placeholder: VisitStrings.dxSearch.tr(),
              help: VisitStrings.dxSearchHelp.tr(),
              prefixIcon: AppIcons.search,
              onChanged: cubit.searchDiagnoses,
              onSubmitted: (_) {
                if (cubit.canAddTyped) {
                  unawaited(_add(cubit));
                }
              },
            ),
            Wrap(
              spacing: AppSizes.s8,
              runSpacing: AppSizes.s8,
              children: <Widget>[
                for (final DiagnosisOption d in cubit.shownDiagnoses)
                  AppChip(
                    key: ValueKey<String>('dx_${d.id}'),
                    label: d.name,
                    selected: s.pickedDiagnoses.contains(d.id),
                    onPressed: () => cubit.toggleDiagnosis(d.id),
                  ),
                if (cubit.canAddTyped)
                  AppChip(
                    key: const ValueKey<String>('dx_add'),
                    label: VisitStrings.dxAdd.tr(args: <String>[s.dxQuery.trim()]),
                    icon: AppIcons.add,
                    onPressed: () => unawaited(_add(cubit)),
                  ),
                if (s.dxQuery.trim().isEmpty && cubit.hasOtherDiagnoses)
                  AppChip(
                    key: const ValueKey<String>('dx_all'),
                    label: VisitStrings.dxAll.tr(),
                    selected: s.dxAll,
                    onPressed: () => cubit.showAllDiagnoses(!s.dxAll),
                  ),
              ],
            ),
            AppTextField(
              key: const ValueKey<String>('dx_notes'),
              controller: _notes,
              kind: AppTextFieldKind.multiline,
              label: VisitStrings.dxNotes.tr(),
              help: VisitStrings.dxNotesHelp.tr(),
              placeholder: VisitStrings.dxNotesHint.tr(),
              maxLength: 500,
              onChanged: cubit.setNotes,
            ),
            if (s.diagnosisMissing)
              Text(
                (required ? VisitStrings.dxRequired : VisitStrings.dxAskWarn).tr(),
                key: const ValueKey<String>('dx_missing'),
                style: context.type.caption.copyWith(color: required ? c.danger : c.warning),
              ),
          ],
        );
      },
    );
  }
}

/// Block 4: the follow-up this visit gives, and booking the next visit.
class _FollowUpBlock extends StatelessWidget {
  const _FollowUpBlock();

  @override
  Widget build(BuildContext context) {
    final RecordVisitCubit cubit = context.read<RecordVisitCubit>();
    final AppColors c = context.colors;
    final CheckoutFollowUp? co = cubit.args.checkout;
    return BlocBuilder<RecordVisitCubit, RecordVisitState>(
      builder: (BuildContext context, RecordVisitState s) {
        final bool asks = cubit.asksFollowUp;
        final bool auto = co != null && co.asks && co.policy.mode == FollowUpMode.auto;
        final bool next = s.rules.visit.askNextAppointment && co != null;
        if (!asks && !auto && !next) {
          return const SizedBox.shrink();
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSizes.s8,
          children: <Widget>[
            Text(VisitStrings.fuTitle.tr(), style: context.type.subtitle),
            if (auto)
              Text(
                switch (co.policy.fee) {
                  FollowUpFee.free => VisitStrings.fuAutoFree,
                  FollowUpFee.paid => BillingStrings.fuAutoReduced,
                  FollowUpFee.full => BillingStrings.fuAutoFull,
                }.counted(co.policy.days),
                key: const ValueKey<String>('fu_auto'),
                style: context.type.body.copyWith(color: c.textSecondary),
              ),
            if (asks)
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                spacing: AppSizes.s12,
                children: <Widget>[
                  Flexible(
                    child: AppSegmented<FollowUpChoice>(
                      key: const ValueKey<String>('fu_choice'),
                      label: VisitStrings.fuQuestion.tr(),
                      value: s.followUp,
                      onChanged: cubit.setFollowUp,
                      segments: <AppSegment<FollowUpChoice>>[
                        AppSegment<FollowUpChoice>(
                          value: FollowUpChoice.none,
                          label: VisitStrings.fuNo.tr(),
                        ),
                        AppSegment<FollowUpChoice>(
                          value: FollowUpChoice.free,
                          label: VisitStrings.fuFree.tr(),
                        ),
                        AppSegment<FollowUpChoice>(
                          value: FollowUpChoice.paid,
                          label: BillingStrings.fuReduced.tr(),
                        ),
                        AppSegment<FollowUpChoice>(
                          value: FollowUpChoice.full,
                          label: BillingStrings.fuFull.tr(),
                        ),
                      ],
                    ),
                  ),
                  if (s.followUp != FollowUpChoice.none)
                    SizedBox(
                      width: 120,
                      child: _DaysField(initial: s.followUpDays, onChanged: cubit.setFollowUpDays),
                    ),
                ],
              ),
            if (next)
              AppCheckbox(
                key: const ValueKey<String>('book_next'),
                value: s.bookNext,
                label: VisitStrings.bookNext.tr(),
                onChanged: cubit.setBookNext,
              ),
          ],
        );
      },
    );
  }
}

class _DaysField extends StatefulWidget {
  const _DaysField({required this.initial, required this.onChanged});

  final int initial;
  final ValueChanged<int> onChanged;

  @override
  State<_DaysField> createState() => _DaysFieldState();
}

class _DaysFieldState extends State<_DaysField> {
  late final TextEditingController _c = TextEditingController(text: '${widget.initial}');

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppTextField(
    key: const ValueKey<String>('fu_days'),
    controller: _c,
    kind: AppTextFieldKind.number,
    label: VisitStrings.fuWithin.tr(),
    help: VisitStrings.fuWithinHelp.tr(),
    maxLength: 3,
    onChanged: (String v) {
      final int? n = int.tryParse(v.trim());
      if (n != null) {
        widget.onChanged(n);
      }
    },
  );
}

class _LineRow extends StatelessWidget {
  const _LineRow({required this.line, required this.cur, super.key});

  final LineDraft line;
  final CurrencyCode cur;

  @override
  Widget build(BuildContext context) {
    final RecordVisitCubit cubit = context.read<RecordVisitCubit>();
    final AppColors c = context.colors;
    final String id = line.service.id;
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(child: Text(line.service.name, style: context.type.body)),
              AppIconButton(
                icon: AppIcons.minus,
                tooltip: BillingStrings.colQty.tr(),
                onPressed: line.qty > 1 ? () => cubit.setQty(id, line.qty - 1) : null,
              ),
              Text(line.qty.toString(), style: context.type.numeric(context.type.body)),
              AppIconButton(
                icon: AppIcons.add,
                tooltip: BillingStrings.colQty.tr(),
                onPressed: () => cubit.setQty(id, line.qty + 1),
              ),
            ],
          ),
          if (cubit.issues) ...<Widget>[
            const SizedBox(height: AppSizes.s4),
            Row(
              children: <Widget>[
                SizedBox(
                  width: 160,
                  child: AppMoneyField(
                    key: ValueKey<String>('price_$id'),
                    currency: cur,
                    label: BillingStrings.colPrice.tr(),
                    initial: line.unitMinor == null ? null : Money(line.unitMinor!, cur),
                    enabled: cubit.canChangePrice(line),
                    onChanged: (Money? m) => cubit.setUnitPrice(id, m?.minor),
                  ),
                ),
                const Spacer(),
                AppMoney(Money(line.baseMinor, cur)),
              ],
            ),
          ],
          const SizedBox(height: AppSizes.s4),
          _SiteField(
            key: ValueKey<String>('site_$id'),
            serviceName: line.service.name,
            value: line.site,
            onChanged: (String v) => cubit.setSite(id, v),
            showChart: cubit.state.dental?.covers(line.service.departmentId) ?? true,
          ),
          if (cubit.watchDoctors != null)
            AssistantField(
              key: ValueKey<String>('assistant_$id'),
              watch: cubit.watchDoctors!,
              exceptId: cubit.args.doctorId,
              value: line.assistantId,
              onChanged: (String? d) => cubit.setAssistant(id, d),
            ),
          if (cubit.issues) ...<Widget>[
            const SizedBox(height: AppSizes.s4),
            Wrap(
              spacing: AppSizes.s8,
              runSpacing: AppSizes.s4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                if (line.needsPrice)
                  AppStatusChip(label: BillingStrings.typePrice.tr(), tone: AppTone.warning)
                else if (line.listMinor == null && line.unitMinor != null)
                  AppStatusChip(label: BillingStrings.typedBadge.tr(), tone: AppTone.info)
                else if (line.listMinor != null && line.unitMinor != line.listMinor)
                  AppStatusChip(
                    label:
                        '${BillingStrings.editedBadge.tr()} · ${BillingStrings.listPriceHint.tr(args: <String>[_fmt(line.listMinor!, cur)])}',
                    tone: AppTone.info,
                  ),
                AppButton(
                  key: ValueKey<String>('discount_$id'),
                  label: line.discount == null
                      ? BillingStrings.discountButton.tr()
                      : BillingStrings.discountedBy.tr(
                          args: <String>[_discountText(line.discount!, cur)],
                        ),
                  variant: AppButtonVariant.ghost,
                  onPressed: () => _askLineDiscount(context, line),
                ),
              ],
            ),
          ],
          Divider(color: c.border),
        ],
      ),
    );
  }
}

String _discountText(DiscountSpec d, CurrencyCode cur) => d.percentBp != null
    ? '${d.percentBp! / 100}%'
    : MoneyFormat.amount(Money(d.amountMinor ?? 0, cur));

Future<void> _askLineDiscount(BuildContext context, LineDraft line) async {
  final RecordVisitCubit cubit = context.read<RecordVisitCubit>();
  final DiscountEntry? e = await showDiscountDialog(
    context,
    title: '${BillingStrings.discountTitle.tr()} · ${line.service.name}',
    currency: cubit.args.currency,
    reasons: cubit.state.rules.discountReasons,
    limitPct: cubit.state.maxDiscountPct,
    initial: line.discount,
    initialReasonCode: line.discountReasonCode,
  );
  if (e != null) {
    cubit.setLineDiscount(
      line.service.id,
      e.spec,
      reasonCode: e.reasonCode,
      reasonText: e.reasonText,
    );
  }
}

Future<void> _askInvoiceDiscount(BuildContext context) async {
  final RecordVisitCubit cubit = context.read<RecordVisitCubit>();
  final RecordVisitState s = cubit.state;
  final DiscountEntry? e = await showDiscountDialog(
    context,
    title: BillingStrings.invoiceDiscount.tr(),
    currency: cubit.args.currency,
    reasons: s.rules.discountReasons,
    limitPct: s.maxDiscountPct,
    initial: s.invoiceDiscount,
    initialReasonCode: s.invoiceDiscountReasonCode,
  );
  if (e != null) {
    cubit.setInvoiceDiscount(e.spec, reasonCode: e.reasonCode, reasonText: e.reasonText);
  }
}

/// Over the discount limit: ask a manager (T043). The reasons already typed start the request.
Future<void> _askApproval(BuildContext context) async {
  final RecordVisitCubit cubit = context.read<RecordVisitCubit>();
  final RecordVisitState s = cubit.state;
  final String reason = <String?>[
    s.invoiceDiscountReasonText,
    for (final LineDraft l in s.picked) l.discountReasonText,
  ].whereType<String>().where((String t) => t.trim().isNotEmpty).join(' · ');
  final String? id = await cubit.approvals?.ask(
    context,
    kind: ApprovalKind.discount,
    entity: 'invoices',
    entityId: cubit.invoiceId,
    branchId: cubit.args.branchId,
    pct: s.discountPct,
    amountMinor: s.discountMinor,
    reason: reason.length > 200 ? reason.substring(0, 200) : reason,
    summary: ApprovalStrings.approvalsDiscountOver.tr(
      args: <String>['${s.discountPct}', '${s.maxDiscountPct}'],
    ),
  );
  // Only when the bill is still the one that was approved.
  if (id != null && cubit.state.bill == s.bill) {
    cubit.setApproval(id);
  }
}

class _Footer extends StatelessWidget {
  const _Footer({required this.cur});

  final CurrencyCode cur;

  @override
  Widget build(BuildContext context) {
    final RecordVisitCubit cubit = context.read<RecordVisitCubit>();
    final AppColors c = context.colors;
    final String lang = context.locale.languageCode;
    return BlocBuilder<RecordVisitCubit, RecordVisitState>(
      builder: (BuildContext context, RecordVisitState s) {
        final int owedAfter = s.dueMinor - s.payMinor;
        final PaymentMethodEntity? m = s.method;
        // Without billing.issue nothing is billed or collected here: only "Save visit".
        final bool money = cubit.issues && s.hasMoney;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (s.failure != null)
              Padding(
                padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s8),
                child: FailureLine(failure: s.failure!),
              ),
            if (cubit.issues &&
                (s.oldTakenMinor > 0 || s.creditUsableMinor > 0 || s.billedOwedMinor > 0))
              _Breakdown(cur: cur),
            // Nothing to pay (already paid, or a free follow-up): no amount to fill, just Save.
            if (money) ...<Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  SizedBox(
                    width: 180,
                    child: AppMoneyField(
                      key: ValueKey<String>(
                        'amount_${s.totalDueMinor}_${s.useCredit}_${s.addOldDues}',
                      ),
                      currency: cur,
                      label: BillingStrings.amount.tr(),
                      initial: Money(s.payMinor, cur),
                      onChanged: (Money? v) => cubit.setAmount(v?.minor),
                    ),
                  ),
                  const SizedBox(width: AppSizes.s12),
                  if (s.methods.isNotEmpty)
                    Flexible(
                      child: AppSegmented<String>(
                        label: BillingStrings.method.tr(),
                        segments: <AppSegment<String>>[
                          for (final PaymentMethodEntity x in s.methods)
                            AppSegment<String>(value: x.id, label: methodLabel(x, lang)),
                        ],
                        value: s.methodId ?? s.methods.first.id,
                        onChanged: cubit.setMethod,
                      ),
                    ),
                ],
              ),
              if (m != null && m.needsReference) ...<Widget>[
                const SizedBox(height: AppSizes.s8),
                AppTextField(
                  label: BillingStrings.reference.tr(),
                  help: BillingStrings.referenceHelp.tr(),
                  onChanged: cubit.setReference,
                ),
              ],
              const SizedBox(height: AppSizes.s8),
            ],
            Row(
              children: <Widget>[
                const Spacer(),
                if (money)
                  Text(
                    owedAfter > 0
                        ? BillingStrings.leavesOwed.tr(args: <String>[_fmt(owedAfter, cur)])
                        : owedAfter < 0
                        ? BillingStrings.goesToCredit.tr(args: <String>[_fmt(-owedAfter, cur)])
                        : BillingStrings.paidInFull.tr(),
                    style: context.type.body.copyWith(color: owedAfter > 0 ? c.warning : c.success),
                  ),
              ],
            ),
            const SizedBox(height: AppSizes.s12),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: <Widget>[
                if (money)
                  AppButton(
                    key: const ValueKey<String>('save_no_pay'),
                    label: BillingStrings.saveNoPay.tr(),
                    variant: AppButtonVariant.secondary,
                    onPressed: cubit.canSave ? () => cubit.save(collect: false) : null,
                  ),
                const SizedBox(width: AppSizes.s8),
                AppButton(
                  key: const ValueKey<String>('save_print'),
                  label:
                      (money && (s.payMinor > 0 || s.creditUsableMinor > 0)
                              ? BillingStrings.saveAndPrint
                              : VisitStrings.saveVisit)
                          .tr(),
                  isLoading: s.saving,
                  disabledReason: recordSaveReason(cubit)?.tr(),
                  onPressed: cubit.canSave ? () => cubit.save(collect: true) : null,
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

String _fmt(int minor, CurrencyCode cur) => MoneyFormat.amount(Money(minor, cur));

/// Strips at the top of the sheet: old dues the patient owes (with the bills and "Add to today's
/// payment"), and money paid ahead that is used for today. Nothing when there is neither.
class _MoneyStrips extends StatelessWidget {
  const _MoneyStrips({required this.cur});

  final CurrencyCode cur;

  @override
  Widget build(BuildContext context) {
    final RecordVisitCubit cubit = context.read<RecordVisitCubit>();
    final AppColors c = context.colors;
    final String lang = context.locale.languageCode;
    return BlocBuilder<RecordVisitCubit, RecordVisitState>(
      builder: (BuildContext context, RecordVisitState s) {
        final List<InvoiceEntity> old = s.oldDues;
        final bool credit = s.balance.creditMinor > 0;
        if (!cubit.issues || (old.isEmpty && !credit)) {
          return const SizedBox.shrink();
        }
        return Padding(
          padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSizes.s8,
            children: <Widget>[
              if (old.isNotEmpty) ...<Widget>[
                AppAlertStrip(
                  key: const ValueKey<String>('old_dues'),
                  tone: AppAlertTone.warning,
                  message: oldDuesMessage(
                    owedMinor: s.oldDuesMinor,
                    bills: old.length,
                    oldest: old.first.issuedAt,
                    cur: cur,
                    languageCode: lang,
                  ),
                ),
                Wrap(
                  spacing: AppSizes.s16,
                  runSpacing: AppSizes.s4,
                  children: <Widget>[
                    for (final InvoiceEntity i in old)
                      Text(
                        '${i.number} · ${AppFormat.date(i.issuedAt.toLocal(), lang)} · '
                        '${_fmt(i.owedMinor, cur)}',
                        style: context.type.caption.copyWith(color: c.textSecondary),
                      ),
                  ],
                ),
                AppCheckbox(
                  key: const ValueKey<String>('add_old_dues'),
                  value: s.addOldDues,
                  label: BillingStrings.oldDuesAdd.tr(),
                  onChanged: cubit.setAddOldDues,
                ),
              ],
              if (credit) ...<Widget>[
                AppAlertStrip(
                  key: const ValueKey<String>('credit_ahead'),
                  message:
                      (s.useCredit ? BillingStrings.creditUsedToday : BillingStrings.creditNotUsed)
                          .tr(args: <String>[_fmt(s.balance.creditMinor, cur)]),
                ),
                AppCheckbox(
                  key: const ValueKey<String>('use_credit'),
                  value: s.useCredit,
                  label: BillingStrings.useCredit.tr(
                    args: <String>[_fmt(s.balance.creditMinor, cur)],
                  ),
                  onChanged: cubit.setUseCredit,
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// "Owes 350 from earlier visits (2 bills, oldest 12 Oct 2026)": the same words at arrival and checkout.
String oldDuesMessage({
  required int owedMinor,
  required int bills,
  required DateTime oldest,
  required CurrencyCode cur,
  required String languageCode,
}) {
  final String amount = _fmt(owedMinor, cur);
  final String date = AppFormat.date(oldest.toLocal(), languageCode);
  return bills == 1
      ? BillingStrings.oldDuesOne.tr(args: <String>[amount, date])
      : BillingStrings.oldDuesMany.counted(bills, args: <String>[amount, '$bills', date]);
}

/// A service already billed for this appointment: read-only, with whether it is paid.
class _BilledRow extends StatelessWidget {
  const _BilledRow({required this.billed, required this.cur, super.key});

  final AlreadyBilled billed;
  final CurrencyCode cur;

  @override
  Widget build(BuildContext context) {
    final InvoiceLineEntity l = billed.line;
    return _ReadOnlyRow(
      label: (billed.paid ? BillingStrings.entryPaid : BillingStrings.entryBilled).tr(
        args: <String>[l.qty > 1 ? '${l.description} × ${l.qty}' : l.description],
      ),
      trailing: AppStatusChip(
        label: (billed.paid ? BillingStrings.entryPaidChip : BillingStrings.entryOwedChip).tr(),
        tone: billed.paid ? AppTone.success : AppTone.warning,
      ),
    );
  }
}

class _ReadOnlyRow extends StatelessWidget {
  const _ReadOnlyRow({required this.label, required this.trailing, super.key});

  final String label;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s8),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(label, style: context.type.body.copyWith(color: c.textSecondary)),
          ),
          trailing,
        ],
      ),
    );
  }
}

/// What makes up "To pay": today's visit, the old dues added, and the money paid ahead used.
class _Breakdown extends StatelessWidget {
  const _Breakdown({required this.cur});

  final CurrencyCode cur;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return BlocBuilder<RecordVisitCubit, RecordVisitState>(
      builder: (BuildContext context, RecordVisitState s) {
        Widget line(String label, int minor, {bool strong = false}) => Row(
          children: <Widget>[
            Expanded(
              child: Text(
                label,
                style: (strong ? context.type.bodyStrong : context.type.body).copyWith(
                  color: strong ? c.textPrimary : c.textSecondary,
                ),
              ),
            ),
            AppMoney(Money(minor, cur)),
          ],
        );
        return Padding(
          key: const ValueKey<String>('pay_breakdown'),
          padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSizes.s4,
            children: <Widget>[
              line(BillingStrings.payToday.tr(), s.todayMinor),
              if (s.oldTakenMinor > 0) line(BillingStrings.payOldDues.tr(), s.oldTakenMinor),
              if (s.creditUsableMinor > 0)
                line(BillingStrings.payCreditUsed.tr(), -s.creditUsableMinor),
              line(BillingStrings.payToPay.tr(), s.dueMinor, strong: true),
            ],
          ),
        );
      },
    );
  }
}
