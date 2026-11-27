import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/features/doctor_day/data/absence_change_writer.dart';
import 'package:synapse/features/doctor_day/data/local_absence_datasource.dart';
import 'package:synapse/features/doctor_day/data/local_absence_decisions_datasource.dart';
import 'package:synapse/features/doctor_day/data/local_shift_change_datasource.dart';
import 'package:synapse/features/doctor_day/data/local_substitutes_datasource.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_decision.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_entity.dart';
import 'package:synapse/features/doctor_day/domain/entities/affected_row.dart';
import 'package:synapse/features/doctor_day/domain/entities/shift_change.dart';
import 'package:synapse/features/doctor_day/domain/params/absence_decision_params.dart';
import 'package:synapse/features/doctor_day/domain/repo/absence_repo.dart';

class AbsenceRepoImpl with RepoExecutor implements AbsenceRepo {
  const AbsenceRepoImpl({
    required this.datasource,
    required this.decisions,
    required this.substitutesSource,
    required this.changes,
    required this.shifts,
  });

  final LocalAbsenceDatasource datasource;
  final LocalAbsenceDecisionsDatasource decisions;
  final LocalSubstitutesDatasource substitutesSource;
  final AbsenceChangeWriter changes;
  final LocalShiftChangeDatasource shifts;

  @override
  Future<Either<Failure, ShiftSaved>> saveShift(ShiftChange change, BookingSettings settings) =>
      execute<ShiftSaved>(() => shifts.save(change, settings));

  @override
  Future<Either<Failure, ShiftPreview>> previewShift(ShiftChange change) =>
      execute<ShiftPreview>(() => shifts.preview(change));

  @override
  Future<Either<Failure, int>> change(String absenceId, DateTime from, DateTime to) =>
      execute<int>(() => changes.change(absenceId, from, to));

  @override
  Future<Either<Failure, Unit>> end(String absenceId, String reason) => execute<Unit>(() async {
    await changes.end(absenceId, reason);
    return unit;
  });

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

  @override
  Future<Either<Failure, AbsenceDecision>> decide(DecisionWrite write) =>
      execute<AbsenceDecision>(() => decisions.decide(write));

  @override
  Future<Either<Failure, AbsenceDecision>> undo(UndoWrite write) =>
      execute<AbsenceDecision>(() => decisions.undo(write));

  @override
  Future<Either<Failure, Map<String, SubstituteRanking>>> substitutes(
    AbsenceEntity absence,
    List<AffectedRow> rows,
  ) => execute<Map<String, SubstituteRanking>>(() => substitutesSource.rank(absence, rows));
}
