import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/doctor_pay/domain/entities/doctor_money.dart';
import 'package:synapse/features/doctor_pay/domain/entities/earning.dart';
import 'package:synapse/features/doctor_pay/domain/entities/pay_plan.dart';
import 'package:synapse/features/doctor_pay/domain/rules/pay_inputs.dart';
import 'package:synapse/features/doctor_pay/domain/rules/statement_inputs.dart';

/// Which rows to read: one doctor (or all when null), up to [toDay] and from [fromDay] (or from
/// the beginning when null, which a statement needs for its opening balance).
class PayRange extends Equatable {
  const PayRange({required this.toDay, this.doctorId, this.fromDay});

  final String? doctorId;
  final String? fromDay;
  final String toDay;

  @override
  List<Object?> get props => <Object?>[doctorId, fromDay, toDay];
}

/// Every stored row a statement (or all doctors' balances) is built from.
class PayLedger extends Equatable {
  const PayLedger({
    required this.plans,
    required this.rules,
    required this.earnings,
    required this.money,
    required this.shifts,
    this.owed = const <OwedLine>[],
    this.caseDues = CaseDues.none,
  });

  final List<PayPlan> plans;
  final List<PayRule> rules;
  final List<Earning> earnings;
  final List<DoctorMoney> money;
  final List<ShiftWorked> shifts;

  /// Lines patients still owe on (for "still to come").
  final List<OwedLine> owed;

  /// Long-treatment dues still to come (specs/032 §E).
  final CaseDues caseDues;

  @override
  List<Object?> get props => <Object?>[plans, rules, earnings, money, shifts, owed, caseDues];
}

/// A shift mark to write (the repository makes its deterministic id).
class ShiftMarkParams extends Equatable {
  const ShiftMarkParams({
    required this.doctorId,
    required this.branchId,
    required this.date,
    required this.how,
    this.periodId,
  });

  final String doctorId;
  final String branchId;

  /// `yyyy-MM-dd`.
  final String date;
  final String? periodId;
  final ShiftHow how;

  @override
  List<Object?> get props => <Object?>[doctorId, branchId, date, periodId, how];
}

abstract class DoctorPayRepo {
  /// Every version of [doctorId]'s plan, newest first.
  Stream<Either<Failure, List<PayPlan>>> watchPlans(String doctorId);

  /// The rules of every version of [doctorId]'s plan.
  Stream<Either<Failure, List<PayRule>>> watchRules(String doctorId);

  Stream<Either<Failure, List<Earning>>> watchEarnings(PayRange range);

  Stream<Either<Failure, List<DoctorMoney>>> watchMoney(PayRange range);

  Stream<Either<Failure, List<ShiftWorked>>> watchShifts(PayRange range);

  /// The day of [doctorId]'s last payout (`yyyy-MM-dd`), or null. A plan version may not start on
  /// or before it.
  Stream<Either<Failure, String?>> watchLastPayout(String doctorId);

  Future<Either<Failure, String?>> lastPayout(String doctorId);

  /// Everything a statement needs, live (one doctor, or every doctor when [PayRange.doctorId] is
  /// null).
  Stream<Either<Failure, PayLedger>> watchLedger(PayRange range);

  Future<Either<Failure, Unit>> savePlan(PayPlan plan);

  Future<Either<Failure, Unit>> saveRule(PayRule rule);

  Future<Either<Failure, Unit>> removeRule(String ruleId);

  /// Writes (or brings back) a shift mark; returns its deterministic id.
  Future<Either<Failure, String>> markShift(ShiftMarkParams params);

  /// Undoes a manual mark (the same day only; the use case checks it).
  Future<Either<Failure, Unit>> undoShift(String shiftId);

  /// Inserts one payout, advance or adjustment (insert-only).
  Future<Either<Failure, String>> recordMoney(DoctorMoney row);

  /// Inserts earning rows; a row whose id is already there is skipped.
  Future<Either<Failure, int>> writeEarnings(List<Earning> rows);
}
