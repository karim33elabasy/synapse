import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/features/doctor_day/data/local_doctor_day_datasource.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_plan.dart';
import 'package:synapse/features/doctor_day/domain/entities/day_board.dart';
import 'package:synapse/features/doctor_day/domain/repo/doctor_day_repo.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_day_status_entity.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';

class DoctorDayRepoImpl with RepoExecutor implements DoctorDayRepo {
  const DoctorDayRepoImpl({required this.datasource});

  final LocalDoctorDayDatasource datasource;

  @override
  Stream<Either<Failure, DayBoard>> watchBoard(String branchId, String date) =>
      executeStream<DayBoard>(() => datasource.watchBoard(branchId, date));

  @override
  Future<Either<Failure, Unit>> setStatus(DoctorDayStatus status) => execute<Unit>(() async {
    await datasource.setStatus(status);
    return unit;
  });

  @override
  Future<Either<Failure, Unit>> markArrived({
    required String doctorId,
    required String branchId,
    required String date,
  }) => execute<Unit>(() async {
    await datasource.markArrived(doctorId: doctorId, branchId: branchId, date: date);
    return unit;
  });

  @override
  Future<Either<Failure, Unit>> setStatuses(List<DoctorDayStatus> statuses) =>
      execute<Unit>(() async {
        await datasource.setStatuses(statuses);
        return unit;
      });

  @override
  Stream<Either<Failure, List<AffectedPatient>>> watchAffected(AffectedQuery query) =>
      executeStream<List<AffectedPatient>>(() => datasource.watchAffected(query));

  @override
  Future<Either<Failure, PaidVisit>> paidFor(String appointmentId) =>
      execute<PaidVisit>(() => datasource.paidFor(appointmentId));

  @override
  Future<Either<Failure, List<PaidPayment>>> depositsOf(String receiptNo) =>
      execute<List<PaidPayment>>(() => datasource.depositsOf(receiptNo));

  @override
  Future<Either<Failure, Unit>> moveTicketToDoctor({
    required TicketEntity ticket,
    required String toDoctorId,
    required String reasonCode,
    required String reasonText,
    String? periodId,
  }) => execute<Unit>(() async {
    await datasource.moveTicketToDoctor(
      ticket: ticket,
      toDoctorId: toDoctorId,
      reasonCode: reasonCode,
      reasonText: reasonText,
      periodId: periodId,
    );
    return unit;
  });
}
