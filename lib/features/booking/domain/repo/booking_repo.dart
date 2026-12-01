import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/booking/domain/entities/doctor_hours.dart';
import 'package:synapse/features/booking/domain/params/booking_params.dart';
import 'package:synapse/features/booking/domain/rules/follow_up_policy.dart';

abstract class BookingRepo {
  Stream<Either<Failure, List<AppointmentEntity>>> watchDay(String branchId, DateTime day);

  Stream<Either<Failure, List<AppointmentEntity>>> watchDoctorDay(String doctorId, DateTime day);

  /// The doctor's periods of [date] in a branch, each with its bookings (the load).
  Stream<Either<Failure, List<PeriodDay>>> watchDoctorPeriods(
    String doctorId,
    String branchId,
    DateTime date,
  );

  /// One period's bookings, in booking order.
  Stream<Either<Failure, List<AppointmentEntity>>> watchPeriodAppts(
    String doctorId,
    String branchId,
    DateTime date,
    String periodId,
  );

  Stream<Either<Failure, List<AppointmentEntity>>> watchDoctorRange(
    String doctorId,
    DateTime from,
    DateTime to,
  );

  Stream<Either<Failure, List<AppointmentEntity>>> watchPatientAppointments(String contactId);

  Stream<Either<Failure, List<AppointmentEntity>>> watchBranchAhead(
    String branchId,
    DateTime today,
  );

  /// The doctor's own row (null: the doctor follows the clinic defaults).
  Stream<Either<Failure, BookingSettings?>> watchDoctorSettings(
    String doctorId,
    BookingSettings fallback,
  );

  Stream<Either<Failure, DoctorHours>> watchDoctorHours(String doctorId);

  Future<Either<Failure, VisitAdvice>> advise(String contactId, String doctorId, DateTime day);

  Future<Either<Failure, CheckoutFollowUp>> checkoutFollowUp(
    String doctorId,
    String? appointmentId,
  );

  Future<Either<Failure, String>> book(BookParams params);

  /// Records a visit of an earlier day (a walk-in on that date, arrived) and tells the owner (a task).
  /// Returns the appointment id, for Record visit.
  Future<Either<Failure, String>> recordPastVisit(PastVisitParams params);

  Future<Either<Failure, Unit>> reschedule(RescheduleParams params);

  Future<Either<Failure, Unit>> cancel(CancelParams params);

  /// Confirms or declines a website request that holds a place (specs/024 FR-034a), offline too.
  Future<Either<Failure, Unit>> answerRequest(AnswerRequestParams params);

  Future<Either<Failure, Unit>> markNoShow(List<AppointmentEntity> appointments);

  Future<Either<Failure, Unit>> recordConfirmCall(ConfirmCallParams params);
}
