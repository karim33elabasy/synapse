import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/region/clinic_rules.dart';
import 'package:synapse/features/doctor_pay/domain/entities/doctor_money.dart';
import 'package:synapse/features/doctor_pay/domain/entities/pay_order.dart';
import 'package:synapse/features/doctor_pay/domain/entities/pay_plan.dart';
import 'package:synapse/features/doctor_pay/domain/entities/statement.dart';
import 'package:synapse/features/doctor_pay/presentation/manager/money_cubit.dart';
import 'package:synapse/features/doctor_pay/presentation/manager/payout_cubit.dart';
import 'package:synapse/features/doctor_pay/presentation/manager/statement_cubit.dart';

/// How a document is printed: the paper, the language and whether it is saved as a file.
class PayPrintOptions {
  const PayPrintOptions({required this.language, this.a4 = true, this.save = false});

  /// `ar` or `en`.
  final String language;

  /// A4, else the receipt roll (80 mm).
  final bool a4;

  /// Saves a PDF file instead of opening the print dialog.
  final bool save;
}

/// Asks a manager to approve an advance (slice 007): the approval id, or null when it waits.
typedef AskAdvanceApproval =
    Future<String?> Function(
      BuildContext context, {
      required String advanceId,
      required String branchId,
      required int amountMinor,
      required String summary,
    });

/// Everything doctor pay screens need from the route (specs/015 US3–US5). The route builds it once
/// per frame; screens read it with [readDoctorPayFactory].
class DoctorPayFactory {
  const DoctorPayFactory({
    required this.canPay,
    required this.canManage,
    required this.canOversee,
    required this.canMarkShift,
    required this.memberId,
    required this.branchId,
    required this.today,
    required this.currency,
    required this.adjustReasons,
    required this.doctorName,
    required this.createMoneyCubit,
    required this.createPayoutCubit,
    required this.createStatementCubit,
    required this.watchDues,
    required this.watchTodayShifts,
    required this.watchPlans,
    required this.markArrived,
    required this.undoArrived,
    required this.record,
    required this.printSlip,
    required this.printStatement,
    this.canSeeEarnings = true,
    this.canSendOrders = false,
    this.watchOrders,
    this.sendOrders,
    this.markOrderPaid,
    this.monthEndDues,
    this.askApproval,
    this.openCashDay,
    this.openDrawer,
    this.exportStatementExcel,
  });

  /// `doctors.pay` (or the owner), with a licence that writes.
  final bool canPay;

  /// `doctors.earnings`, `doctors.manage` or `reports.view` (or the owner): every doctor's share, earnings and
  /// balance. Without it the Money tab lists only "To pay today" (open pay orders) and a payout is made against
  /// one of them.
  final bool canSeeEarnings;

  /// `doctors.manage` (or the owner): advances without approval, adjustments, reversals.
  final bool canManage;

  /// `cash.oversee` (or the owner): accounts other than this PC's drawer.
  final bool canOversee;

  /// `doctors.pay` or `queue.manage`: "Doctor arrived" on the desk.
  final bool canMarkShift;
  final String? memberId;

  /// This PC's branch: the branch of the rows written here.
  final String branchId;

  /// The clinic day now (`yyyy-MM-dd`).
  final String Function() today;

  /// The clinic's currency code.
  final String currency;

  /// The clinic's `doctor_adjust` reasons.
  final List<Reason> adjustReasons;
  final Future<String> Function(String doctorId) doctorName;
  final MoneyCubit Function() createMoneyCubit;

  ///
  /// [orderMinor] is the pay order being paid; a member who cannot see earnings pays against it.
  final PayoutCubit Function(String doctorId, {bool advance, int? orderMinor}) createPayoutCubit;
  final StatementCubit Function(String doctorId, {String? from, String? to}) createStatementCubit;

  /// What may be paid now and when, per doctor (only doctors with a plan or rows).
  final Stream<Map<String, DoctorBalance>> Function() watchDues;

  /// `doctors.pay_orders`: month-end settlement (review C item 20).
  final bool canSendOrders;

  /// Open pay orders for reception.
  final Stream<List<PayOrder>> Function()? watchOrders;
  final Future<void> Function(List<PayOrder> orders)? sendOrders;
  final Future<void> Function(String orderId, String moneyId)? markOrderPaid;

  /// Every doctor's balance on a day (`yyyy-MM-dd`): what a month-end order would pay.
  final Future<List<DoctorBalance>> Function(String day)? monthEndDues;

  /// Today's shift marks of every doctor (for "Doctor arrived" and its Undo).
  final Stream<List<ShiftWorked>> Function() watchTodayShifts;

  /// Every version of a doctor's plan, newest first.
  final Stream<List<PayPlan>> Function(String doctorId) watchPlans;

  /// "Doctor arrived" now; false when it could not be marked.
  final Future<bool> Function(String doctorId) markArrived;

  /// Undoes a manual mark of today.
  final Future<bool> Function(ShiftWorked shift) undoArrived;

  /// Inserts one money row (adjustments and reversals); a failure's message key, or null.
  final Future<String?> Function(DoctorMoney row) record;
  final Future<bool> Function(BuildContext context, PayoutSaved saved, PayPrintOptions options)
  printSlip;
  final Future<bool> Function(BuildContext context, Statement statement, PayPrintOptions options)
  printStatement;

  /// Turns an advance by a member without `doctors.manage` into a request; null offers none.
  final AskAdvanceApproval? askApproval;

  /// Opens this PC's cash day; null when the member may not.
  final Future<void> Function(BuildContext context)? openCashDay;

  /// This PC's open cash day and its drawer account, or null (a drawer reversal needs it).
  final Future<({String dayId, String accountId})?> Function()? openDrawer;

  /// The statement's Excel export (T038, the Reports slice's workbook writer); null hides the
  /// button until it is wired.
  final Future<void> Function(BuildContext context, Statement statement)? exportStatementExcel;
}

/// The factory the route provides, or null (tests of one screen, or no session).
DoctorPayFactory? readDoctorPayFactory(BuildContext context) {
  try {
    return RepositoryProvider.of<DoctorPayFactory>(context);
  } on FlutterError {
    return null;
  }
}
