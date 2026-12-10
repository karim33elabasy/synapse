import 'package:dartz/dartz.dart' show Either;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/billing_strings.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/money_format.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/billing/domain/entities/billing_entities.dart';
import 'package:synapse/features/billing/domain/params/billing_params.dart';
import 'package:synapse/features/billing/presentation/billing_factory.dart';
import 'package:synapse/features/billing/presentation/manager/patient_money_cubit.dart';
import 'package:synapse/features/billing/presentation/manager/record_visit_cubit.dart';
import 'package:synapse/features/billing/presentation/record_visit_sheet.dart';
import 'package:synapse/features/billing/presentation/widgets/money_dialogs.dart';
import 'package:synapse/features/booking/domain/rules/follow_up_policy.dart';
import 'package:synapse/features/instalments/presentation/instalment_widgets.dart';
import 'package:synapse/features/instalments/presentation/instalments_factory.dart';

/// Opens "Record visit" for a patient: the sheet, then the receipt when something was collected.
/// Does nothing when the member may not record visits.
Future<RecordVisitResult?> openRecordVisit(
  BuildContext context, {
  required String contactId,
  required String patientName,
  required String doctorId,
  required String branchId,
  String? appointmentId,
  String? bookedItemId,
}) async {
  final BillingFactory? f = readBillingFactory(context);
  if (f == null || !f.canRecord) {
    return null;
  }
  final MoneySettings settings = await f.loadMoneySettings();
  final String currency = await f.loadCurrency();
  final String? booked =
      bookedItemId ?? (appointmentId == null ? null : await f.loadBookedItem(appointmentId));
  final CheckoutFollowUp? checkout = await f.loadCheckout?.call(doctorId, appointmentId);
  final List<RecordedService> recorded = appointmentId == null || f.loadRecorded == null
      ? const <RecordedService>[]
      : await f.loadRecorded!(appointmentId);
  if (!context.mounted) {
    return null;
  }
  final RecordVisitArgs args = RecordVisitArgs(
    contactId: contactId,
    patientName: patientName,
    doctorId: doctorId,
    branchId: branchId,
    currency: currency,
    appointmentId: appointmentId,
    bookedItemId: booked,
    checkout: checkout,
    oldDuesDefault: settings.oldDuesAtCheckout && f.canCollect,
    recorded: recorded,
  );
  RecordVisitCubit? made;
  final RecordVisitResult? r = await showRecordVisitSheet(
    context,
    createCubit: () => made = f.createRecordVisitCubit(args, settings.roundMinor),
  );
  if (r == null || !context.mounted) {
    return r;
  }
  // The next visit (specs/visit-flow Phase 3): asked on the sheet, opened once the visit is saved.
  final RecordVisitState? end = made?.state;
  Future<void> next() async {
    if (end == null || !end.bookNext || f.bookNext == null || !context.mounted) {
      return;
    }
    final bool granted = (made?.asksFollowUp ?? false) && end.followUp != FollowUpChoice.none;
    final bool auto =
        checkout != null && checkout.asks && checkout.policy.mode == FollowUpMode.auto;
    await f.bookNext!(
      context,
      contactId: contactId,
      doctorId: doctorId,
      followUpDays: granted ? end.followUpDays : (auto ? checkout.policy.days : null),
    );
  }

  final String? receipt = r.receiptNo;
  if (receipt == null) {
    AppToast.show(context, message: BillingStrings.savedNoReceipt.tr(), tone: AppTone.success);
    await next();
    return r;
  }
  AppToast.show(
    context,
    message: BillingStrings.savedWithReceipt.tr(args: <String>[receipt]),
    tone: AppTone.success,
    actionLabel: BillingStrings.reprint.tr(),
    onAction: () => f.printReceipt(receipt),
  );
  for (int i = 0; i < settings.copies; i++) {
    await f.printReceipt(receipt, copy: i > 0);
  }
  await next();
  return r;
}

/// Prints the visit slip of an appointment (the owner can also turn this on for every arrival).
Future<void> printVisitSlip(BuildContext context, String appointmentId) async {
  final BillingFactory? f = readBillingFactory(context);
  if (f != null) {
    await f.printSlip(appointmentId);
  }
}

