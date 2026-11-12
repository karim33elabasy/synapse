import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/doctors_strings.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/doctors/domain/entities/clinic_calendar_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_branch_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_service_rule_entity.dart';
import 'package:synapse/features/doctors/domain/entities/period_entity.dart';
import 'package:synapse/features/doctors/domain/entities/schedule_entity.dart';
import 'package:synapse/features/doctors/domain/params/doctor_params.dart';
import 'package:synapse/features/doctors/domain/repo/doctors_repo.dart';
import 'package:synapse/features/doctors/domain/rules/period_rules.dart';
import 'package:synapse/features/doctors/domain/rules/schedule_resolver.dart';

/// Hours in use need a reason (specs/003 T100): refused when [reason] is blank.
Failure? _reasonFailure(ScheduleEntity schedule, DateTime today, String? reason) {
  final bool inUse = ScheduleResolver.isInUse(schedule, today);
  if (inUse && (reason ?? '').trim().isEmpty) {
    return const ReasonRequiredFailure();
  }
  return null;
}

/// Checks everything about one period before it is written: its length and step, the branch, the
/// overlap with the other periods of the same schedule, and the reason for hours in use.
Failure? _checkPeriod({
  required PeriodEntity period,
  required List<PeriodEntity> existing,
  required List<String>? doctorBranchIds,
  required ScheduleEntity schedule,
  required DateTime today,
  required String? reason,
}) {
  final Failure? invalid = PeriodRules.validate(period);
  if (invalid != null) {
    return invalid;
  }
  if (doctorBranchIds != null && !doctorBranchIds.contains(period.branchId)) {
    return const ValidationFailure(
      field: 'branch',
      messageKey: DoctorsStrings.validationPeriodBranch,
    );
  }
  for (final PeriodEntity other in existing) {
    if (other.id == period.id) {
      continue;
    }
    if (PeriodRules.overlaps(period, other)) {
      return PeriodOverlapFailure(other);
    }
  }
  // Adding a period changes no hours anyone has relied on; changing one that exists does.
  if (period.id.isEmpty) {
    return null;
  }
  return _reasonFailure(schedule, today, reason);
}

bool _canManage(CurrentMember? m) => m != null && m.can(Permission.doctorsManage);

class SavePeriodUsecase extends MainUsecase<Unit, SavePeriodParams> {
  const SavePeriodUsecase({required this.repo});

  final DoctorsRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required SavePeriodParams params}) async {
    if (!_canManage(params.member)) {
      return const Left<Failure, Unit>(NotAllowedFailure());
    }
    final Failure? failure = _checkPeriod(
      period: params.period,
      existing: params.existing,
      doctorBranchIds: params.doctorBranchIds,
      schedule: params.schedule,
      today: params.today,
      reason: params.reason,
    );
    if (failure != null) {
      return Left<Failure, Unit>(failure);
    }
    return repo.savePeriod(params: params);
  }
}

class EndPeriodUsecase extends MainUsecase<Unit, EndPeriodParams> {
  const EndPeriodUsecase({required this.repo});

  final DoctorsRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required EndPeriodParams params}) async {
    if (!_canManage(params.member)) {
      return const Left<Failure, Unit>(NotAllowedFailure());
    }
    final Failure? failure = _reasonFailure(params.schedule, params.today, params.reason);
    if (failure != null) {
      return Left<Failure, Unit>(failure);
    }
    return repo.endPeriod(params: params);
  }
}

/// What a copy did: the weekdays it wrote, and the ones it skipped with the reason.
class CopyResult {
  const CopyResult({required this.added, required this.skipped});

  final List<int> added;
  final Map<int, Failure> skipped;
}

/// Copies one period to other weekdays (specs/003 T101). A day that would overlap is skipped, not
/// forced. Copies are new periods, so no reason is asked (see [_checkPeriod]).
class CopyPeriodUsecase extends MainUsecase<CopyResult, CopyPeriodParams> {
  const CopyPeriodUsecase({required this.repo});

  final DoctorsRepo repo;

