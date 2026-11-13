import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:synapse/core/strings/billing_strings.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/billing/domain/entities/billing_entities.dart';
import 'package:synapse/features/billing/domain/params/billing_params.dart';
import 'package:synapse/features/billing/presentation/billing_factory.dart';
import 'package:synapse/features/billing/presentation/manager/record_visit_cubit.dart';
import 'package:synapse/features/billing/presentation/record_visit_sheet.dart';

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
  );
  final RecordVisitResult? r = await showRecordVisitSheet(
    context,
    createCubit: () => f.createRecordVisitCubit(args, settings.roundMinor),
  );
  if (r == null || !context.mounted) {
    return r;
  }
  final String? receipt = r.receiptNo;
  if (receipt == null) {
    AppToast.show(context, message: BillingStrings.savedNoReceipt.tr(), tone: AppTone.success);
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
  return r;
}
