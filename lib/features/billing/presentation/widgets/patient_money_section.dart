import 'dart:ui' as ui;

import 'package:dartz/dartz.dart' show Either;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/approvals/domain/entities/approval.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/approval_strings.dart';
import 'package:synapse/core/strings/billing_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/money_format.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_list_tile.dart';
import 'package:synapse/core/widgets/app_money.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/billing/domain/entities/billing_entities.dart';
import 'package:synapse/features/billing/domain/params/billing_params.dart';
import 'package:synapse/features/billing/domain/rules/money_rules.dart';
import 'package:synapse/features/billing/presentation/billing_factory.dart';
import 'package:synapse/features/billing/presentation/manager/patient_money_cubit.dart';
import 'package:synapse/features/billing/presentation/method_label.dart';
import 'package:synapse/features/billing/presentation/widgets/billing_reasons.dart';
import 'package:synapse/features/billing/presentation/widgets/cancel_visit_dialog.dart';
import 'package:synapse/features/billing/presentation/widgets/failure_line.dart';
import 'package:synapse/features/billing/presentation/widgets/money_dialogs.dart';
import 'package:synapse/features/instalments/presentation/instalment_widgets.dart';
import 'package:synapse/features/sync_issues/presentation/record_not_saved.dart';

String invoiceStatusLabel(InvoiceStatus s) => switch (s) {
  InvoiceStatus.open => BillingStrings.statusOpen,
  InvoiceStatus.partlyPaid => BillingStrings.statusPartlyPaid,
  InvoiceStatus.paid => BillingStrings.statusPaid,
  InvoiceStatus.overpaid => BillingStrings.statusOverpaid,
  InvoiceStatus.voided => BillingStrings.statusVoid,
}.tr();

AppTone invoiceStatusTone(InvoiceStatus s) => switch (s) {
  InvoiceStatus.open => AppTone.danger,
  InvoiceStatus.partlyPaid => AppTone.warning,
  InvoiceStatus.paid => AppTone.success,
  InvoiceStatus.overpaid => AppTone.info,
  InvoiceStatus.voided => AppTone.neutral,
};

String paymentKindLabel(PaymentKind k) => switch (k) {
  PaymentKind.payment || PaymentKind.openingBalance => BillingStrings.kindPayment,
  PaymentKind.deposit => BillingStrings.kindDeposit,
  PaymentKind.refund => BillingStrings.kindRefund,
  PaymentKind.creditUse => BillingStrings.kindCreditUse,
}.tr();

/// The patient's money on the profile: balance, Collect and Deposit, invoices and payments
/// (specs/005 ui-contract "Patient Money tab"). Shows nothing when the route provides no billing.
class PatientMoneySection extends StatelessWidget {
  const PatientMoneySection({required this.contactId, super.key});

  final String contactId;

  @override
  Widget build(BuildContext context) {
    final BillingFactory? f = readBillingFactory(context);
    if (f == null) {
      return const SizedBox.shrink();
    }
    return FutureBuilder<String>(
      future: f.loadCurrency(),
      builder: (BuildContext context, AsyncSnapshot<String> snap) {
        if (!snap.hasData) {
          return const SizedBox.shrink();
        }
        return BlocProvider<PatientMoneyCubit>(
          create: (_) => f.createPatientMoneyCubit(contactId, snap.data!),
          child: _MoneyBody(factory: f),
        );
      },
    );
  }
}

class _MoneyBody extends StatelessWidget {
  const _MoneyBody({required this.factory});

