import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/doctors/domain/entities/clinic_calendar_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_day_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_week_entry_entity.dart';
import 'package:synapse/features/doctors/domain/entities/period_entity.dart';
import 'package:synapse/features/doctors/domain/entities/schedule_entity.dart';
import 'package:synapse/features/doctors/domain/repo/doctors_repo.dart';
import 'package:synapse/features/doctors/domain/rules/schedule_resolver.dart';
import 'package:synapse/features/doctors/domain/usecases/offered_services_stream.dart';

/// The Today view at one moment: the clinic's date and minute, and the doctors' periods for that day.
class TodayView extends Equatable {
  const TodayView({required this.now, required this.days});

  final ClinicNow now;
  final List<DoctorDay> days;

  @override
  List<Object?> get props => <Object?>[now.date, now.minutes, days];
}

/// The clock as a stream: a value at once, then one each minute. Cancelling stops the timer.
Stream<DateTime> minuteTicker(ClockService clock) {
  late StreamController<DateTime> controller;
  Timer? timer;
  controller = StreamController<DateTime>(
    onListen: () {
      controller.add(clock.now());
      timer = Timer.periodic(const Duration(minutes: 1), (_) => controller.add(clock.now()));
    },
    onCancel: () => timer?.cancel(),
  );
  return controller.stream;
}

/// The Today view (specs/003 T107): the day is the clinic's, in its own time zone, and it moves on
/// by itself each minute.
class WatchTodayUsecase extends StreamUsecase<TodayView, String> {
  const WatchTodayUsecase({required this.repo, required this.clock});

  final DoctorsRepo repo;
  final ClockService clock;

  @override
  Stream<Either<Failure, TodayView>> call({required String params}) {
    return combineLatest3<
      Either<Failure, List<DoctorWeekEntry>>,
      Either<Failure, ClinicCalendarEntity>,
      DateTime,
      Either<Failure, TodayView>
    >(repo.watchBranchWeek(params), repo.watchClinicCalendar(), minuteTicker(clock), (
      Either<Failure, List<DoctorWeekEntry>> week,
      Either<Failure, ClinicCalendarEntity> calendar,
      DateTime instant,
    ) {
      final Failure? failure =
          week.fold((Failure f) => f, (_) => null) ?? calendar.fold((Failure f) => f, (_) => null);
      if (failure != null) {
        return Left<Failure, TodayView>(failure);
      }
      final List<DoctorWeekEntry> entries = week.getOrElse(() => const <DoctorWeekEntry>[]);
      final ClinicCalendarEntity cal = calendar.getOrElse(
        () => const ClinicCalendarEntity(
          timezone: ClinicCalendarEntity.defaultTimezone,
          weekStart: 6,
        ),
      );
      final ClinicNow now = ClinicTime.at(instant, cal.timezone);
      final List<DoctorDay> days = ScheduleResolver.dayView(
        doctors: <DoctorEntity>[for (final DoctorWeekEntry e in entries) e.doctor],
        schedules: <ScheduleEntity>[for (final DoctorWeekEntry e in entries) ...e.schedules],
        periods: <PeriodEntity>[for (final DoctorWeekEntry e in entries) ...e.periods],
        branchId: params,
        date: now.date,
        nowMinutes: now.minutes,
      );
      return Right<Failure, TodayView>(TodayView(now: now, days: days));
    });
  }
}

class WatchBranchWeekUsecase extends StreamUsecase<List<DoctorWeekEntry>, String> {
  const WatchBranchWeekUsecase({required this.repo});

  final DoctorsRepo repo;

  @override
  Stream<Either<Failure, List<DoctorWeekEntry>>> call({required String params}) =>
      repo.watchBranchWeek(params);
}
