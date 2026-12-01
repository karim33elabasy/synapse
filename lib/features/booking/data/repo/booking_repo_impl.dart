import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/features/booking/data/datasources/local_booking_datasource.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/booking/domain/entities/doctor_hours.dart';
import 'package:synapse/features/booking/domain/params/booking_params.dart';
import 'package:synapse/features/booking/domain/repo/booking_repo.dart';
import 'package:synapse/features/booking/domain/rules/follow_up_policy.dart';

class BookingRepoImpl with RepoExecutor implements BookingRepo {
  const BookingRepoImpl({required this.datasource});

  final LocalBookingDatasource datasource;

  @override
  Stream<Either<Failure, List<AppointmentEntity>>> watchDay(String branchId, DateTime day) =>
      executeStream(() => datasource.watchDay(branchId, day));

  @override
  Stream<Either<Failure, List<AppointmentEntity>>> watchDoctorDay(String doctorId, DateTime day) =>
      executeStream(() => datasource.watchDoctorDay(doctorId, day));

  @override
  Stream<Either<Failure, List<PeriodDay>>> watchDoctorPeriods(
    String doctorId,
    String branchId,
    DateTime date,
  ) => executeStream(() => datasource.watchDoctorPeriods(doctorId, branchId, date));

  @override
  Stream<Either<Failure, List<AppointmentEntity>>> watchPeriodAppts(
    String doctorId,
    String branchId,
    DateTime date,
    String periodId,
  ) => executeStream(() => datasource.watchPeriodAppts(doctorId, branchId, date, periodId));

  @override
  Stream<Either<Failure, List<AppointmentEntity>>> watchDoctorRange(
    String doctorId,
    DateTime from,
    DateTime to,
  ) => executeStream(() => datasource.watchDoctorRange(doctorId, from, to));

  @override
  Stream<Either<Failure, List<AppointmentEntity>>> watchPatientAppointments(String contactId) =>
      executeStream(() => datasource.watchPatientAppointments(contactId));

  @override
  Stream<Either<Failure, List<AppointmentEntity>>> watchBranchAhead(
    String branchId,
    DateTime today,
  ) => executeStream(() => datasource.watchBranchAhead(branchId, today));

  @override
  Stream<Either<Failure, BookingSettings?>> watchDoctorSettings(
    String doctorId,
    BookingSettings fallback,
  ) => executeStream(() => datasource.watchDoctorSettings(doctorId, fallback));

  @override
  Stream<Either<Failure, DoctorHours>> watchDoctorHours(String doctorId) =>
      executeStream(() => datasource.watchDoctorHours(doctorId));

  @override
  Future<Either<Failure, VisitAdvice>> advise(String contactId, String doctorId, DateTime day) =>
      execute(() => datasource.advise(contactId, doctorId, day));

  @override
  Future<Either<Failure, CheckoutFollowUp>> checkoutFollowUp(
    String doctorId,
    String? appointmentId,
  ) => execute(() => datasource.checkoutFollowUp(doctorId, appointmentId));

  @override
  Future<Either<Failure, String>> book(BookParams params) => execute(() => datasource.book(params));

  @override
  Future<Either<Failure, String>> recordPastVisit(PastVisitParams params) =>
      execute(() => datasource.recordPastVisit(params));

  @override
  Future<Either<Failure, Unit>> reschedule(RescheduleParams params) => execute(() async {
    await datasource.reschedule(params);
    return unit;
  });

  @override
  Future<Either<Failure, Unit>> cancel(CancelParams params) => execute(() async {
    await datasource.cancel(params);
    return unit;
  });

  @override
  Future<Either<Failure, Unit>> answerRequest(AnswerRequestParams params) => execute(() async {
    await datasource.answerRequest(params);
    return unit;
  });

  @override
  Future<Either<Failure, Unit>> markNoShow(List<AppointmentEntity> appointments) =>
      execute(() async {
        await datasource.markNoShow(appointments);
        return unit;
      });

  @override
  Future<Either<Failure, Unit>> recordConfirmCall(ConfirmCallParams params) => execute(() async {
    await datasource.recordConfirmCall(params);
    return unit;
  });
}