  final BillingFactory factory;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return BlocBuilder<PatientMoneyCubit, PatientMoneyState>(
      builder: (BuildContext context, PatientMoneyState s) {
        final CurrencyCode cur = CurrencyCode.of(s.currency);
        final PatientMoney? m = s.money;
        final int owed = m?.balance.oweMinor ?? 0;
        final int credit = m?.balance.creditMinor ?? 0;
        return Padding(
          padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s16),
          child: AppSection(
            title: BillingStrings.moneyTab.tr(),
            icon: AppIcons.wallet,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSizes.s12,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    if (owed > 0)
                      AppStatusChip(
                        label: BillingStrings.patientOwes.tr(
                          args: <String>[MoneyFormat.amount(Money(owed, cur))],
                        ),
                        tone: AppTone.danger,
                      )
                    else if (credit > 0)
                      AppStatusChip(
                        label: BillingStrings.patientCredit.tr(
                          args: <String>[MoneyFormat.amount(Money(credit, cur))],
                        ),
                        tone: AppTone.success,
                      ),
                    const Spacer(),
                    if (factory.canCollect) ...<Widget>[
                      if (owed > 0)
                        AppButton(
                          key: const ValueKey<String>('money_collect'),
                          label: BillingStrings.collectButton.tr(),
                          onPressed: () => _collect(context, s),
                        ),
                      const SizedBox(width: AppSizes.s8),
                      AppButton(
                        key: const ValueKey<String>('money_deposit'),
                        label: BillingStrings.depositButton.tr(),
                        variant: AppButtonVariant.secondary,
                        onPressed: () => _deposit(context, s),
                      ),
                    ],
                  ],
                ),
                InstalmentPlanDueLine(
                  contactId: context.read<PatientMoneyCubit>().contactId,
                  currency: cur,
                ),
                if (s.failure != null) FailureLine(failure: s.failure!),
                ?factory.moneySteps?.call(context.read<PatientMoneyCubit>().contactId),
                if (m == null || (m.invoices.isEmpty && m.payments.isEmpty))
                  Text(
                    BillingStrings.timelineEmpty.tr(),
                    style: context.type.body.copyWith(color: c.textMuted),
                  )
                else ...<Widget>[
                  for (final InvoiceEntity i in m.invoices)
                    AppListTile(
                      key: ValueKey<String>('invoice_${i.id}'),
                      title: BillingStrings.invoiceLine.tr(args: <String>[i.number]),
                      subtitle: Text(
                        '${AppFormat.date(i.issuedAt.toLocal(), context.locale.languageCode)} · '
                        '${BillingStrings.paidOfTotal.tr(args: <String>[MoneyFormat.amount(Money(i.paidNetMinor, cur)), MoneyFormat.amount(Money(i.totalMinor, cur))])}',
                        style: context.type.caption,
                      ),
                      trailing: AppStatusChip(
                        label: invoiceStatusLabel(i.status),
                        tone: invoiceStatusTone(i.status),
                      ),
                      onPressed: () => _openInvoice(context, i, m, s),
                    ),
                  for (final PaymentEntity p in m.payments.where(
                    (PaymentEntity p) => p.kind == PaymentKind.deposit && p.invoiceId == null,
                  ))
                    AppListTile(
                      key: ValueKey<String>('payment_${p.id}'),
                      title: '${paymentKindLabel(p.kind)} · ${p.receiptNo}',
                      trailing: AppMoney(Money(p.amountMinor, cur)),
                      onPressed: () => _openReceipt(context, p),
                    ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _collect(BuildContext context, PatientMoneyState s) async {
    final PatientMoneyCubit cubit = context.read<PatientMoneyCubit>();
    final MoneyEntry? e = await showMoneyEntryDialog(
      context,
      title: BillingStrings.collectTitle.tr(),
      currency: s.currency,
      methods: s.methods,
      open: s.open,
      creditMinor: s.money?.balance.creditMinor ?? 0,
    );
    if (e == null || !context.mounted) {
      return;
    }
    final CollectParams params = CollectParams(
      contactId: cubit.contactId,
      amountMinor: e.amountMinor,
      methodId: e.methodId,
      reference: e.reference,
      useCreditMinor: e.useCreditMinor,
    );
    await _run(context, () => cubit.collect(params));
  }

  Future<void> _deposit(BuildContext context, PatientMoneyState s) async {
    final PatientMoneyCubit cubit = context.read<PatientMoneyCubit>();
    final MoneyEntry? e = await showMoneyEntryDialog(
      context,
      title: BillingStrings.depositTitle.tr(),
      currency: s.currency,
      methods: s.methods,
      open: const <OpenInvoice>[],
      creditMinor: 0,
      deposit: true,
    );
    if (e == null || !context.mounted) {
      return;
    }
    final DepositParams params = DepositParams(
      contactId: cubit.contactId,
      amountMinor: e.amountMinor,
      methodId: e.methodId,
      reference: e.reference,
    );
    await _run(context, () => cubit.deposit(params));
  }

  /// Takes the money; with no cash day open it offers to open the day and takes the same payment again (what was
  /// typed is kept), the same as the checkout path. Any other refusal is said, never swallowed (QA fix B, F20).
  Future<void> _run(
    BuildContext context,
    Future<Either<Failure, String>> Function() attempt,
  ) async {
    Either<Failure, String> r = await attempt();
    final bool needsDay = r.fold((Failure x) => x is CashDayNotOpenFailure, (_) => false);
    if (needsDay && context.mounted && factory.openCashDay != null) {
      if (await factory.openCashDay!(context)) {
        r = await attempt();
      }
    }
    if (!context.mounted) {
      return;
    }
    await _done(context, r);
  }

  Future<void> _done(BuildContext context, Either<Failure, String> r) async {
    final String? receipt = r.fold((_) => null, (String x) => x);
    if (!context.mounted) {
      return;
    }
    if (receipt == null) {
      final Failure? failure = r.fold((Failure f) => f, (_) => null);
      if (failure != null) {
        AppToast.show(context, message: failure.messageKey.tr(), tone: AppTone.warning);
      }
      return;
    }
    AppToast.show(
      context,
      message: BillingStrings.savedWithReceipt.tr(args: <String>[receipt]),
      tone: AppTone.success,
      actionLabel: BillingStrings.reprint.tr(),
      onAction: () => factory.printReceipt(receipt, copy: true),
    );
    await factory.printReceipt(receipt);
  }

  /// A deposit's receipt in a small dialog: amount, day, method, number, Print again, and a refund when allowed.
  Future<void> _openReceipt(BuildContext context, PaymentEntity p) {
    final PatientMoneyCubit cubit = context.read<PatientMoneyCubit>();
    return showDialog<void>(
      context: context,
      barrierColor: context.colors.scrim,
      builder: (BuildContext dialog) => OpenDayAction.provide(
        context,
        BlocProvider<PatientMoneyCubit>.value(
          value: cubit,
          child: _ReceiptDialog(paymentId: p.id, factory: factory, anchor: context),
        ),
      ),
    );
  }

  Future<void> _openInvoice(
    BuildContext context,
    InvoiceEntity i,
    PatientMoney m,
    PatientMoneyState s,
  ) {
    final PatientMoneyCubit cubit = context.read<PatientMoneyCubit>();
    return showDialog<void>(
      context: context,
      barrierColor: context.colors.scrim,
      builder: (BuildContext dialog) => OpenDayAction.provide(
        context,
        BlocProvider<PatientMoneyCubit>.value(
          value: cubit,
          child: _InvoiceDialog(invoiceId: i.id, factory: factory, anchor: context),
        ),
      ),
    );
  }
}

class _InvoiceDialog extends StatelessWidget {
  const _InvoiceDialog({required this.invoiceId, required this.factory, required this.anchor});

  final String invoiceId;
  final BillingFactory factory;

  /// The screen's context the dialog was opened from. The dialog sits on the root navigator, outside the providers
  /// that hold the cash factory, so "open the day" must run with this one (QA2 F73).
  final BuildContext anchor;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final String lang = context.locale.languageCode;
    return BlocBuilder<PatientMoneyCubit, PatientMoneyState>(
      builder: (BuildContext context, PatientMoneyState s) {
        final PatientMoney? m = s.money;
        InvoiceEntity? inv;
        for (final InvoiceEntity x in m?.invoices ?? const <InvoiceEntity>[]) {
          if (x.id == invoiceId) {
            inv = x;
          }
        }
        if (inv == null) {
          return const AppDialog(title: '');
        }
        final CurrencyCode cur = CurrencyCode.of(s.currency);
        String fmt(int v) => MoneyFormat.amount(Money(v, cur));
        final List<PaymentEntity> pays = <PaymentEntity>[
          for (final PaymentEntity p in m!.payments)
            if (p.invoiceId == inv.id && p.kind != PaymentKind.creditUse) p,
        ];
        final bool voidable =
            !inv.voided && inv.paidNetMinor == 0 && (factory.canVoid || factory.approvals != null);
        return AppDialog(
          title: BillingStrings.invoiceLine.tr(args: <String>[inv.number]),
          body: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSizes.s8,
            children: <Widget>[
              RecordNotSaved(
                recordIds: <String>{
                  inv.id,
                  for (final InvoiceLineEntity l in inv.lines) l.id,
                  for (final PaymentEntity p in pays) p.id,
                },
              ),
              AppStatusChip(
                label: invoiceStatusLabel(inv.status),
                tone: invoiceStatusTone(inv.status),
              ),
              for (final InvoiceLineEntity l in inv.lines)
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        <String>[l.description, '×', l.qty.toString()].join(' '),
                        style: context.type.body,
                      ),
                    ),
                    Text(fmt(l.totalMinor), style: context.type.numeric(context.type.body)),
                  ],
                ),
              Divider(color: c.border),
              Row(
                children: <Widget>[
                  Expanded(child: Text(BillingStrings.total.tr(), style: context.type.subtitle)),
                  Text(fmt(inv.totalMinor), style: context.type.numeric(context.type.subtitle)),
                ],
              ),
              for (final PaymentEntity p in pays)
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        '${paymentKindLabel(p.kind)} · ${p.receiptNo}'
                        '${p.methodId == null ? '' : ' · ${methodLabel(s.methods.firstWhere((PaymentMethodEntity x) => x.id == p.methodId, orElse: () => _unknownMethod), lang)}'}',
                        style: context.type.caption,
                      ),
                    ),
                    // A signed amount keeps its sign in front in Arabic too (QA2 F62).
                    Text(
                      fmt(p.amountMinor),
                      textDirection: ui.TextDirection.ltr,
                      style: context.type.numeric(context.type.caption),
                    ),
                    AppButton(
                      label: BillingStrings.reprint.tr(),
                      variant: AppButtonVariant.ghost,
                      onPressed: () => factory.printReceipt(p.receiptNo, copy: true),
                    ),
                    if (p.kind == PaymentKind.payment && _refundedInFull(p, pays))
                      Text(
                        BillingStrings.refundedInFull.tr(),
                        key: ValueKey<String>('refunded_${p.id}'),
                        style: context.type.caption.copyWith(color: c.textMuted),
                      )
                    else if ((factory.canRefund || factory.approvals != null) &&
                        p.kind == PaymentKind.payment)
                      AppButton(
                        key: ValueKey<String>('refund_${p.id}'),
                        label: BillingStrings.refundButton.tr(),
                        variant: AppButtonVariant.ghost,
                        onPressed: () => _refund(context, s, p, pays, inv!.branchId),
                      ),
                  ],
                ),
              if (s.failure != null) FailureLine(failure: s.failure!),
            ],
          ),
          actions: <Widget>[
            AppButton(
              label: CommonStrings.back.tr(),
              variant: AppButtonVariant.ghost,
              onPressed: () => Navigator.of(context).pop(),
            ),
            if (voidable)
              AppButton(
                key: const ValueKey<String>('void_invoice'),
                label: BillingStrings.voidButton.tr(),
                variant: AppButtonVariant.danger,
                onPressed: () => _void(context, inv!),
              ),
          ],
        );
      },
    );
  }

  Future<void> _void(BuildContext context, InvoiceEntity inv) async {
    final PatientMoneyCubit cubit = context.read<PatientMoneyCubit>();
    final PatientMoneyState s = cubit.state;
    final MoneyReason? reason = await pickMoneyReason(
      context,
      title: BillingStrings.voidTitle.tr(),
      confirmLabel: BillingStrings.confirmVoid.tr(),
      reasons: s.rules.voidReasons,
      list: 'void',
    );
    if (reason == null || !context.mounted) {
      return;
    }
    String? approvalId;
    if (!factory.canVoid) {
      // Without billing.void a manager approves first (T043); the server re-checks the approval.
      approvalId = await factory.approvals?.ask(
        context,
        kind: ApprovalKind.voidBill,
        entity: 'invoices',
        entityId: inv.id,
        branchId: inv.branchId,
        amountMinor: inv.totalMinor,
        reason: reason.text,
        summary: ApprovalStrings.approvalsVoidOver.tr(
          args: <String>[MoneyFormat.amount(Money(inv.totalMinor, CurrencyCode.of(s.currency)))],
        ),
      );
      if (approvalId == null) {
        return;
      }
    }
    final Either<Failure, dynamic> r = await cubit.voidInvoice(
      VoidInvoiceParams(
        invoiceId: inv.id,
        reasonCode: reason.code,
        reasonText: reason.text,
        approvalId: approvalId,
      ),
    );
    if (!context.mounted) {
      return;
    }
    if (r.isRight()) {
      final String? visitId = inv.visitId;
      final bool lastLive = !(s.money?.invoices ?? const <InvoiceEntity>[]).any(
        (InvoiceEntity o) => o.id != inv.id && o.visitId == visitId && !o.voided,
      );
      final Future<Failure?> Function(String, String)? cancel = factory.cancelVisit;
      if (visitId != null && lastLive && cancel != null) {
        // The only invoice of the visit is void: offer to cancel the visit too (it may be a visit recorded in error).
        final bool also = await showAppConfirm(
          context,
          title: BillingStrings.cancelVisitAlsoTitle.tr(),
          body: BillingStrings.cancelVisitAlsoBody.tr(),
          confirmLabel: BillingStrings.cancelVisitAlsoYes.tr(),
          cancelLabel: BillingStrings.cancelVisitAlsoNo.tr(),
        );
        if (also && context.mounted) {
          await showCancelVisitDialog(
            context,
            patientName: '',
            suggestedReason: reason.text.isNotEmpty ? reason.text : null,
            onCancel: (String why) => cancel(visitId, why),
          );
        }
      }
      if (context.mounted) {
        Navigator.of(context).pop();
      }
    } else {
      // Never silent (QA fix B, F20): the invoice was not voided, say why.
      _say(context, r);
    }
  }

  /// Says the refusal of [r] in a toast (the money card behind a dialog is not in sight).
  void _say(BuildContext context, Either<Failure, dynamic> r) {
    final Failure? failure = r.fold((Failure f) => f, (_) => null);
    if (failure != null) {
      AppToast.show(context, message: failure.messageKey.tr(), tone: AppTone.warning);
    }
  }

  Future<void> _refund(
    BuildContext context,
    PatientMoneyState s,
    PaymentEntity p,
    List<PaymentEntity> pays,
    String branchId,
  ) => refundPayment(
    context,
    anchor: anchor,
    factory: factory,
    s: s,
    p: p,
    pays: pays,
    branchId: branchId,
  );
}

