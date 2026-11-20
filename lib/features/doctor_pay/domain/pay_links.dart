import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/doctor_pay/domain/doctor_pay_repo.dart';
import 'package:synapse/features/doctor_pay/domain/entities/doctor_money.dart';
import 'package:synapse/features/doctor_pay/domain/entities/earning.dart';
import 'package:synapse/features/doctor_pay/domain/entities/pay_plan.dart';
import 'package:synapse/features/doctor_pay/domain/entities/statement.dart';
import 'package:synapse/features/doctor_pay/domain/rules/pay_math.dart';
import 'package:synapse/features/doctor_pay/domain/rules/statement_builder.dart';

/// An invoice line a lab bill can be linked to ("For patient / service", specs/015 T028).
class LinkableLine extends Equatable {
  const LinkableLine({
    required this.lineId,
    required this.patientName,
    required this.serviceName,
    required this.issuedOn,
    required this.totalMinor,
    this.doctorName = '',
  });

  final String lineId;
  final String patientName;
  final String serviceName;
  final String doctorName;

  /// `yyyy-MM-dd`.
  final String issuedOn;
  final int totalMinor;

  @override
  List<Object?> get props => <Object?>[
    lineId,
    patientName,
    serviceName,
    doctorName,
    issuedOn,
    totalMinor,
  ];
}

/// "Apply to work since …" (T029): one doctor, from a clinic day.
class BackfillParams extends Equatable {
  const BackfillParams({required this.doctorId, required this.fromDay});

  final String doctorId;

  /// `yyyy-MM-dd`.
  final String fromDay;

  @override
  List<Object?> get props => <Object?>[doctorId, fromDay];
}

/// What a backfill would write, shown before it is written.
class BackfillPreview extends Equatable {
  const BackfillPreview({required this.fromDay, required this.payments, required this.rows});

  /// The day it really starts from (never on or before the last payout).
  final String fromDay;

  /// Payments that have no share for this doctor yet.
  final int payments;
  final List<Earning> rows;

  int get totalMinor => rows.fold<int>(0, (int a, Earning e) => a + e.shareMinor);

  @override
  List<Object?> get props => <Object?>[fromDay, payments, rows];
}

/// A doctor without any pay plan (the guide's `doctor_pay_setup` step).
typedef UnpaidDoctor = ({String id, String name});

/// One doctors'-share figure for the month page: a share on a day and branch, or a fixed part
/// (shift, day, month or guarantee) with an empty [branchId].
class MonthShare extends Equatable {
  const MonthShare({
    required this.doctorId,
    required this.day,
    required this.amountMinor,
    this.branchId = '',
  });

  final String doctorId;
  final String day;
  final String branchId;
  final int amountMinor;

  @override
  List<Object?> get props => <Object?>[doctorId, day, branchId, amountMinor];
}

abstract class PayLinksRepo {
  /// Lines with a doctor issued on or after [sinceDay], newest first.
  Stream<Either<Failure, List<LinkableLine>>> watchLinkableLines(String sinceDay);

  /// The collection-basis rows payments since [BackfillParams.fromDay] would give the doctor and
  /// do not have yet.
  Future<Either<Failure, BackfillPreview>> previewBackfill(BackfillParams params);

  /// Writes them (as `backfill`); returns how many rows were new.
  Future<Either<Failure, int>> applyBackfill(BackfillParams params);

  /// Active doctors with no plan at all.
  Stream<Either<Failure, List<UnpaidDoctor>>> watchDoctorsWithoutPlan();
}

class WatchLinkableLinesUsecase extends StreamUsecase<List<LinkableLine>, String> {
  const WatchLinkableLinesUsecase({required this.repo});

  final PayLinksRepo repo;

  @override
  Stream<Either<Failure, List<LinkableLine>>> call({required String params}) =>
      repo.watchLinkableLines(params);
}

