import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/features/instalments/data/instalments_datasource.dart';
import 'package:synapse/features/instalments/domain/instalments.dart';

/// An unpaid invoice a plan can be put on.
class SplittableInvoice {
  const SplittableInvoice({
    required this.id,
    required this.number,
    required this.totalMinor,
    required this.owedMinor,
  });

  final String id;
  final String number;
  final int totalMinor;
  final int owedMinor;
}

/// What the instalment screens need from the app (provided by the shell; null in tests of other screens).
class InstalmentsFactory {
  const InstalmentsFactory({
    required this.data,
    required this.currency,
    required this.today,
    required this.canSee,
    required this.canEdit,
    required this.canCollect,
    required this.collect,
    required this.openInvoices,
    this.printAgreement,
    this.call,
    this.whatsapp,
    this.recordReminder,
    this.openPatient,
    this.weekStart = DateTime.saturday,
    this.canSetEarningMode = false,
  });

  /// The owner or doctors.manage: may choose how the doctor earns on an agreement (specs/032 §E).
  final bool canSetEarningMode;

  final InstalmentsDatasource data;
  final Future<String> Function() currency;
  final DateTime Function() today;

  /// Roles whose PC holds the payments (billing.collect, billing.review, reports.view): figures are never
  /// worked out from part of the rows.
  final bool canSee;

  /// billing.collect or billing.issue, and the licence allows writing.
  final bool canEdit;
  final bool canCollect;

  /// Opens the collect dialog for [contactId] on [invoiceId] starting with [amountMinor]; true when money was
  /// taken. [scheduleId] and [scheduleSeq] name the agreement and its first open instalment: the money is linked
  /// to it (QA2 F53).
  final Future<bool> Function(
    BuildContext context, {
    required String contactId,
    String? invoiceId,
    int? amountMinor,
    String? scheduleId,
    int? scheduleSeq,
    DateTime? dueOn,
  })
  collect;

  /// The person's unpaid invoices with no live plan.
  final Future<List<SplittableInvoice>> Function(String contactId) openInvoices;

  final Future<void> Function(InstalmentPlan plan)? printAgreement;

  /// `tel:` for [phone].
  final Future<void> Function(String phone)? call;

  /// Opens WhatsApp Web with [text] for [phone] (sent by hand: nothing is sent by the app).
  final Future<void> Function(String phone, String text)? whatsapp;

  /// Notes the reminder on the person's history (the `balance_reminded` event the flows can react to).
  final Future<void> Function(String contactId, int owedMinor)? recordReminder;
  final void Function(BuildContext context, String contactId)? openPatient;
  final int weekStart;

  /// The last day of the clinic week that holds [day].
  DateTime weekEnd(DateTime day) {
    final DateTime d = InstalmentDates.day(day);
    final int start = weekStart;
    final int sinceStart = (d.weekday - start + 7) % 7;
    return d.add(Duration(days: 6 - sinceStart));
  }
}

InstalmentsFactory? readInstalmentsFactory(BuildContext context) {
  try {
    return RepositoryProvider.of<InstalmentsFactory>(context);
  } on FlutterError {
    return null;
  } on ProviderNotFoundException {
    return null;
  }
}