/// Whether every minor unit of [p] was already refunded.
bool _refundedInFull(PaymentEntity p, List<PaymentEntity> pays) =>
    RefundRules.maxRefund(paymentMinor: p.amountMinor, earlierRefundsMinor: _refundedOf(p, pays)) <=
    0;

int _refundedOf(PaymentEntity p, List<PaymentEntity> pays) => -pays
    .where((PaymentEntity x) => x.kind == PaymentKind.refund && x.reversesPaymentId == p.id)
    .fold<int>(0, (int a, PaymentEntity x) => a + x.amountMinor);

/// Refunds all or part of [p] (a payment on an invoice, or a deposit): the amount and where it goes, a reason, a
/// manager's approval when this member may not refund, and the open cash day when a cash refund finds none.
/// [anchor] is the screen's context (the dialog sits outside the providers that hold the cash factory).
Future<void> refundPayment(
  BuildContext context, {
  required BuildContext anchor,
  required BillingFactory factory,
  required PatientMoneyState s,
  required PaymentEntity p,
  required List<PaymentEntity> pays,
  required String branchId,
}) async {
  final PatientMoneyCubit cubit = context.read<PatientMoneyCubit>();
  final bool isDeposit = p.kind == PaymentKind.deposit;
  final int max = RefundRules.maxRefund(
    paymentMinor: p.amountMinor,
    earlierRefundsMinor: _refundedOf(p, pays),
  );
  final int? drawer = await factory.drawerExpectedMinor?.call();
  if (!context.mounted) {
    return;
  }
  final RefundEntry? e = await showRefundDialog(
    context,
    currency: s.currency,
    maxMinor: max,
    methods: s.methods,
    defaultMethodId: p.methodId,
    canGoToCredit: !isDeposit,
    drawerMinor: drawer,
    creditMinor: isDeposit ? 0 : (s.money?.balance.creditMinor ?? 0),
  );
  if (e == null || !context.mounted) {
    return;
  }
  final MoneyReason? reason = await pickMoneyReason(
    context,
    title: BillingStrings.refundTitle.tr(),
    confirmLabel: BillingStrings.confirmRefund.tr(),
    reasons: s.rules.refundReasons,
    list: 'refund',
  );
  if (reason == null || !context.mounted) {
    return;
  }
  String? approvalId;
  if (!factory.canRefund) {
    approvalId = await factory.approvals?.ask(
      context,
      kind: ApprovalKind.refund,
      entity: 'payments',
      entityId: p.id,
      branchId: branchId,
      amountMinor: e.amountMinor,
      reason: reason.text,
      summary: ApprovalStrings.approvalsRefundOver.tr(
        args: <String>[MoneyFormat.amount(Money(e.amountMinor, CurrencyCode.of(s.currency)))],
      ),
    );
    if (approvalId == null) {
      return;
    }
  }
  final RefundParams params = RefundParams(
    paymentId: p.id,
    amountMinor: e.amountMinor,
    reasonCode: reason.code,
    reasonText: reason.text,
    toCredit: e.toCredit,
    methodId: e.methodId,
    approvalId: approvalId,
  );
  Either<Failure, String> r = await cubit.refund(params);
  // A cash refund with no cash day open: offer to open the day and give the same refund again.
  final bool needsDay = r.fold((Failure x) => x is CashDayNotOpenFailure, (_) => false);
  if (needsDay && anchor.mounted && factory.openCashDay != null) {
    if (await factory.openCashDay!(anchor)) {
      r = await cubit.refund(params);
    }
  }
  final String? receipt = r.fold((_) => null, (String x) => x);
  if (receipt != null) {
    await factory.printReceipt(receipt);
  } else if (context.mounted) {
    final Failure? failure = r.fold((Failure f) => f, (_) => null);
    if (failure != null) {
      AppToast.show(context, message: failure.messageKey.tr(), tone: AppTone.warning);
    }
  }
}