/// Never before the day after the last payout: settled months stay as they were paid.
BackfillParams _guarded(BackfillParams p, String? lastPaid) => lastPaid == null
    ? p
    : BackfillParams(doctorId: p.doctorId, fromDay: PayDay.max(p.fromDay, PayDay.add(lastPaid, 1)));

class PreviewBackfillUsecase extends MainUsecase<BackfillPreview, BackfillParams> {
  const PreviewBackfillUsecase({required this.repo, required this.pay});

  final PayLinksRepo repo;
  final DoctorPayRepo pay;

  @override
  Future<Either<Failure, BackfillPreview>> call({required BackfillParams params}) async =>
      (await pay.lastPayout(params.doctorId)).fold(
        Left<Failure, BackfillPreview>.new,
        (String? last) => repo.previewBackfill(_guarded(params, last)),
      );
}

class ApplyBackfillUsecase extends MainUsecase<int, BackfillParams> {
  const ApplyBackfillUsecase({required this.repo, required this.pay});

  final PayLinksRepo repo;
  final DoctorPayRepo pay;

  @override
  Future<Either<Failure, int>> call({required BackfillParams params}) async =>
      (await pay.lastPayout(
        params.doctorId,
      )).fold(Left<Failure, int>.new, (String? last) => repo.applyBackfill(_guarded(params, last)));
}

class WatchDoctorsWithoutPlanUsecase extends StreamUsecase<List<UnpaidDoctor>, NoParams> {
  const WatchDoctorsWithoutPlanUsecase({required this.repo});

  final PayLinksRepo repo;

  @override
  Stream<Either<Failure, List<UnpaidDoctor>>> call({required NoParams params}) =>
      repo.watchDoctorsWithoutPlan();
}

/// Every doctor's share in a period, for the month page (T056): the earning rows by day and
/// branch, plus the fixed parts and guarantee top-ups the statement works out (no branch).
class WatchDoctorSharesUsecase
    extends StreamUsecase<List<MonthShare>, ({String fromDay, String toDay})> {
  const WatchDoctorSharesUsecase({required this.repo, this.builder = const StatementBuilder()});

  final DoctorPayRepo repo;
  final StatementBuilder builder;

  static const Set<StatementLineKind> _fixed = <StatementLineKind>{
    StatementLineKind.shiftFixed,
    StatementLineKind.dayFixed,
    StatementLineKind.monthFixed,
    StatementLineKind.guaranteeTopUp,
  };

  @override
  Stream<Either<Failure, List<MonthShare>>> call({
    required ({String fromDay, String toDay}) params,
  }) => repo
      .watchLedger(PayRange(toDay: params.toDay))
      .map((Either<Failure, PayLedger> r) => r.map((PayLedger l) => shares(l, params)));

  List<MonthShare> shares(PayLedger l, ({String fromDay, String toDay}) p) {
    bool inside(String d) => d.compareTo(p.fromDay) >= 0 && d.compareTo(p.toDay) <= 0;
    final List<MonthShare> out = <MonthShare>[
      for (final Earning e in l.earnings)
        if (inside(e.earnedOn))
          MonthShare(
            doctorId: e.doctorId,
            day: e.earnedOn,
            branchId: e.branchId,
            amountMinor: e.shareMinor,
          ),
    ];
    final Set<String> doctors = <String>{
      for (final PayPlan x in l.plans)
        if (x.fixedKind != PeriodKind.none || x.guaranteeKind != PeriodKind.none) x.doctorId,
    };
    for (final String d in doctors) {
      final Statement s = builder.build(
        StatementInputs(
          doctorId: d,
          fromDay: p.fromDay,
          toDay: p.toDay,
          plans: l.plans,
          rules: l.rules,
          earnings: l.earnings,
          money: const <DoctorMoney>[],
          shifts: l.shifts,
        ),
      );
      for (final StatementLine line in s.lines) {
        if (_fixed.contains(line.kind) && inside(line.date) && line.amountMinor != 0) {
          out.add(MonthShare(doctorId: d, day: line.date, amountMinor: line.amountMinor));
        }
      }
    }
    return out;
  }
}
