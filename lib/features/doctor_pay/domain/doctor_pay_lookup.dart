import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/doctor_pay/domain/entities/pay_plan.dart';

/// What a statement line shows of the invoice line behind it.
class LineLabel extends Equatable {
  const LineLabel({required this.patient, required this.service});

  final String patient;
  final String service;

  @override
  List<Object?> get props => <Object?>[patient, service];
}

/// The clinic header of a printed slip or statement.
class PayDocHeader extends Equatable {
  const PayDocHeader({
    required this.clinicName,
    required this.branchName,
    required this.currency,
    this.paperA4 = false,
    this.logo,
  });

  final String clinicName;
  final String branchName;
  final String currency;

  /// The clinic prints on A4 (else A5 / the receipt roll).
  final bool paperA4;
  final List<int>? logo;

  @override
  List<Object?> get props => <Object?>[clinicName, branchName, currency, paperA4, logo];
}

/// Which period of the doctor's schedule a "Doctor arrived" mark belongs to.
class ShiftPeriodQuery extends Equatable {
  const ShiftPeriodQuery({
    required this.doctorId,
    required this.branchId,
    required this.day,
    required this.minute,
  });

  final String doctorId;
  final String branchId;

  /// `yyyy-MM-dd`.
  final String day;

  /// Minutes since the clinic's midnight, now.
  final int minute;

  @override
  List<Object?> get props => <Object?>[doctorId, branchId, day, minute];
}

/// Reads the Money tab, the payout slip and the statement need beside the pay rows (specs/015
/// US3, US4).
abstract class DoctorPayLookup {
  /// Each doctor's plan version in force on [day] (`yyyy-MM-dd`), by doctor id.
  Stream<Either<Failure, Map<String, PayPlan>>> watchCurrentPlans(String day);

  /// The patient and service of each invoice line, by line id.
  Future<Either<Failure, Map<String, LineLabel>>> lineLabels(List<String> lineIds);

  /// The doctor's schedule period now (or the latest one that started today), or null.
  Future<Either<Failure, String?>> shiftPeriod(ShiftPeriodQuery q);

  /// The clinic and branch names, the paper and the logo for a printed document.
  Future<Either<Failure, PayDocHeader>> header(String branchId);
}

class WatchCurrentPlansUsecase extends StreamUsecase<Map<String, PayPlan>, String> {
  const WatchCurrentPlansUsecase({required this.lookup});

  final DoctorPayLookup lookup;

  @override
  Stream<Either<Failure, Map<String, PayPlan>>> call({required String params}) =>
      lookup.watchCurrentPlans(params);
}

class LoadLineLabelsUsecase extends MainUsecase<Map<String, LineLabel>, List<String>> {
  const LoadLineLabelsUsecase({required this.lookup});

  final DoctorPayLookup lookup;

  @override
  Future<Either<Failure, Map<String, LineLabel>>> call({required List<String> params}) =>
      params.isEmpty
      ? Future<Either<Failure, Map<String, LineLabel>>>.value(
          const Right<Failure, Map<String, LineLabel>>(<String, LineLabel>{}),
        )
      : lookup.lineLabels(params);
}

class FindShiftPeriodUsecase extends MainUsecase<String?, ShiftPeriodQuery> {
  const FindShiftPeriodUsecase({required this.lookup});

  final DoctorPayLookup lookup;

  @override
  Future<Either<Failure, String?>> call({required ShiftPeriodQuery params}) =>
      lookup.shiftPeriod(params);
}

class LoadPayDocHeaderUsecase extends MainUsecase<PayDocHeader, String> {
  const LoadPayDocHeaderUsecase({required this.lookup});

  final DoctorPayLookup lookup;

  @override
  Future<Either<Failure, PayDocHeader>> call({required String params}) => lookup.header(params);
}
