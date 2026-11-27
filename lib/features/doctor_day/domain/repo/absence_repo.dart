import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_decision.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_entity.dart';
import 'package:synapse/features/doctor_day/domain/entities/affected_row.dart';
import 'package:synapse/features/doctor_day/domain/entities/shift_change.dart';
import 'package:synapse/features/doctor_day/domain/params/absence_decision_params.dart';

/// Doctor absences (specs/011 US1).
abstract class AbsenceRepo {
  /// Saves a new absence with its day rows; returns its id and how many bookings it touches.
  Future<Either<Failure, ({String absenceId, int affected})>> record(AbsenceDraft draft);

  /// One absence, live; null once it no longer exists.
  Stream<Either<Failure, AbsenceEntity?>> watchAbsence(String absenceId);

  /// A doctor's absences that end today or later, nearest first.
  Stream<Either<Failure, List<AbsenceEntity>>> watchOfDoctor(String doctorId);

  /// The bookings an absence touches, live on every PC, each with its live choice.
  Stream<Either<Failure, List<AffectedRow>>> watchAffected(String absenceId);

  /// "Change dates" (specs/011 US6): the new first and last days, for every day and branch in one
  /// step; returns how many bookings the absence now touches.
  Future<Either<Failure, int>> change(String absenceId, DateTime from, DateTime to);

  /// "End absence": the days from today on go back to normal, the calls not told yet close.
  Future<Either<Failure, Unit>> end(String absenceId, String reason);

  /// Late or leaving early on one day (specs/011 US4); [settings] is the doctor's booking policy.
  Future<Either<Failure, ShiftSaved>> saveShift(ShiftChange change, BookingSettings settings);

  /// Who [change] touches, before it is saved (nothing is written).
  Future<Either<Failure, ShiftPreview>> previewShift(ShiftChange change);

  /// Saves one choice for one row: the booking change and the decision row, in one step (US2).
  Future<Either<Failure, AbsenceDecision>> decide(DecisionWrite write);

  /// "Change choice": puts the booking back and saves the reversal.
  Future<Either<Failure, AbsenceDecision>> undo(UndoWrite write);

  /// Who can cover each of [rows] (by appointment id), best first.
  Future<Either<Failure, Map<String, SubstituteRanking>>> substitutes(
    AbsenceEntity absence,
    List<AffectedRow> rows,
  );
}