/// One deposit (QA2 F56): what was taken, when, how and under which receipt number; Print again. A deposit can be
/// refunded in cash like a payment (the model reverses it with a refund row); until then it is the patient's credit.
class _ReceiptDialog extends StatelessWidget {
  const _ReceiptDialog({required this.paymentId, required this.factory, required this.anchor});

  final String paymentId;
  final BillingFactory factory;
  final BuildContext anchor;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final String lang = context.locale.languageCode;
    return BlocBuilder<PatientMoneyCubit, PatientMoneyState>(
      builder: (BuildContext context, PatientMoneyState s) {
        final List<PaymentEntity> all = s.money?.payments ?? const <PaymentEntity>[];
        PaymentEntity? p;
        for (final PaymentEntity x in all) {
          if (x.id == paymentId) {
            p = x;
          }
        }
        if (p == null) {
          return const AppDialog(title: '');
        }
        final CurrencyCode cur = CurrencyCode.of(s.currency);
        final PaymentMethodEntity? m = s.methods
            .where((PaymentMethodEntity x) => x.id == p!.methodId)
            .firstOrNull;
        final bool full = _refundedInFull(p, all);
        Widget line(String label, Widget value) => Row(
          children: <Widget>[
            Expanded(
              child: Text(label, style: context.type.caption.copyWith(color: c.textMuted)),
            ),
            value,
          ],
        );
        return AppDialog(
          title: '${paymentKindLabel(p.kind)} · ${p.receiptNo}',
          body: Column(
            key: const ValueKey<String>('receipt_detail'),
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSizes.s8,
            children: <Widget>[
              line(BillingStrings.amount.tr(), AppMoney(Money(p.amountMinor, cur))),
              line(
                BillingStrings.receiptDate.tr(),
                Text(AppFormat.dateTime(p.paidAt, lang), style: context.type.body),
              ),
              if (m != null)
                line(
                  BillingStrings.method.tr(),
                  Text(methodLabel(m, lang), style: context.type.body),
                ),
              line(
                BillingStrings.receiptNumber.tr(),
                Text(p.receiptNo, textDirection: ui.TextDirection.ltr, style: context.type.body),
              ),
              if (full)
                Text(
                  BillingStrings.refundedInFull.tr(),
                  style: context.type.caption.copyWith(color: c.textMuted),
                ),
            ],
          ),
          actions: <Widget>[
            AppButton(
              label: CommonStrings.back.tr(),
              variant: AppButtonVariant.ghost,
              onPressed: () => Navigator.of(context).pop(),
            ),
            if (factory.canRefund && !full && p.kind == PaymentKind.deposit)
              AppButton(
                key: ValueKey<String>('refund_${p.id}'),
                label: BillingStrings.refundButton.tr(),
                variant: AppButtonVariant.ghost,
                onPressed: () => refundPayment(
                  context,
                  anchor: anchor,
                  factory: factory,
                  s: s,
                  p: p!,
                  pays: all,
                  branchId: '',
                ),
              ),
            AppButton(
              key: const ValueKey<String>('receipt_print'),
              label: BillingStrings.reprint.tr(),
              onPressed: () => factory.printReceipt(p!.receiptNo, copy: true),
            ),
          ],
        );
      },
    );
  }
}

const PaymentMethodEntity _unknownMethod = PaymentMethodEntity(
  id: '',
  code: '',
  kind: PaymentMethodKind.other,
  nameAr: '',
  nameEn: '',
  needsReference: false,
  sort: 0,
  isActive: false,
);