  @override
  Future<Either<Failure, CopyResult>> call({required CopyPeriodParams params}) async {
    if (!_canManage(params.member)) {
      return const Left<Failure, CopyResult>(NotAllowedFailure());
    }
    final List<PeriodEntity> taken = <PeriodEntity>[...params.existing];
    final List<int> added = <int>[];
    final Map<int, Failure> skipped = <int, Failure>{};
    for (final int weekday in params.weekdays) {
      if (weekday == params.source.weekday) {
        continue;
      }
      final PeriodEntity copy = params.source.copyWith(weekday: weekday, id: '');
      final Failure? clash = _checkPeriod(
        period: copy,
        existing: taken,
        doctorBranchIds: params.doctorBranchIds,
        schedule: params.schedule,
        today: params.today,
        reason: params.reason,
      );
      if (clash != null) {
        skipped[weekday] = clash;
        continue;
      }
      final Either<Failure, Unit> saved = await repo.savePeriod(
        params: SavePeriodParams(
          period: copy,
          schedule: params.schedule,
          existing: taken,
          today: params.today,
          doctorBranchIds: params.doctorBranchIds,
          reason: params.reason,
          member: params.member,
        ),
      );
      final Failure? saveFailure = saved.fold((Failure f) => f, (_) => null);
      if (saveFailure != null) {
        return Left<Failure, CopyResult>(saveFailure);
      }
      taken.add(copy);
      added.add(weekday);
    }
    return Right<Failure, CopyResult>(CopyResult(added: added, skipped: skipped));
  }
}

class SaveDatedScheduleUsecase extends MainUsecase<String, SaveDatedScheduleParams> {
  const SaveDatedScheduleUsecase({required this.repo});

  final DoctorsRepo repo;

  @override
  Future<Either<Failure, String>> call({required SaveDatedScheduleParams params}) async {
    if (!_canManage(params.member)) {
      return const Left<Failure, String>(NotAllowedFailure());
    }
    if (params.to.isBefore(params.from)) {
      return const Left<Failure, String>(
        ValidationFailure(field: 'dates', messageKey: DoctorsStrings.validationDatedRange),
      );
    }
    final ScheduleEntity candidate = ScheduleEntity(
      id: params.id ?? '',
      doctorId: params.doctorId,
      kind: ScheduleKind.dated,
      validFrom: params.from,
      validTo: params.to,
    );
    for (final ScheduleEntity other in params.others) {
      if (other.id == params.id) {
        continue;
      }
      if (ScheduleResolver.datedOverlap(candidate, other)) {
        return const Left<Failure, String>(
          ValidationFailure(field: 'dates', messageKey: DoctorsStrings.validationDatedOverlap),
        );
      }
    }
    return repo.saveDatedSchedule(params: params);
  }
}

class WatchSchedulesUsecase extends StreamUsecase<List<ScheduleEntity>, String> {
  const WatchSchedulesUsecase({required this.repo});

  final DoctorsRepo repo;

  @override
  Stream<Either<Failure, List<ScheduleEntity>>> call({required String params}) =>
      repo.watchSchedules(params);
}

class WatchPeriodsUsecase extends StreamUsecase<List<PeriodEntity>, String> {
  const WatchPeriodsUsecase({required this.repo});

  final DoctorsRepo repo;

  @override
  Stream<Either<Failure, List<PeriodEntity>>> call({required String params}) =>
      repo.watchPeriods(params);
}

class WatchBranchesUsecase extends StreamUsecase<List<DoctorBranchEntity>, NoParams> {
  const WatchBranchesUsecase({required this.repo});

  final DoctorsRepo repo;

  @override
  Stream<Either<Failure, List<DoctorBranchEntity>>> call({required NoParams params}) =>
      repo.watchBranches();
}

class WatchClinicCalendarUsecase extends StreamUsecase<ClinicCalendarEntity, NoParams> {
  const WatchClinicCalendarUsecase({required this.repo});

  final DoctorsRepo repo;

  @override
  Stream<Either<Failure, ClinicCalendarEntity>> call({required NoParams params}) =>
      repo.watchClinicCalendar();
}

/// Every service exception, live (who offers which service).
class WatchAllServiceRulesUsecase extends StreamUsecase<List<DoctorServiceRuleEntity>, NoParams> {
  const WatchAllServiceRulesUsecase({required this.repo});

  final DoctorsRepo repo;

  @override
  Stream<Either<Failure, List<DoctorServiceRuleEntity>>> call({required NoParams params}) =>
      repo.watchAllServiceRules();
}
