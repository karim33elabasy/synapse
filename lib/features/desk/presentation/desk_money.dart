import 'package:dartz/dartz.dart' show Either;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/billing_strings.dart';
import 'package:synapse/core/strings/desk_strings.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/billing/domain/entities/billing_entities.dart';
import 'package:synapse/features/billing/domain/params/billing_params.dart';
import 'package:synapse/features/billing/domain/rules/money_rules.dart';
import 'package:synapse/features/billing/presentation/billing_actions.dart';
import 'package:synapse/features/billing/presentation/billing_factory.dart';
import 'package:synapse/features/billing/presentation/manager/patient_money_cubit.dart';
import 'package:synapse/features/billing/presentation/widgets/money_dialogs.dart';
import 'package:synapse/features/desk/domain/to_pay.dart';

/// Asks about money right after a patient is checked in or added (the Desk injects it, so tests
/// can replace it).
typedef DeskMoneyPrompt =
    Future<void> Function(
      BuildContext context, {
      required String contactId,
      required String? appointmentId,
    });

/// Settles one "To pay" row without leaving the Desk.
typedef DeskSettle = Future<void> Function(BuildContext context, ToPayRow row, String branchId);

/// The patient's money, once it is loaded (or what is there after two seconds).
Future<PatientMoneyState> _loaded(PatientMoneyCubit cubit) => cubit.stream
    .firstWhere((PatientMoneyState x) => x.money != null && x.methods.isNotEmpty)
    .timeout(const Duration(seconds: 2), onTimeout: () => cubit.state);

/// Runs [take]; when the cash day is not open, offers to open it and takes the same payment again.
Future<String?> _receiptOf(
  BuildContext context,
  BillingFactory f,
  Future<Either<Failure, String>> Function() take,
) async {
  Either<Failure, String> r = await take();
  final bool needsDay = r.fold((Failure x) => x is CashDayNotOpenFailure, (_) => false);
  if (needsDay && context.mounted && f.openCashDay != null && await f.openCashDay!(context)) {
    r = await take();
  }
  if (!context.mounted) {
    return null;
  }
  return r.fold((Failure e) {
    AppToast.show(context, message: e.messageKey.tr(), tone: AppTone.danger);
    return null;
  }, (String receipt) => receipt);
}

Future<void> _showReceipt(BuildContext context, BillingFactory f, String receipt) async {
  AppToast.show(
    context,
    message: BillingStrings.savedWithReceipt.tr(args: <String>[receipt]),
    tone: AppTone.success,
    actionLabel: BillingStrings.reprint.tr(),
    onAction: () => f.printReceipt(receipt, copy: true),
  );
  await f.printReceipt(receipt);
}

/// "Collect" for a patient whose visit is already billed: the collect dialog opens at once with
/// what is owed, and the receipt prints. Returns true when money was taken.
Future<bool> collectFromPatient(BuildContext context, {required String contactId}) async {
  final BillingFactory? f = readBillingFactory(context);
  if (f == null || !f.canCollect) {
    return false;
  }
  final String currency = await f.loadCurrency();
  final PatientMoneyCubit cubit = f.createPatientMoneyCubit(contactId, currency);
  try {
    final PatientMoneyState s = await _loaded(cubit);
    final PatientMoney? m = s.money;
    if (m == null || !context.mounted) {
      return false;
    }
    final MoneyEntry? e = await showMoneyEntryDialog(
      context,
      title: BillingStrings.collectTitle.tr(),
      currency: currency,
      methods: s.methods,
      open: s.open,
      creditMinor: m.balance.creditMinor,
    );
    if (e == null || !context.mounted) {
      return false;
    }
    final CollectParams params = CollectParams(
      contactId: contactId,
      amountMinor: e.amountMinor,
      methodId: e.methodId,
      reference: e.reference,
      useCreditMinor: e.useCreditMinor,
    );
    final String? receipt = await _receiptOf(context, f, () => cubit.collect(params));
    if (receipt == null || !context.mounted) {
      return false;
    }
    await _showReceipt(context, f, receipt);
    return true;
  } finally {
    await cubit.close();
  }
}

/// One click on a "To pay" row: the checkout sheet (diagnosis, services, payment, follow-up) while
/// the visit still has to be entered, the collect dialog once it is billed.
Future<void> settleToPay(BuildContext context, ToPayRow row, String branchId) async {
  final BillingFactory? f = readBillingFactory(context);
  final bool collects = row.step == ToPayStep.collect;
  if (f != null && !(collects ? f.canCollect : f.canRecord)) {
    // Say why nothing opens instead of leaving the button dead.
    AppToast.show(
      context,
      message: const NotAllowedFailure().messageKey.tr(),
      tone: AppTone.warning,
    );
    return;
  }
  if (collects) {
    await collectFromPatient(context, contactId: row.contactId);
    return;
  }
  await openRecordVisit(
    context,
    contactId: row.contactId,
    patientName: row.patientName,
    doctorId: row.doctorId,
    branchId: branchId,
    appointmentId: row.appointmentId,
  );
}

/// A walk-in pays when added. First whatever the arrival prompt covers (the visit slip, money the
/// patient already owes). Then, when the clinic takes the fee on arrival and nothing is billed for
/// this visit yet, reception may take the fee now: it is kept on the patient's account as money
/// paid ahead, and the checkout sheet uses it.
Future<void> promptWalkInMoney(
  BuildContext context, {
  required String contactId,
  required String? appointmentId,
}) async {
  await promptArrivalMoney(context, contactId: contactId, appointmentId: appointmentId);
  if (!context.mounted) {
    return;
  }
  final BillingFactory? f = readBillingFactory(context);
  if (f == null || !f.canCollect) {
    return;
  }
  final MoneySettings settings = await f.loadMoneySettings();
  if (!settings.feeDueOnArrival || !settings.askCollectOnArrival) {
    return;
  }
  final String currency = await f.loadCurrency();
  final PatientMoneyCubit cubit = f.createPatientMoneyCubit(contactId, currency);
  try {
    final PatientMoneyState s = await _loaded(cubit);
    final PatientMoney? m = s.money;
    if (m == null || !context.mounted) {
      return;
    }
    final bool billed = m.invoices.any(
      (InvoiceEntity i) => appointmentId != null && i.appointmentId == appointmentId && !i.voided,
    );
    if (billed || m.balance.creditMinor > 0) {
      // Already billed (the arrival prompt asked) or already paid ahead.
      return;
    }
    final bool take = await showAppConfirm(
      context,
      title: DeskStrings.deskWalkInFeeTitle.tr(),
      body: DeskStrings.deskWalkInFeeBody.tr(),
      confirmLabel: DeskStrings.deskWalkInFeeTake.tr(),
      cancelLabel: DeskStrings.deskWalkInFeeLater.tr(),
    );
    if (!take || !context.mounted) {
      return;
    }
    final MoneyEntry? e = await showMoneyEntryDialog(
      context,
      title: BillingStrings.depositTitle.tr(),
      currency: currency,
      methods: s.methods,
      open: const <OpenInvoice>[],
      creditMinor: 0,
      deposit: true,
    );
    if (e == null || !context.mounted) {
      return;
    }
    final DepositParams params = DepositParams(
      contactId: contactId,
      amountMinor: e.amountMinor,
      methodId: e.methodId,
      reference: e.reference,
    );
    final String? receipt = await _receiptOf(context, f, () => cubit.deposit(params));
    if (receipt != null && context.mounted) {
      await _showReceipt(context, f, receipt);
    }
  } finally {
    await cubit.close();
  }
}
