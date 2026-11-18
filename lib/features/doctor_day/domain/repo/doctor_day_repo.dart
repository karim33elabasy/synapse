import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_plan.dart';
import 'package:synapse/features/doctor_day/domain/entities/day_board.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_day_status_entity.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';

/// One doctor's day: the override reception sets and the patients it touches (specs/011).
abstract class DoctorDayRepo {
  /// Each doctor's patients and override at [branchId] on [date] (`yyyy-MM-dd`), live.
  Stream<Either<Failure, DayBoard>> watchBoard(String branchId, String date);

  /// Saves the doctor's override for the day (one row per doctor, branch and day) with its audit row.
  Future<Either<Failure, Unit>> setStatus(DoctorDayStatus status);

  /// The doctor's patients still to be seen at [branchId] on [date]: bookings not arrived yet and
  /// patients waiting in the queue (the one in the room is not listed), live.
  Stream<Either<Failure, List<AffectedPatient>>> watchAffected(
    String doctorId,
    String branchId,
    String date,
  );

  /// Moves a waiting patient to another doctor's queue today, keeping the arrival order.
  Future<Either<Failure, Unit>> moveTicketToDoctor({
    required TicketEntity ticket,
    required String toDoctorId,
    required String reasonCode,
    required String reasonText,
  });
}
