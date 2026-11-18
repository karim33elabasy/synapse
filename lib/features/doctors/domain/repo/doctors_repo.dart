import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/doctors/domain/entities/clinic_calendar_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_branch_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_service_rule_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_week_entry_entity.dart';
import 'package:synapse/features/doctors/domain/entities/period_entity.dart';
import 'package:synapse/features/doctors/domain/entities/schedule_entity.dart';
import 'package:synapse/features/doctors/domain/params/doctor_params.dart';

abstract class DoctorsRepo {
  /// The clinic's doctors, live; turned-off doctors only when asked.
  Stream<Either<Failure, List<DoctorEntity>>> watchDoctors({
    String query = '',
    bool includeInactive = false,
  });

  Stream<Either<Failure, DoctorEntity?>> watchDoctor(String id);

  /// The doctor's own prices (item id to minor units), live.
  Stream<Either<Failure, Map<String, int>>> watchOwnPrices(String doctorId);

  /// The service exceptions of one doctor, live.
  Stream<Either<Failure, List<DoctorServiceRuleEntity>>> watchServiceRules(String doctorId);

  Future<Either<Failure, String>> saveDoctor({required SaveDoctorParams params});

  Future<Either<Failure, Unit>> setDoctorActive({required SetDoctorActiveParams params});

  /// Saves the doctor's own follow-up rule (null = like the specialty).
  Future<Either<Failure, Unit>> setDoctorFollowUp({required SetDoctorFollowUpParams params});

  Future<Either<Failure, Unit>> setServiceRule({required SetServiceRuleParams params});

  /// Every service exception of every doctor, live (for "who offers this service").
  Stream<Either<Failure, List<DoctorServiceRuleEntity>>> watchAllServiceRules();

  /// The clinic's active branches by name, live.
  Stream<Either<Failure, List<DoctorBranchEntity>>> watchBranches();

  /// The clinic's time zone and week start, live.
  Stream<Either<Failure, ClinicCalendarEntity>> watchClinicCalendar();

  /// The doctor's schedules (the regular week and the dated ones), live.
  Stream<Either<Failure, List<ScheduleEntity>>> watchSchedules(String doctorId);

  /// The periods of one schedule, live.
  Stream<Either<Failure, List<PeriodEntity>>> watchPeriods(String scheduleId);

  Future<Either<Failure, String>> saveDatedSchedule({required SaveDatedScheduleParams params});

  /// Adds or changes a period; with a reason the change goes in the audit log.
  Future<Either<Failure, Unit>> savePeriod({required SavePeriodParams params});

  /// Ends a period (soft delete); with a reason it goes in the audit log.
  Future<Either<Failure, Unit>> endPeriod({required EndPeriodParams params});

  /// The doctors who work in a branch, each with their schedules and periods there, live (specs/003 T106).
  Stream<Either<Failure, List<DoctorWeekEntry>>> watchBranchWeek(String branchId);
}
