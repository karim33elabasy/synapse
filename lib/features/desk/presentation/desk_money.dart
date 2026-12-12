import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/billing_strings.dart';
import 'package:synapse/core/strings/instalment_strings.dart';
import 'package:synapse/core/utils/date_input.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/billing/domain/entities/billing_entities.dart';
import 'package:synapse/features/billing/domain/params/billing_params.dart';
import 'package:synapse/features/billing/domain/rules/money_rules.dart';
import 'package:synapse/features/billing/presentation/billing_actions.dart';
import 'package:synapse/features/billing/presentation/billing_factory.dart';
import 'package:synapse/features/billing/presentation/manager/patient_money_cubit.dart';
import 'package:synapse/features/billing/presentation/widgets/money_dialogs.dart';
import 'package:synapse/features/desk/domain/to_pay.dart';
import 'package:synapse/features/queue/presentation/queue_money.dart';

export 'package:synapse/features/queue/presentation/queue_money.dart'
    show MoneyPrompt, promptWalkInMoney;

/// Asks about money right after a patient is checked in or added (the Desk injects it, so tests
/// can replace it). The Queue tab and the F4 walk-in use the same prompts.
typedef DeskMoneyPrompt = MoneyPrompt;

/// Settles one "To pay" row without leaving the Desk.
typedef DeskSettle = Future<void> Function(BuildContext context, ToPayRow row, String branchId);

/// "Collect" for a patient whose visit is already billed: the collect dialog opens at once with
/// what is owed, and the receipt prints. Returns true when money was taken.
///
/// With [invoiceId] (an instalment agreement's invoice) the payment goes on that invoice and the dialog starts
/// with [amountMinor] (the instalment); what is paid above it becomes credit as usual.
///
/// With [scheduleId] (QA2 F53) the money pays THAT agreement's instalments from [scheduleSeq] on: it is linked to
/// them, goes on the agreement's invoice when it has one, and is otherwise a deposit linked to the agreement. It is
/// never allocated to another invoice, and an instalment already collected takes nothing again.
Future<bool> collectFromPatient(
  BuildContext context, {
  required String contactId,
  String? invoiceId,
  int? amountMinor,
  String? scheduleId,
  int? scheduleSeq,
  DateTime? dueOn,
}) async {
  final BillingFactory? f = readBillingFactory(context);
  if (f == null || !f.canCollect) {
    return false;
  }
  final String currency = await f.loadCurrency();
  final PatientMoneyCubit cubit = f.createPatientMoneyCubit(contactId, currency);
  try {
    final PatientMoneyState s = await loadedMoney(cubit);
    final PatientMoney? m = s.money;
    if (m == null || !context.mounted) {
      return false;
    }
    final MoneyEntry? e = await showMoneyEntryDialog(
      context,
      title: BillingStrings.collectTitle.tr(),
      currency: currency,
      methods: s.methods,
      open: invoiceId == null && scheduleId == null
          ? s.open
          : <OpenInvoice>[
              for (final OpenInvoice o in s.open)
                if (o.id == invoiceId) o,
            ],
      creditMinor: invoiceId == null && scheduleId != null ? 0 : m.balance.creditMinor,
      initialMinor: amountMinor,
      instalmentNote: scheduleId == null
          ? null
          : (dueOn == null ? InstalmentStrings.collectFor : InstalmentStrings.collectForDue).tr(
              args: <String>[if (dueOn != null) DateInput.format(dueOn)],
            ),
      instalmentMinor: scheduleId == null ? null : amountMinor,
    );
    if (e == null || !context.mounted) {
      return false;
    }
    final CollectParams params = CollectParams(
      contactId: contactId,
      invoiceId: s.open.any((OpenInvoice o) => o.id == invoiceId) ? invoiceId : null,
      amountMinor: e.amountMinor,
      methodId: e.methodId,
      reference: e.reference,
      useCreditMinor: e.useCreditMinor,
      scheduleId: scheduleId,
      scheduleSeq: scheduleSeq,
    );
    final String? receipt = await receiptOf(context, f, () => cubit.collect(params));
    if (receipt == null || !context.mounted) {
      return false;
    }
    await showReceipt(context, f, receipt);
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
