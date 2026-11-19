import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/features/doctor_day/data/local_absence_datasource.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_entity.dart';
import 'package:synapse/features/doctor_day/domain/entities/affected_row.dart';
import 'package:synapse/features/doctor_day/domain/repo/absence_repo.dart';

class AbsenceRepoImpl with RepoExecutor implements AbsenceRepo {
  const AbsenceRepoImpl({required this.datasource});

  final LocalAbsenceDatasource datasource;

  @override
  Future<Either<Failure, RecordedAbsence>> record(AbsenceDraft draft) =>
      execute<RecordedAbsence>(() => datasource.record(draft));

  @override
  Stream<Either<Failure, AbsenceEntity?>> watchAbsence(String absenceId) =>
      executeStream<AbsenceEntity?>(() => datasource.watchAbsence(absenceId));

  @override
  Stream<Either<Failure, List<AbsenceEntity>>> watchOfDoctor(String doctorId) =>
      executeStream<List<AbsenceEntity>>(() => datasource.watchOfDoctor(doctorId));

  @override
  Stream<Either<Failure, List<AffectedRow>>> watchAffected(String absenceId) =>
      executeStream<List<AffectedRow>>(() => datasource.watchAffected(absenceId));
}
