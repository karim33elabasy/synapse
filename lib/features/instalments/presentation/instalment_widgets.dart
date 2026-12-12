import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/doctor_pay_strings.dart';
import 'package:synapse/core/strings/instalment_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/date_input.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/money_format.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/doctor_pay/domain/entities/earning_mode.dart';
import 'package:synapse/features/doctor_pay/domain/entities/pay_plan.dart';
import 'package:synapse/features/doctor_pay/presentation/widgets/earning_mode_picker.dart';
import 'package:synapse/features/instalments/domain/instalments.dart';
import 'package:synapse/features/instalments/presentation/instalment_editor_sheet.dart';
import 'package:synapse/features/instalments/presentation/instalments_factory.dart';

String instalmentStateLabel(InstalmentState s) => switch (s) {
  InstalmentState.paid => InstalmentStrings.statePaid,
  InstalmentState.partlyPaid => InstalmentStrings.statePartlyPaid,
  InstalmentState.due => InstalmentStrings.stateDue,
  InstalmentState.overdue => InstalmentStrings.stateOverdue,
  InstalmentState.stopped => InstalmentStrings.stateStopped,
};

AppTone instalmentStateTone(InstalmentState s) => switch (s) {
  InstalmentState.paid => AppTone.success,
  InstalmentState.partlyPaid => AppTone.info,
  InstalmentState.due => AppTone.neutral,
  InstalmentState.overdue => AppTone.danger,
  InstalmentState.stopped => AppTone.neutral,
};

String _fmt(int minor, CurrencyCode cur) => MoneyFormat.amount(Money(minor, cur));

/// Opens the editor for a new plan on [invoice], or to edit / link [existing].
Future<void> editInstalments(
  BuildContext context,
  InstalmentsFactory f, {
  required String contactId,
  SplittableInvoice? invoice,
  String? planId,
  int? planEstimateMinor,
  InstalmentPlan? existing,
  Future<void> Function()? onAgreed,
}) async {
  final CurrencyCode cur = CurrencyCode.of(await f.currency());
  if (!context.mounted) {
    return;
  }
  final String? invoiceId = invoice?.id ?? existing?.invoiceId;
  final int? fixedTotal = invoice?.totalMinor ?? (invoiceId != null ? existing?.totalMinor : null);
  final List<Instalment> rows = existing?.rows ?? const <Instalment>[];
  // Linking an invoice whose total differs: start again from the invoice's total.
  final bool keepRows = fixedTotal == null || InstalmentSplit.sum(rows) == fixedTotal;
  // specs/032 §E: how the doctor earns on this agreement, said in one sentence.
  final AgreementEarning earning = await f.data.earning(
    id: existing?.id,
    invoiceId: invoiceId,
    planId: planId ?? existing?.treatmentPlanId,
  );
  final ValueNotifier<EarningMode?> mode = ValueNotifier<EarningMode?>(earning.agreement);
  // QA2 F46: saving keeps a proposed plan Proposed; "The patient agreed" accepts it in the same step (who and
  // when are recorded by the acceptance itself).
  final ValueNotifier<bool> agreed = ValueNotifier<bool>(false);
  if (!context.mounted) {
    return;
  }
  final bool? saved = await openInstalmentEditor(
    context,
    currency: cur,
    today: f.today(),
    totalMinor: fixedTotal ?? existing?.totalMinor ?? planEstimateMinor,
    totalEditable: fixedTotal == null,
    invoiceLabel: invoice == null && invoiceId == null
        ? null
        : InstalmentStrings.editorInvoiceTotal.tr(
            args: <String>[
              invoice?.number ?? existing?.invoiceNumber ?? '',
              _fmt(fixedTotal ?? 0, cur),
            ],
          ),
    initial: keepRows ? rows : const <Instalment>[],
    note: existing?.note,
    showBillingHint: invoiceId == null,
    footer: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s12,
      children: <Widget>[
        if (onAgreed != null)
          ValueListenableBuilder<bool>(
            valueListenable: agreed,
            builder: (BuildContext _, bool v, Widget? _) => AppCheckbox(
              key: const ValueKey<String>('instalment_agreed'),
              value: v,
              label: InstalmentStrings.editorAgreed.tr(),
              help: InstalmentStrings.editorAgreedHelp.tr(),
              onChanged: (bool x) => agreed.value = x,
            ),
          ),
        ValueListenableBuilder<EarningMode?>(
          valueListenable: mode,
          builder: (BuildContext _, EarningMode? m, Widget? _) => EarningModePicker(
            key: const ValueKey<String>('agreement_earning_mode'),
            label: DoctorPayStrings.modeAgreementLabel.tr(),
            help: DoctorPayStrings.modeHelp.tr(),
            value: m,
            inherited: earning.inherited,
            enabled: f.canSetEarningMode,
            disabledNote: DoctorPayStrings.modeOnlyOwner.tr(),
            explanation: earning.doctorName.isEmpty
                ? null
                : EarningModeWords.explain(
                    earning.inForce(m).mode,
                    doctor: earning.doctorName,
                    rate: EarningModeWords.rate(
                      ShareKind.of(earning.shareKind),
                      earning.shareValue,
                      cur,
                    ),
                  ),
            onChanged: (EarningMode? v) => mode.value = v,
          ),
        ),
      ],
    ),
    save: ({required int totalMinor, required List<Instalment> rows, String? note}) async {
      try {
        await f.data.save(
          id: existing?.id,
          contactId: contactId,
          totalMinor: totalMinor,
          rows: rows,
          invoiceId: invoiceId,
          planId: planId ?? existing?.treatmentPlanId,
          note: note,
          earningMode: f.canSetEarningMode ? () => mode.value : null,
        );
        if (agreed.value) {
          await onAgreed?.call();
        }
        return true;
      } on Object {
        return false;
      }
    },
  );
  // The notifier is left to the GC: the sheet may still be closing.
  if (saved ?? false) {
    return;
  }
}

