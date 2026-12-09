import 'package:equatable/equatable.dart';
import 'package:synapse/features/doctor_pay/domain/entities/doctor_money.dart';
import 'package:synapse/features/doctor_pay/domain/entities/earning.dart';
import 'package:synapse/features/doctor_pay/domain/entities/pay_plan.dart';

/// The kind of one statement line (each has its own icon and colour on screen).
enum StatementLineKind {
  /// A share of a payment, credit use or invoice (production), or a backfilled one.
  share,

  /// A treatment-plan step done (on_step), specs/032 §E.
  stepPay,

  /// A fixed fee (per step or per case: an outside doctor), specs/032 §E.
  fixedFee,

  /// A share taken back by a refund or a void.
  takeBack,

  /// A linked lab bill correcting the estimated cost (with the bill).
  costAdjust,

  /// The fixed amount for the shifts attended on a day.
  shiftFixed,

  /// The fixed amount for a day attended.
  dayFixed,

  /// The month's fixed amount (salary), for the days of the month inside the statement.
  monthFixed,

  /// What a guarantee adds when the work earned less ("the higher of").
  guaranteeTopUp,

  /// A target plan's percent of what came in above the month target, on the month's last day
  /// (review C item 20). [StatementLine.count] = what came in, [StatementLine.ofCount] = the target.
  targetCommission,
  adjustment,
  payout,
  advance,

  /// An advance taken back from the month's earnings. It moves money from "advance left" to the
  /// doctor's due; it does not change the balance.
  advanceRecovery,

  /// A payout, advance or adjustment reversed (with its reason).
  reversal,
}

/// One line of a statement. [amountMinor] is its effect on the balance (what the clinic owes the
/// doctor); [runningMinor] is the balance after it.
class StatementLine extends Equatable {
  const StatementLine({
    required this.date,
    required this.kind,
    required this.amountMinor,
    required this.runningMinor,
    this.earning,
    this.money,
    this.count = 0,
    this.ofCount = 0,
    this.withholdingMinor = 0,
    this.recoveredMinor = 0,
  });

  /// `yyyy-MM-dd`.
  final String date;
  final StatementLineKind kind;
  final int amountMinor;
  final int runningMinor;

  /// The stored row behind a share, take-back or cost line.
  final Earning? earning;

  /// The stored row behind a payout, advance, adjustment or reversal.
  final DoctorMoney? money;

  /// Shifts on the day (shift lines), or days counted of [ofCount] (month lines).
  final int count;
  final int ofCount;

  /// Payout lines: the part withheld (negative on a reversed payout).
  final int withholdingMinor;

  /// Recovery lines: the advance taken back.
  final int recoveredMinor;

  @override
  List<Object?> get props => <Object?>[
    date,
    kind,
    amountMinor,
    runningMinor,
    earning,
    money,
    count,
    ofCount,
    withholdingMinor,
    recoveredMinor,
  ];
}

/// A doctor's statement for a period (specs/015 US4).
///
/// - [closingMinor] = [openingMinor] + the sum of the lines' amounts: shares, take-backs, cost
///   adjustments, fixed parts and guarantee top-ups, ± adjustments, − payouts, − advances.
/// - An advance makes the balance negative; [advanceLeftMinor] is what is still to be taken back.
/// - [dueMinor] = [closingMinor] + [advanceLeftMinor]: what may be paid now, after this period's
///   recoveries.
class Statement extends Equatable {
  const Statement({
    required this.doctorId,
    required this.fromDay,
    required this.toDay,
    required this.openingMinor,
    required this.closingMinor,
    required this.lines,
    this.sharesMinor = 0,
    this.fixedMinor = 0,
    this.topUpMinor = 0,
    this.adjustmentsMinor = 0,
    this.payoutsMinor = 0,
    this.withheldMinor = 0,
    this.advancesMinor = 0,
    this.recoveredMinor = 0,
    this.advanceLeftOpeningMinor = 0,
    this.advanceLeftMinor = 0,
    this.stillToComeMinor = 0,
    this.stepsMinor = 0,
    this.feesMinor = 0,
    this.instalmentsToComeMinor = 0,
    this.stepsToComeMinor = 0,
    this.feesToComeMinor = 0,
    this.planIds = const <String>[],
    this.targetReachedMinor = 0,
    this.targetMinor = 0,
  });

  /// For a target plan: what came in so far this month (the share base) and the month target.
  final int targetReachedMinor;
  final int targetMinor;

  final String doctorId;
  final String fromDay;
  final String toDay;
  final int openingMinor;
  final int closingMinor;
  final List<StatementLine> lines;

  /// Shares, take-backs and cost adjustments of the period.
  final int sharesMinor;

  /// Shift, day and month fixed parts.
  final int fixedMinor;
  final int topUpMinor;

  /// Adjustments, net of their reversals.
  final int adjustmentsMinor;

  /// Payouts (gross), net of their reversals.
  final int payoutsMinor;
  final int withheldMinor;

  /// Advances given, net of their reversals.
  final int advancesMinor;
  final int recoveredMinor;
  final int advanceLeftOpeningMinor;
  final int advanceLeftMinor;

  /// What patients still owe on this doctor's lines, worked out at the plan rate.
  final int stillToComeMinor;

  /// Earned in the period for steps done (on_step) and as fixed fees.
  final int stepsMinor;
  final int feesMinor;

  /// Part of [stillToComeMinor] from unpaid instalments of long treatments.
  final int instalmentsToComeMinor;

  /// Still to come for steps not done yet, and fixed fees not earned yet (not in [stillToComeMinor]).
  final int stepsToComeMinor;
  final int feesToComeMinor;

  /// The plan versions used by the period's lines.
  final List<String> planIds;

  int get dueMinor => closingMinor + advanceLeftMinor;

  @override
  List<Object?> get props => <Object?>[
    doctorId,
    fromDay,
    toDay,
    openingMinor,
    closingMinor,
    lines,
    sharesMinor,
    fixedMinor,
    topUpMinor,
    adjustmentsMinor,
    payoutsMinor,
    withheldMinor,
    advancesMinor,
    recoveredMinor,
    advanceLeftOpeningMinor,
    advanceLeftMinor,
    stillToComeMinor,
    stepsMinor,
    feesMinor,
    instalmentsToComeMinor,
    stepsToComeMinor,
    feesToComeMinor,
    planIds,
    targetReachedMinor,
    targetMinor,
  ];
}

/// One doctor's position on a day (the Money tab's cards).
class DoctorBalance extends Equatable {
  const DoctorBalance({
    required this.doctorId,
    required this.balanceMinor,
    required this.advanceLeftMinor,
    required this.earnedTodayMinor,
    this.payEvery = PayEvery.onRequest,
    this.payDay,
  });

  /// The plan in force: when reception pays this doctor (review C item 20).
  final PayEvery payEvery;
  final int? payDay;

  /// Reception is offered a payout on the desk (not for a monthly doctor: a pay order does).
  bool get paidAtDesk => payEvery != PayEvery.month;

  final String doctorId;

  /// What the clinic owes the doctor (negative while an advance is outstanding).
  final int balanceMinor;
  final int advanceLeftMinor;

  /// What the day's lines added (shares, fixed parts, top-ups).
  final int earnedTodayMinor;

  /// What may be paid now.
  int get dueMinor => balanceMinor + advanceLeftMinor;

  @override
  List<Object?> get props => <Object?>[
    doctorId,
    balanceMinor,
    advanceLeftMinor,
    earnedTodayMinor,
    payEvery,
    payDay,
  ];
}
