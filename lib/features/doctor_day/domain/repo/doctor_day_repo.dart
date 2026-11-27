import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_plan.dart';
import 'package:synapse/features/doctor_day/domain/entities/day_board.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_day_status_entity.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';

/// Which of a doctor's patients the absence touches: from [from] to [to] (`yyyy-MM-dd`), at
/// [branchId] or, with [allBranches], at every branch.
class AffectedQuery {
  const AffectedQuery({
    required this.doctorId,
    required this.branchId,
    required this.from,
    String? to,
    this.allBranches = false,
  }) : to = to ?? from;

  final String doctorId;
  final String branchId;
  final String from;
  final String to;
  final bool allBranches;
}

/// One doctor's day: the override reception sets and the patients it touches (specs/011).
abstract class DoctorDayRepo {
  /// Each doctor's patients and override at [branchId] on [date] (`yyyy-MM-dd`), live.
  Stream<Either<Failure, DayBoard>> watchBoard(String branchId, String date);

  /// Saves the doctor's override for the day (one row per doctor, branch and day) with its audit row.
  Future<Either<Failure, Unit>> setStatus(DoctorDayStatus status);

  /// «وصل»: reception confirms the doctor arrived at [branchId] on [date] (the attendance card, phase 2).
  Future<Either<Failure, Unit>> markArrived({
    required String doctorId,
    required String branchId,
    required String date,
  });

  /// Saves several overrides (several days or branches) in one go, each with its audit row.
  Future<Either<Failure, Unit>> setStatuses(List<DoctorDayStatus> statuses);

  /// The doctor's patients still to be seen from [AffectedQuery.from] to [AffectedQuery.to]:
  /// bookings not arrived yet and patients waiting in the queue today (the one in the room is not
  /// listed), at the branch or at every branch, live.
  Stream<Either<Failure, List<AffectedPatient>>> watchAffected(AffectedQuery query);

  /// What the patient of [appointmentId] already paid for this visit (bills not voided).
  Future<Either<Failure, PaidVisit>> paidFor(String appointmentId);

  /// The credit (deposit) payments written with receipt [receiptNo] (a refund kept as credit).
  Future<Either<Failure, List<PaidPayment>>> depositsOf(String receiptNo);

  /// Moves a waiting patient to another doctor's queue today, keeping the arrival order; the booking
  /// takes [periodId], the new doctor's period of now (null when none).
  Future<Either<Failure, Unit>> moveTicketToDoctor({
    required TicketEntity ticket,
    required String toDoctorId,
    required String reasonCode,
    required String reasonText,
    String? periodId,
  });
}