/// Picks one of the person's unpaid invoices (none: says how to make one).
Future<SplittableInvoice?> pickInvoice(
  BuildContext context,
  InstalmentsFactory f,
  String contactId,
) async {
  final List<SplittableInvoice> open = await f.openInvoices(contactId);
  final CurrencyCode cur = CurrencyCode.of(await f.currency());
  if (!context.mounted) {
    return null;
  }
  if (open.isEmpty) {
    AppToast.show(context, message: InstalmentStrings.noOpenInvoice.tr(), tone: AppTone.warning);
    return null;
  }
  if (open.length == 1) {
    return open.first;
  }
  return showAppDialog<SplittableInvoice>(
    context,
    builder: (BuildContext ctx) => AppDialog(
      title: InstalmentStrings.pickInvoice.tr(),
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s8,
        children: <Widget>[
          Text(InstalmentStrings.pickInvoiceHelp.tr()),
          for (final SplittableInvoice i in open)
            AppButton(
              key: ValueKey<String>('instalment_pick_${i.id}'),
              label: InstalmentStrings.invoiceLabel.tr(
                args: <String>[i.number, _fmt(i.owedMinor, cur)],
              ),
              variant: AppButtonVariant.secondary,
              onPressed: () => Navigator.of(ctx).pop(i),
            ),
        ],
      ),
      actions: <Widget>[
        AppButton(
          label: CommonStrings.cancel.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: () => Navigator.of(ctx).pop(),
        ),
      ],
    ),
  );
}

/// One plan: what is paid of the total, each instalment with its state, and the actions.
class InstalmentPlanCard extends StatelessWidget {
  const InstalmentPlanCard({
    required this.plan,
    required this.currency,
    required this.factory,
    this.compact = false,
    super.key,
  });

  final InstalmentPlan plan;
  final CurrencyCode currency;
  final InstalmentsFactory factory;

