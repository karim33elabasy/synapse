import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_entity.dart';
import 'package:synapse/features/doctor_day/domain/entities/affected_row.dart';

/// Doctor absences (specs/011 US1).
abstract class AbsenceRepo {
  /// Saves a new absence with its day rows; returns its id and how many bookings it touches.
  Future<Either<Failure, ({String absenceId, int affected})>> record(AbsenceDraft draft);

  /// One absence, live; null once it no longer exists.
  Stream<Either<Failure, AbsenceEntity?>> watchAbsence(String absenceId);

  /// A doctor's absences that end today or later, nearest first.
  Stream<Either<Failure, List<AbsenceEntity>>> watchOfDoctor(String doctorId);

  /// The bookings an absence touches, live on every PC.
  Stream<Either<Failure, List<AffectedRow>>> watchAffected(String absenceId);
}
