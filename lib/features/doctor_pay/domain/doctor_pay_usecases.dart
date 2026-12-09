import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/doctor_pay_strings.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/doctor_pay/domain/doctor_pay_repo.dart';
import 'package:synapse/features/doctor_pay/domain/entities/doctor_money.dart';
import 'package:synapse/features/doctor_pay/domain/entities/earning.dart';
import 'package:synapse/features/doctor_pay/domain/entities/pay_plan.dart';
import 'package:synapse/features/doctor_pay/domain/entities/statement.dart';
import 'package:synapse/features/doctor_pay/domain/rules/doctor_pay_calculator.dart';
import 'package:synapse/features/doctor_pay/domain/rules/statement_builder.dart';

Future<Either<Failure, T>> _invalid<T>(String field, String key) =>
    Future<Either<Failure, T>>.value(
      Left<Failure, T>(ValidationFailure(field: field, messageKey: key)),
    );

class WatchPayPlansUsecase extends StreamUsecase<List<PayPlan>, String> {
  const WatchPayPlansUsecase({required this.repo});

  final DoctorPayRepo repo;

  @override
  Stream<Either<Failure, List<PayPlan>>> call({required String params}) => repo.watchPlans(params);
}

class WatchPayRulesUsecase extends StreamUsecase<List<PayRule>, String> {
  const WatchPayRulesUsecase({required this.repo});

  final DoctorPayRepo repo;

  @override
  Stream<Either<Failure, List<PayRule>>> call({required String params}) => repo.watchRules(params);
}

class WatchDoctorEarningsUsecase extends StreamUsecase<List<Earning>, PayRange> {
  const WatchDoctorEarningsUsecase({required this.repo});

  final DoctorPayRepo repo;

  @override
  Stream<Either<Failure, List<Earning>>> call({required PayRange params}) =>
      repo.watchEarnings(params);
}

class WatchDoctorMoneyUsecase extends StreamUsecase<List<DoctorMoney>, PayRange> {
  const WatchDoctorMoneyUsecase({required this.repo});

  final DoctorPayRepo repo;

  @override
  Stream<Either<Failure, List<DoctorMoney>>> call({required PayRange params}) =>
      repo.watchMoney(params);
}

class WatchShiftsWorkedUsecase extends StreamUsecase<List<ShiftWorked>, PayRange> {
  const WatchShiftsWorkedUsecase({required this.repo});

  final DoctorPayRepo repo;

  @override
  Stream<Either<Failure, List<ShiftWorked>>> call({required PayRange params}) =>
      repo.watchShifts(params);
}

/// The day of the doctor's last payout, the earliest a new plan version may not start on.
class WatchLastPayoutUsecase extends StreamUsecase<String?, String> {
  const WatchLastPayoutUsecase({required this.repo});

  final DoctorPayRepo repo;

  @override
  Stream<Either<Failure, String?>> call({required String params}) => repo.watchLastPayout(params);
}

class StatementParams extends Equatable {
  const StatementParams({required this.doctorId, required this.fromDay, required this.toDay});

  final String doctorId;
  final String fromDay;
  final String toDay;

  @override
  List<Object?> get props => <Object?>[doctorId, fromDay, toDay];
}

/// One doctor's statement for a period, live.
class WatchStatementUsecase extends StreamUsecase<Statement, StatementParams> {
  const WatchStatementUsecase({required this.repo, this.builder = const StatementBuilder()});

  final DoctorPayRepo repo;
  final StatementBuilder builder;

  @override
  Stream<Either<Failure, Statement>> call({required StatementParams params}) => repo
      .watchLedger(PayRange(doctorId: params.doctorId, toDay: params.toDay))
      .map(
        (Either<Failure, PayLedger> r) => r.map(
          (PayLedger l) => builder.build(
            StatementInputs(
              doctorId: params.doctorId,
              fromDay: params.fromDay,
              toDay: params.toDay,
              plans: l.plans,
              rules: l.rules,
              earnings: l.earnings,
              money: l.money,
              shifts: l.shifts,
              owed: l.owed,
              caseDues: l.caseDues,
            ),
          ),
        ),
      );
}

/// Every doctor's balance on a day (`yyyy-MM-dd`), for the Money tab: one per doctor with a plan
/// or any row.
class WatchDoctorBalancesUsecase extends StreamUsecase<List<DoctorBalance>, String> {
  const WatchDoctorBalancesUsecase({required this.repo, this.builder = const StatementBuilder()});

  final DoctorPayRepo repo;
  final StatementBuilder builder;

  @override
  Stream<Either<Failure, List<DoctorBalance>>> call({required String params}) => repo
      .watchLedger(PayRange(toDay: params))
      .map(
        (Either<Failure, PayLedger> r) => r.map((PayLedger l) {
          final Set<String> doctors = <String>{
            for (final PayPlan p in l.plans) p.doctorId,
            for (final Earning e in l.earnings) e.doctorId,
            for (final DoctorMoney m in l.money) m.doctorId,
          };
          return <DoctorBalance>[
            for (final String d in doctors.toList()..sort())
              _balance(
                DoctorPayCalculator.planInForce(l.plans, d, params),
                builder.build(
                  StatementInputs(
                    doctorId: d,
                    fromDay: params,
                    toDay: params,
                    plans: l.plans,
                    rules: l.rules,
                    earnings: l.earnings,
                    money: l.money,
                    shifts: l.shifts,
                  ),
                ),
              ),
          ];
        }),
      );