/// After a patient arrives: when the clinic bills on arrival (or the patient already owes money), shows
/// what is owed and lets reception collect now or leave it on the account (specs/005 US2 and US4).
Future<void> promptArrivalMoney(
  BuildContext context, {
  required String contactId,
  required String? appointmentId,
  String? doctorId,
}) async {
  final BillingFactory? f = readBillingFactory(context);
  if (f == null) {
    return;
  }
  final MoneySettings settings = await f.loadMoneySettings();
  if (settings.printSlipOnArrival && appointmentId != null) {
    await f.printSlip(appointmentId);
  }
  if (!f.canCollect) {
    return;
  }
  final String currency = await f.loadCurrency();
  final PatientMoneyCubit cubit = f.createPatientMoneyCubit(contactId, currency);
  try {
    final PatientMoneyState s = await cubit.stream
        .firstWhere((PatientMoneyState x) => x.money != null && x.methods.isNotEmpty)
        .timeout(const Duration(seconds: 2), onTimeout: () => cubit.state);
    final PatientMoney? m = s.money;
    if (m == null || !context.mounted) {
      return;
    }
    // Later instalments of a plan are not asked for at the door (specs/032 §D): only what is due.
    final InstalmentsFactory? plans = context.mounted ? readInstalmentsFactory(context) : null;
    final int later = plans == null ? 0 : await notYetDueMinor(plans, contactId);
    final int owed = m.balance.oweMinor - later;
    if (owed <= 0 || !context.mounted) {
      return;
    }
    final int thisVisit = m.invoices
        .where((InvoiceEntity i) => appointmentId != null && i.appointmentId == appointmentId)
        .fold<int>(0, (int a, InvoiceEntity i) => a + i.owedMinor);
    final bool billedNow =
        settings.feeDueOnArrival && settings.askCollectOnArrival && thisVisit > 0;
    if (!billedNow && owed <= thisVisit) {
      return;
    }
    await f.recordReminder?.call(contactId, owed, appointmentId);
    if (!context.mounted) {
      return;
    }
    final CurrencyCode cur = CurrencyCode.of(currency);
    final String shown = MoneyFormat.amount(Money(owed, cur));
    // The same words as the checkout strip: what today's visit costs and what is left from earlier visits.
    final List<InvoiceEntity> old =
        m.invoices
            .where(
              (InvoiceEntity i) =>
                  !i.voided &&
                  i.owedMinor > 0 &&
                  (appointmentId == null || i.appointmentId != appointmentId),
            )
            .toList()
          ..sort((InvoiceEntity a, InvoiceEntity b) => a.issuedAt.compareTo(b.issuedAt));
    final int oldMinor = old.fold<int>(0, (int a, InvoiceEntity i) => a + i.owedMinor);
    final String body = <String>[
      if (thisVisit > 0)
        BillingStrings.arrivalToday.tr(args: <String>[MoneyFormat.amount(Money(thisVisit, cur))]),
      if (old.isNotEmpty)
        oldDuesMessage(
          owedMinor: oldMinor,
          bills: old.length,
          oldest: old.first.issuedAt,
          cur: cur,
          languageCode: context.locale.languageCode,
        ),
      BillingStrings.arrivalOwesBody.tr(),
    ].join('\n');
    final bool collect = await showAppConfirm(
      context,
      title: BillingStrings.patientOwes.tr(args: <String>[shown]),
      body: body,
      confirmLabel: BillingStrings.collectNow.tr(),
      cancelLabel: BillingStrings.notYet.tr(),
    );
    if (!collect || !context.mounted) {
      return;
    }
    final MoneyEntry? e = await showMoneyEntryDialog(
      context,
      title: BillingStrings.collectTitle.tr(),
      currency: currency,
      methods: s.methods,
      open: s.open,
      creditMinor: m.balance.creditMinor,
      initialMinor: later > 0 ? owed : null,
    );
    if (e == null) {
      return;
    }
    final CollectParams params = CollectParams(
      contactId: contactId,
      amountMinor: e.amountMinor,
      methodId: e.methodId,
      reference: e.reference,
      useCreditMinor: e.useCreditMinor,
    );
    Either<Failure, String> r = await cubit.collect(params);
    // No cash day open: offer to open it, then take the same payment again (nothing typed is lost).
    final bool needsDay = r.fold((Failure x) => x is CashDayNotOpenFailure, (_) => false);
    if (needsDay && context.mounted && f.openCashDay != null && await f.openCashDay!(context)) {
      r = await cubit.collect(params);
    }
    final String? receipt = r.fold((_) => null, (String x) => x);
    if (receipt != null) {
      await f.printReceipt(receipt);
    } else if (context.mounted) {
      // Never silent (QA fix B, F20): the payment was not taken, say why.
      final Failure? failure = r.fold((Failure x) => x, (_) => null);
      if (failure != null) {
        AppToast.show(context, message: failure.messageKey.tr(), tone: AppTone.warning);
      }
    }
  } finally {
    await cubit.close();
  }
}
