import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/approvals/presentation/ask_approval.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/billing/domain/entities/billing_entities.dart';
import 'package:synapse/features/billing/presentation/manager/patient_money_cubit.dart';
import 'package:synapse/features/billing/presentation/manager/record_visit_cubit.dart';
import 'package:synapse/features/booking/domain/rules/follow_up_policy.dart';

/// What the money screens need from the route: who may do what, and how to build their logic.
class BillingFactory {
  const BillingFactory({
    required this.createRecordVisitCubit,
    required this.createPatientMoneyCubit,
    required this.loadMoneySettings,
    required this.loadCurrency,
    required this.loadBookedItem,
    required this.printReceipt,
    required this.printSlip,
    this.openCashDay,
    this.isCashDayOpen,
    this.drawerExpectedMinor,
    this.isOwner = false,
    this.recordReminder,
    this.loadCheckout,
    this.loadRecorded,
    this.bookNext,
    this.watchPatientDiagnoses,
    this.canRecord = false,
    this.canCollect = false,
    this.canVoid = false,
    this.canRefund = false,
    this.approvals,
    this.moneySteps,
    this.cancelVisit,
  });

  final PatientMoneyCubit Function(String contactId, String currency) createPatientMoneyCubit;

  /// [roundMinor] is the clinic's rounding step, read when the sheet opens.
  final RecordVisitCubit Function(RecordVisitArgs args, int roundMinor) createRecordVisitCubit;

  final Future<MoneySettings> Function() loadMoneySettings;

  /// The diagnoses on the patient's past visits (profile). Null hides the card.
  final Stream<List<PatientDiagnosis>> Function(String contactId)? watchPatientDiagnoses;

  /// The doctor's follow-up rule and specialty for checkout. Null hides the follow-up block.
  final Future<CheckoutFollowUp?> Function(String doctorId, String? appointmentId)? loadCheckout;

  /// Opens the book sheet for the next visit: the patient and doctor are filled in; [followUpDays] is set
  /// when the doctor gave a follow-up (the day starts at today plus the days).
  final Future<void> Function(
    BuildContext context, {
    required String contactId,
    required String doctorId,
    int? followUpDays,
  })?
  bookNext;
  final Future<String> Function() loadCurrency;

  /// The service booked for an appointment (null for a walk-in).
  final Future<String?> Function(String appointmentId) loadBookedItem;

  /// The services the doctor already recorded on the appointment's visit (null: not known here).
  final Future<List<RecordedService>> Function(String appointmentId)? loadRecorded;

  /// Builds the receipt of the number and sends it to the print dialog. False when it could not.
  final Future<bool> Function(String receiptNo, {bool copy}) printReceipt;

  /// Builds the visit slip of an appointment and sends it to the print dialog.
  final Future<bool> Function(String appointmentId) printSlip;

  /// Opens the cash day (slice 006); true when it was opened. Null when the member may not.
  final Future<bool> Function(BuildContext context)? openCashDay;

  /// Whether this PC's cash day is open now (QA fix B, F20): the collect sheet says so before the amount is typed
  /// when cash is picked. Null: unknown, the sheet does not warn (the save is still refused with the reason).
  final Future<bool> Function()? isCashDayOpen;

  /// The expected cash of this PC's open cash day (QA2 F58): a cash refund above it is blocked, the sheet says what
  /// the drawer holds. Null: unknown (no check on the sheet; the write still refuses).
  final Future<int?> Function()? drawerExpectedMinor;

  /// The owner (role key owner): a method with no destination account only warns; for anyone else it blocks
  /// ("Ask the owner to choose where this money goes", QA fix B, F12).
  final bool isOwner;

  /// Writes the "balance reminded" history entry (slice 006).
  final Future<void> Function(String contactId, int owedMinor, String? appointmentId)?
  recordReminder;

  /// `visits.record`.
  final bool canRecord;

  /// `billing.collect`.
  final bool canCollect;

  /// `billing.void`.
  final bool canVoid;

  /// `billing.refund`.
  final bool canRefund;

  /// Cancels a visit recorded in error (online, `billing.void`); null when this member may not. Answers the failure,
  /// or null when it went through.
  final Future<Failure?> Function(String visitId, String reason)? cancelVisit;

  /// Turns a refused void, refund or discount into a manager's approval (T043); null when the
  /// route offers none (tests of one screen, or no member).
  final ApprovalAsker? approvals;

  /// The patient's money kept for a manager after a doctor change ("Finish now"), shown on the
  /// money screen. Null shows nothing.
  final Widget Function(String contactId)? moneySteps;
}

/// The factory the route provides, or null when it does not (tests of one screen).
BillingFactory? readBillingFactory(BuildContext context) {
  try {
    return RepositoryProvider.of<BillingFactory>(context);
  } on FlutterError {
    return null;
  }
}