  /// Only the summary and the actions (the treatment plan card).
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final InstalmentsFactory f = factory;
    final InstalmentLine? next = plan.next;
    final int collectNow = plan.collectNowMinor;
    return AppCard(
      key: ValueKey<String>('instalment_plan_${plan.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s8,
        children: <Widget>[
          Wrap(
            spacing: AppSizes.s8,
            runSpacing: AppSizes.s4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Text(
                InstalmentStrings.cardPaidOf.tr(
                  args: <String>[
                    _fmt(plan.paidMinor.clamp(0, plan.totalMinor), currency),
                    _fmt(plan.totalMinor, currency),
                  ],
                ),
                style: context.type.bodyStrong.copyWith(color: c.textPrimary),
              ),
              if (plan.invoiceNumber != null)
                Text(
                  InstalmentStrings.cardOnInvoice.tr(args: <String>[plan.invoiceNumber!]),
                  style: context.type.caption.copyWith(color: c.textSecondary),
                ),
              if (plan.planTitle != null && !compact)
                Text(
                  InstalmentStrings.cardOnPlan.tr(args: <String>[plan.planTitle!]),
                  style: context.type.caption.copyWith(color: c.textSecondary),
                ),
              if (plan.overdueMinor > 0)
                AppStatusChip(
                  label: InstalmentStrings.cardOverdue.tr(
                    args: <String>[_fmt(plan.overdueMinor, currency)],
                  ),
                  tone: AppTone.danger,
                ),
              if (plan.stopped)
                AppStatusChip(label: InstalmentStrings.stateStopped.tr())
              else if (next == null)
                AppStatusChip(label: InstalmentStrings.cardDone.tr(), tone: AppTone.success)
              else
                Text(
                  InstalmentStrings.cardNext.tr(
                    args: <String>[
                      _fmt(next.leftMinor, currency),
                      DateInput.format(next.instalment.dueOn),
                    ],
                  ),
                  style: context.type.caption.copyWith(color: c.textSecondary),
                ),
            ],
          ),
          if (plan.stopped)
            Text(
              InstalmentStrings.cardStopped.tr(),
              style: context.type.caption.copyWith(color: c.textSecondary),
            )
          else if (plan.invoiceId == null)
            Text(
              InstalmentStrings.cardNotBilled.tr(),
              style: context.type.caption.copyWith(color: c.textSecondary),
            ),
          if (!compact)
            for (final InstalmentLine l in plan.lines)
              Row(
                key: ValueKey<String>('instalment_line_${plan.id}_${l.instalment.seq}'),
                spacing: AppSizes.s8,
                children: <Widget>[
                  SizedBox(
                    width: 96,
                    child: Text(
                      l.instalment.isDown
                          ? InstalmentStrings.editorRowDown.tr()
                          : InstalmentStrings.editorRowN.tr(args: <String>['${l.instalment.seq}']),
                      style: context.type.body.copyWith(color: c.textPrimary),
                    ),
                  ),
                  SizedBox(
                    width: 96,
                    child: Text(
                      DateInput.format(l.instalment.dueOn),
                      style: context.type.body.copyWith(color: c.textSecondary),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      _fmt(l.instalment.amountMinor, currency),
                      style: context.type.body.copyWith(color: c.textPrimary),
                    ),
                  ),
                  if (l.receiptNo != null && l.collectedOn != null)
                    Text(
                      InstalmentStrings.collected.tr(
                        args: <String>[l.receiptNo!, DateInput.format(l.collectedOn!)],
                      ),
                      key: ValueKey<String>('instalment_receipt_${plan.id}_${l.instalment.seq}'),
                      style: context.type.caption.copyWith(color: c.textSecondary),
                    ),
                  AppStatusChip(
                    label: instalmentStateLabel(l.state).tr(),
                    tone: instalmentStateTone(l.state),
                  ),
                ],
              ),
          Wrap(
            spacing: AppSizes.s8,
            runSpacing: AppSizes.s8,
            children: <Widget>[
              if (f.canCollect && !plan.stopped && collectNow > 0)
                AppButton(
                  key: ValueKey<String>('instalment_collect_${plan.id}'),
                  label: InstalmentStrings.cardCollect.tr(
                    args: <String>[_fmt(collectNow, currency)],
                  ),
                  icon: AppIcons.add,
                  variant: AppButtonVariant.soft,
                  onPressed: () => unawaited(
                    f.collect(
                      context,
                      contactId: plan.contactId,
                      invoiceId: plan.invoiceId,
                      amountMinor: collectNow,
                      scheduleId: plan.id,
                      scheduleSeq: plan.next?.instalment.seq,
                      dueOn: plan.next?.instalment.dueOn,
                    ),
                  ),
                ),
              if (f.canEdit && !plan.stopped)
                AppButton(
                  key: ValueKey<String>('instalment_edit_${plan.id}'),
                  label: InstalmentStrings.cardEdit.tr(),
                  variant: AppButtonVariant.ghost,
                  onPressed: () => unawaited(
                    editInstalments(context, f, contactId: plan.contactId, existing: plan),
                  ),
                ),
              if (f.canEdit && !plan.stopped && plan.invoiceId == null)
                AppButton(
                  key: ValueKey<String>('instalment_link_${plan.id}'),
                  label: InstalmentStrings.cardLink.tr(),
                  variant: AppButtonVariant.ghost,
                  onPressed: () async {
                    final SplittableInvoice? inv = await pickInvoice(context, f, plan.contactId);
                    if (inv != null && context.mounted) {
                      await editInstalments(
                        context,
                        f,
                        contactId: plan.contactId,
                        invoice: inv,
                        existing: plan,
                      );
                    }
                  },
                ),
              if (f.printAgreement != null)
                AppButton(
                  key: ValueKey<String>('instalment_print_${plan.id}'),
                  label: InstalmentStrings.cardPrint.tr(),
                  variant: AppButtonVariant.ghost,
                  onPressed: () => unawaited(f.printAgreement!(plan)),
                ),
              if (f.canEdit && !plan.stopped && !compact)
                AppButton(
                  key: ValueKey<String>('instalment_cancel_${plan.id}'),
                  label: InstalmentStrings.cardCancel.tr(),
                  variant: AppButtonVariant.ghost,
                  onPressed: () async {
                    final bool sure = await showAppConfirm(
                      context,
                      title: InstalmentStrings.cardCancel.tr(),
                      body: InstalmentStrings.cardCancelBody.tr(),
                      confirmLabel: InstalmentStrings.cardCancel.tr(),
                      cancelLabel: CommonStrings.cancel.tr(),
                      danger: true,
                    );
                    if (sure) {
                      await f.data.cancel(plan.id);
                    }
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The person's instalment plans on the profile (the person card): what is overdue, the next instalment, each
/// plan with Collect, and "Split into instalments" for an unpaid invoice.
class PatientInstalmentsSection extends StatelessWidget {
  const PatientInstalmentsSection({required this.contactId, super.key});

  final String contactId;

  @override
  Widget build(BuildContext context) {
    final InstalmentsFactory? f = readInstalmentsFactory(context);
    if (f == null || !f.canSee) {
      return const SizedBox.shrink();
    }
    return StreamBuilder<List<InstalmentPlan>>(
      stream: f.data.watchForContact(contactId),
      builder: (BuildContext context, AsyncSnapshot<List<InstalmentPlan>> snap) {
        final List<InstalmentPlan> plans = snap.data ?? const <InstalmentPlan>[];
        if (plans.isEmpty && !f.canEdit) {
          return const SizedBox.shrink();
        }
        return FutureBuilder<String>(
          future: f.currency(),
          builder: (BuildContext context, AsyncSnapshot<String> cur) {
            final CurrencyCode currency = CurrencyCode.of(cur.data ?? 'EGP');
            final InstalmentDigest digest = InstalmentDigest.of(plans);
            final AppColors c = context.colors;
            return Padding(
              padding: const EdgeInsetsDirectional.only(top: AppSizes.s16),
              child: AppSection(
                key: const ValueKey<String>('patient_instalments'),
                title: InstalmentStrings.title.tr(),
                help: InstalmentStrings.help.tr(),
                icon: AppIcons.calendar,
                action: f.canEdit
                    ? AppButton(
                        key: const ValueKey<String>('instalment_start'),
                        label: InstalmentStrings.start.tr(),
                        icon: AppIcons.add,
                        variant: AppButtonVariant.soft,
                        onPressed: () async {
                          final SplittableInvoice? inv = await pickInvoice(context, f, contactId);
                          if (inv != null && context.mounted) {
                            await editInstalments(context, f, contactId: contactId, invoice: inv);
                          }
                        },
                      )
                    : null,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSizes.s12,
                  children: <Widget>[
                    if (plans.isEmpty)
                      Text(
                        InstalmentStrings.none.tr(),
                        style: context.type.body.copyWith(color: c.textSecondary),
                      ),
                    if (!digest.isEmpty) InstalmentDigestLine(digest: digest, currency: currency),
                    for (final InstalmentPlan p in plans)
                      InstalmentPlanCard(plan: p, currency: currency, factory: f),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

/// "Instalment overdue: X" / "Next instalment X on D".
class InstalmentDigestLine extends StatelessWidget {
  const InstalmentDigestLine({required this.digest, required this.currency, super.key});

  final InstalmentDigest digest;
  final CurrencyCode currency;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return Wrap(
      key: const ValueKey<String>('instalment_digest'),
      spacing: AppSizes.s8,
      runSpacing: AppSizes.s4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        if (digest.overdueMinor > 0)
          AppStatusChip(
            label: InstalmentStrings.digestOverdue.tr(
              args: <String>[_fmt(digest.overdueMinor, currency)],
            ),
            tone: AppTone.danger,
          ),
        if (digest.nextAmountMinor != null && digest.nextDueOn != null)
          Text(
            InstalmentStrings.digestNext.tr(
              args: <String>[
                _fmt(digest.nextAmountMinor!, currency),
                DateInput.format(digest.nextDueOn!),
              ],
            ),
            style: context.type.body.copyWith(color: c.textSecondary),
          ),
      ],
    );
  }
}

/// On a treatment plan: the plan's instalments, or "Agree on price and instalments" while it is open.
class PlanInstalmentsSlot extends StatelessWidget {
  const PlanInstalmentsSlot({
    required this.contactId,
    required this.planId,
    required this.estimateMinor,
    required this.open,
    this.onAgreed,
    super.key,
  });

  final String contactId;
  final String planId;
  final int estimateMinor;

  /// Proposed or accepted (an agreement can still be made).
  final bool open;

  /// Accepts a proposed plan once the price and instalments are agreed.
  final Future<void> Function()? onAgreed;

  @override
  Widget build(BuildContext context) {
    final InstalmentsFactory? f = readInstalmentsFactory(context);
    if (f == null || !f.canSee) {
      return const SizedBox.shrink();
    }
    return StreamBuilder<List<InstalmentPlan>>(
      stream: f.data.watchForContact(contactId),
      builder: (BuildContext context, AsyncSnapshot<List<InstalmentPlan>> snap) {
        final InstalmentPlan? mine = (snap.data ?? const <InstalmentPlan>[])
            .where((InstalmentPlan p) => p.treatmentPlanId == planId)
            .firstOrNull;
        if (mine != null) {
          return FutureBuilder<String>(
            future: f.currency(),
            builder: (BuildContext context, AsyncSnapshot<String> cur) => InstalmentPlanCard(
              plan: mine,
              currency: CurrencyCode.of(cur.data ?? 'EGP'),
              factory: f,
              compact: true,
            ),
          );
        }
        if (!open || !f.canEdit) {
          return const SizedBox.shrink();
        }
        return Align(
          alignment: AlignmentDirectional.centerStart,
          child: AppButton(
            key: ValueKey<String>('plan_agree_$planId'),
            label: InstalmentStrings.agree.tr(),
            icon: AppIcons.calendar,
            variant: AppButtonVariant.secondary,
            onPressed: () => unawaited(
              editInstalments(
                context,
                f,
                contactId: contactId,
                planId: planId,
                planEstimateMinor: estimateMinor > 0 ? estimateMinor : null,
                onAgreed: onAgreed,
              ),
            ),
          ),
        );
      },
    );
  }
}

/// The Desk's "Instalment due" chip for a patient who is here: an instalment overdue or due today. A tap opens
/// the collect dialog on the plan's invoice with that amount. Nothing when no plan is due (or the role
/// does not hold the payments).
class InstalmentDueChip extends StatelessWidget {
  const InstalmentDueChip({required this.contactId, super.key});

  final String contactId;

  @override
  Widget build(BuildContext context) {
    final InstalmentsFactory? f = readInstalmentsFactory(context);
    if (f == null || !f.canSee) {
      return const SizedBox.shrink();
    }
    return StreamBuilder<List<InstalmentPlan>>(
      stream: f.data.watchForContact(contactId),
      builder: (BuildContext context, AsyncSnapshot<List<InstalmentPlan>> snap) {
        final DateTime today = f.today();
        final InstalmentPlan? due = (snap.data ?? const <InstalmentPlan>[])
            .where(
              (InstalmentPlan p) =>
                  !p.stopped && (p.overdueMinor > 0 || p.dueBetween(today, today) > 0),
            )
            .firstOrNull;
        if (due == null) {
          return const SizedBox.shrink();
        }
        final int amount = due.overdueMinor > 0 ? due.overdueMinor : due.dueBetween(today, today);
        final Widget chip = Tooltip(
          message: InstalmentStrings.digestDeskHelp.tr(),
          child: AppStatusChip(
            key: ValueKey<String>('instalment_due_$contactId'),
            label: InstalmentStrings.digestDesk.tr(),
            tone: due.overdueMinor > 0 ? AppTone.danger : AppTone.warning,
            icon: AppIcons.calendar,
          ),
        );
        if (!f.canCollect) {
          return chip;
        }
        return MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            onTap: () => unawaited(
              f.collect(
                context,
                contactId: due.contactId,
                invoiceId: due.invoiceId,
                amountMinor: amount,
                scheduleId: due.id,
                scheduleSeq: due.next?.instalment.seq,
                dueOn: due.next?.instalment.dueOn,
              ),
            ),
            child: chip,
          ),
        );
      },
    );
  }
}

/// What the person owes on invoices under a plan that is not due yet (later instalments): the arrival prompt
/// leaves it out, so a patient in treatment is asked only for what is due.
Future<int> notYetDueMinor(InstalmentsFactory f, String contactId) async {
  final DateTime today = InstalmentDates.day(f.today());
  final List<InstalmentPlan> plans = await f.data.watchForContact(contactId).first;
  int out = 0;
  for (final InstalmentPlan p in plans) {
    if (p.stopped || p.invoiceId == null) {
      continue;
    }
    for (final InstalmentLine l in p.lines) {
      if (l.isOpen && l.instalment.dueOn.isAfter(today)) {
        out += l.leftMinor;
      }
    }
  }
  return out;
}

/// "2,000.00 due on the instalment plan" for the patient's money card (QA2 F48): the same figure as Reports >
/// Instalments due (the overdue amount, else the next instalment). A plan-only agreement is no invoice debt, so the
/// balance chip says "nothing owed"; this line says what the plan asks for. Nothing when there is no live plan.
class InstalmentPlanDueLine extends StatelessWidget {
  const InstalmentPlanDueLine({required this.contactId, required this.currency, super.key});

  final String contactId;
  final CurrencyCode currency;

  @override
  Widget build(BuildContext context) {
    final InstalmentsFactory? f = readInstalmentsFactory(context);
    if (f == null || !f.canSee) {
      return const SizedBox.shrink();
    }
    return StreamBuilder<List<InstalmentPlan>>(
      stream: f.data.watchForContact(contactId),
      builder: (BuildContext context, AsyncSnapshot<List<InstalmentPlan>> snap) {
        final int due = (snap.data ?? const <InstalmentPlan>[])
            .where((InstalmentPlan p) => !p.stopped)
            .fold<int>(0, (int a, InstalmentPlan p) => a + p.collectNowMinor);
        if (due <= 0) {
          return const SizedBox.shrink();
        }
        return Text(
          InstalmentStrings.cardPlanDue.tr(args: <String>[_fmt(due, currency)]),
          key: const ValueKey<String>('money_plan_due'),
          style: context.type.body.copyWith(color: context.colors.textSecondary),
        );
      },
    );
  }
}
