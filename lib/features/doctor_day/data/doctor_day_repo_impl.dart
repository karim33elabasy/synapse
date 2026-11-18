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
  Stream<Either<Failure, List<AffectedPatient>>> watchAffected(
    String doctorId,
    String branchId,
    String date,
  ) => executeStream<List<AffectedPatient>>(
    () => datasource.watchAffected(doctorId, branchId, date),
  );

  @override
  Future<Either<Failure, Unit>> moveTicketToDoctor({
    required TicketEntity ticket,
    required String toDoctorId,
    required String reasonCode,
    required String reasonText,
  }) => execute<Unit>(() async {
    await datasource.moveTicketToDoctor(
      ticket: ticket,
      toDoctorId: toDoctorId,
      reasonCode: reasonCode,
      reasonText: reasonText,
    );
    return unit;
  });
}