  static DoctorBalance _balance(PayPlan? plan, Statement s) => DoctorBalance(
    payEvery: plan?.payEvery ?? PayEvery.onRequest,
    payDay: plan?.payDay,
    doctorId: s.doctorId,
    balanceMinor: s.closingMinor,
    advanceLeftMinor: s.advanceLeftMinor,
    earnedTodayMinor: s.sharesMinor + s.fixedMinor + s.topUpMinor,
  );
}

/// Saves a plan version. Refused when its fields are out of range, or when it starts on or before
/// the doctor's last payout (the server refuses it too, as `plan_period_paid`).
class SavePayPlanUsecase extends MainUsecase<Unit, PayPlan> {
  const SavePayPlanUsecase({required this.repo});

  final DoctorPayRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required PayPlan params}) async {
    final String? problem = params.problem();
    if (problem != null) {
      return _invalid(problem, DoctorPayStrings.errPlan);
    }
    final Either<Failure, String?> last = await repo.lastPayout(params.doctorId);
    return last.fold(Left<Failure, Unit>.new, (String? paid) {
      if (paid != null && params.validFrom.compareTo(paid) <= 0) {
        return _invalid('valid_from', DoctorPayStrings.errPlanPeriodPaid);
      }
      return repo.savePlan(params);
    });
  }
}

class SavePayRuleUsecase extends MainUsecase<Unit, PayRule> {
  const SavePayRuleUsecase({required this.repo});

  final DoctorPayRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required PayRule params}) {
    if (params.shareValue < 0 ||
        (params.shareKind == ShareKind.percent && params.shareValue > 10000)) {
      return _invalid('share_value', DoctorPayStrings.errPlan);
    }
    return repo.saveRule(params);
  }
}

class RemovePayRuleUsecase extends MainUsecase<Unit, String> {
  const RemovePayRuleUsecase({required this.repo});

  final DoctorPayRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required String params}) => repo.removeRule(params);
}

/// Marks a shift attended (first patient in, or "Doctor arrived"); returns the mark's id.
class MarkShiftUsecase extends MainUsecase<String, ShiftMarkParams> {
  const MarkShiftUsecase({required this.repo});

  final DoctorPayRepo repo;

  @override
  Future<Either<Failure, String>> call({required ShiftMarkParams params}) => repo.markShift(params);
}

class UndoShiftParams extends Equatable {
  const UndoShiftParams({required this.shift, required this.today});

  final ShiftWorked shift;

  /// The clinic day now (`yyyy-MM-dd`).
  final String today;

  @override
  List<Object?> get props => <Object?>[shift, today];
}

/// Undoes a manual mark, the same day only.
class UndoShiftUsecase extends MainUsecase<Unit, UndoShiftParams> {
  const UndoShiftUsecase({required this.repo});

  final DoctorPayRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required UndoShiftParams params}) {
    if (params.shift.how != ShiftHow.manual || params.shift.date != params.today) {
      return _invalid('date', DoctorPayStrings.errUndoShift);
    }
    return repo.undoShift(params.shift.id);
  }
}

/// Records a payout, advance or adjustment (or a reversal of one). Keeps the row's own rules;
/// permissions, accounts and limits are checked again on the server, which flags, never refuses.
class RecordDoctorMoneyUsecase extends MainUsecase<String, DoctorMoney> {
  const RecordDoctorMoneyUsecase({required this.repo});

  final DoctorPayRepo repo;

  @override
  Future<Either<Failure, String>> call({required DoctorMoney params}) {
    final DoctorMoney m = params;
    final bool reversal = m.reversesId != null;
    if (m.amountMinor == 0 ||
        (!reversal && m.kind != DoctorMoneyKind.adjustment && m.amountMinor < 0)) {
      return _invalid('amount', DoctorPayStrings.errMoney);
    }
    if (m.withholdingMinor < 0 ||
        (m.kind == DoctorMoneyKind.payout && m.withholdingMinor > m.amountMinor.abs())) {
      return _invalid('withholding', DoctorPayStrings.errMoney);
    }
    if (m.instalments < 1 || m.instalments > 24) {
      return _invalid('instalments', DoctorPayStrings.errMoney);
    }
    final String reason = (m.reason ?? '').trim();
    if ((reversal || m.kind == DoctorMoneyKind.adjustment) &&
        (reason.isEmpty || reason.length > 200)) {
      return _invalid('reason', DoctorPayStrings.errReason);
    }
    return repo.recordMoney(m);
  }
}

/// Writes the calculator's earning rows (duplicates are skipped).
class WriteEarningsUsecase extends MainUsecase<int, List<Earning>> {
  const WriteEarningsUsecase({required this.repo});

  final DoctorPayRepo repo;

  @override
  Future<Either<Failure, int>> call({required List<Earning> params}) => repo.writeEarnings(params);
}
