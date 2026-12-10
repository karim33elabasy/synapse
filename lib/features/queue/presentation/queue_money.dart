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
import 'package:synapse/features/booking/domain/rules/follow_up_policy.dart';

/// The money step right after a patient is checked in or a walk-in is added. The Desk, the Queue
/// tab and the F4 walk-in all run these same prompts, so the money is asked the same way from
/// every screen.
typedef MoneyPrompt =
    Future<void> Function(
      BuildContext context, {
      required String contactId,
      required String? appointmentId,
      String? doctorId,
    });

/// The patient's money, once it is loaded (or what is there after two seconds).
Future<PatientMoneyState> loadedMoney(PatientMoneyCubit cubit) => cubit.stream
    .firstWhere((PatientMoneyState x) => x.money != null && x.methods.isNotEmpty)
    .timeout(const Duration(seconds: 2), onTimeout: () => cubit.state);

/// Runs [take]; when the cash day is not open, offers to open it and takes the same payment again.
Future<String?> receiptOf(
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

/// Shows the receipt toast and prints it.
Future<void> showReceipt(BuildContext context, BillingFactory f, String receipt) async {
  AppToast.show(
    context,
    message: BillingStrings.savedWithReceipt.tr(args: <String>[receipt]),
    tone: AppTone.success,
    actionLabel: BillingStrings.reprint.tr(),
    onAction: () => f.printReceipt(receipt, copy: true),
  );
  await f.printReceipt(receipt);
}

/// A walk-in pays when added. First whatever the arrival prompt covers (the visit slip, money the
/// patient already owes). Then, when the clinic takes the fee on arrival and nothing is billed for
/// this visit yet, reception may take the fee now: it is kept on the patient's account as money
/// paid ahead, and the checkout sheet uses it.
Future<void> promptWalkInMoney(
  BuildContext context, {
  required String contactId,
  required String? appointmentId,
  String? doctorId,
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
    final PatientMoneyState s = await loadedMoney(cubit);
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
    // A free follow-up costs nothing today: no money paid ahead is asked for.
    if (doctorId != null && appointmentId != null) {
      final CheckoutFollowUp? co = await f.loadCheckout?.call(doctorId, appointmentId);
      if ((co?.isFreeFollowUp ?? false) || !context.mounted) {
        return;
      }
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
      appointmentId: appointmentId,
    );
    final String? receipt = await receiptOf(context, f, () => cubit.deposit(params));
    if (receipt != null && context.mounted) {
      await showReceipt(context, f, receipt);
    }
  } finally {
    await cubit.close();
  }
}
