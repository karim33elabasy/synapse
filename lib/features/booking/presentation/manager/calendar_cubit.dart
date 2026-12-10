import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/region/clinic_rules.dart';
import 'package:synapse/core/region/clinic_rules_usecases.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/booking/domain/entities/doctor_hours.dart';
import 'package:synapse/features/booking/domain/params/booking_params.dart';
import 'package:synapse/features/booking/domain/rules/free_times.dart';
import 'package:synapse/features/booking/domain/usecases/booking_usecases.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/usecases/doctor_usecases.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';
import 'package:synapse/features/queue/domain/params/queue_params.dart';
import 'package:synapse/features/queue/domain/usecases/queue_usecases.dart';

class CalendarState extends Equatable {
  const CalendarState({
    this.loaded = false,
    this.today,
    this.nowMin = 0,
    this.day,
    this.rules = const ClinicRules(),
    this.doctors = const <DoctorEntity>[],
    this.calendar = const DayCalendar(appointments: <AppointmentEntity>[], clashIds: <String>{}),
    this.weekDoctorId,
    this.week = const <AppointmentEntity>[],
    this.confirm = const ConfirmList(day: null, appointments: <AppointmentEntity>[]),
    this.settings = const <String, BookingSettings>{},
    this.hours = const <String, DoctorHours>{},
    this.failure,
    this.busy = false,
    this.done = 0,
  });

  final bool loaded;
  final DateTime? today;
  final int nowMin;

  /// The day shown on the Day tab.
  final DateTime? day;
  final ClinicRules rules;
  final List<DoctorEntity> doctors;
  final DayCalendar calendar;
  final String? weekDoctorId;
  final List<AppointmentEntity> week;
  final ConfirmList confirm;
  final Map<String, BookingSettings> settings;

  /// Each doctor's schedules and periods (the day grid's working-hours bands).
  final Map<String, DoctorHours> hours;
  final Failure? failure;
  final bool busy;

  /// Counts finished actions, so the screen can react to each one.
  final int done;

  BookingSettings settingsOf(String doctorId) => settings[doctorId] ?? rules.booking;

  /// The first day of the week holding [day], by the clinic's week start.
  DateTime weekStartOf(DateTime day) {
    final int back = (day.weekday - rules.weekStart + 7) % 7;
    return DateTime(day.year, day.month, day.day - back);
  }

  /// Late: still booked on today's list after the start plus the doctor's late limit.
  bool isLate(AppointmentEntity a) =>
      day != null &&
      day == today &&
      (a.status == AppointmentStatus.booked || a.status == AppointmentStatus.confirmed) &&
      a.startsMin != null &&
      nowMin > a.startsMin! + settingsOf(a.doctorId).lateAfterMin;

  /// Today's late appointments, offered together as "didn't come".
  List<AppointmentEntity> get lateToClose => calendar.appointments.where(isLate).toList();

  CalendarState copyWith({
    bool? loaded,
    DateTime? today,
    int? nowMin,
    DateTime? day,
    ClinicRules? rules,
    List<DoctorEntity>? doctors,
    DayCalendar? calendar,
    String? Function()? weekDoctorId,
    List<AppointmentEntity>? week,
    ConfirmList? confirm,
    Map<String, BookingSettings>? settings,
    Map<String, DoctorHours>? hours,
    Failure? Function()? failure,
    bool? busy,
    int? done,
  }) => CalendarState(
    loaded: loaded ?? this.loaded,
    today: today ?? this.today,
    nowMin: nowMin ?? this.nowMin,
    day: day ?? this.day,
    rules: rules ?? this.rules,
    doctors: doctors ?? this.doctors,
    calendar: calendar ?? this.calendar,
    weekDoctorId: weekDoctorId != null ? weekDoctorId() : this.weekDoctorId,
    week: week ?? this.week,
    confirm: confirm ?? this.confirm,
    settings: settings ?? this.settings,
    hours: hours ?? this.hours,
    failure: failure != null ? failure() : this.failure,
    busy: busy ?? this.busy,
    done: done ?? this.done,
  );

  @override
  List<Object?> get props => <Object?>[
    loaded,
    today,
    nowMin,
    day,
    rules,
    doctors,
    calendar,
    weekDoctorId,
    week,
    confirm,
    settings,
    hours,
    failure,
    busy,
    done,
  ];
}

/// The calendar (specs/004 T054, T059): a branch's day, a doctor's week and "Confirm tomorrow".
class CalendarCubit extends Cubit<CalendarState> {
  CalendarCubit({
    required this.branchId,
    required this.member,
    required this.clock,
    required this.watchClinicRulesUsecase,
    required this.watchDoctorsUsecase,
    required this.watchDayCalendarUsecase,
    required this.watchDoctorWeekUsecase,
    required this.watchConfirmListUsecase,
    required this.watchBookingSettingsUsecase,
    required this.watchFreeTimesUsecase,
    required this.watchDoctorHoursUsecase,
    required this.rescheduleUsecase,
    required this.cancelUsecase,
    required this.markNoShowUsecase,
    required this.recordConfirmCallUsecase,
    required this.arriveUsecase,
    this.answerRequestUsecase,
  }) : super(const CalendarState());

  final String branchId;
  final CurrentMember? member;
  final ClockService clock;
  final WatchClinicRulesUsecase watchClinicRulesUsecase;
  final WatchDoctorsUsecase watchDoctorsUsecase;
  final WatchDayCalendarUsecase watchDayCalendarUsecase;
  final WatchDoctorWeekUsecase watchDoctorWeekUsecase;
  final WatchConfirmListUsecase watchConfirmListUsecase;
  final WatchBookingSettingsUsecase watchBookingSettingsUsecase;
  final WatchFreeTimesUsecase watchFreeTimesUsecase;
  final WatchDoctorHoursUsecase watchDoctorHoursUsecase;
  final RescheduleAppointmentUsecase rescheduleUsecase;
  final CancelAppointmentUsecase cancelUsecase;
  final MarkNoShowUsecase markNoShowUsecase;
  final RecordConfirmCallUsecase recordConfirmCallUsecase;
  final ArriveUsecase arriveUsecase;

  /// Confirm / Decline on a website request that holds a place (specs/024 FR-034a); null hides them.
  final AnswerRequestUsecase? answerRequestUsecase;

  final List<StreamSubscription<dynamic>> _subs = <StreamSubscription<dynamic>>[];
  StreamSubscription<dynamic>? _day;
  StreamSubscription<dynamic>? _week;
  StreamSubscription<dynamic>? _confirm;
  final Map<String, StreamSubscription<dynamic>> _settings =
      <String, StreamSubscription<dynamic>>{};
  final Map<String, StreamSubscription<dynamic>> _hours = <String, StreamSubscription<dynamic>>{};
  Timer? _timer;

  void start() {
    _subs.add(
      watchClinicRulesUsecase(params: const NoParams()).listen((Either<Failure, ClinicRules> r) {
        if (isClosed) {
          return;
        }
        r.fold((Failure f) => emit(state.copyWith(failure: () => f)), (ClinicRules c) {
          final bool first = state.today == null;
          emit(state.copyWith(rules: c));
          _tick();
          if (first) {
            goToday();
            _watchConfirm();
          }
        });
      }),
    );
    _subs.add(
      watchDoctorsUsecase(params: const WatchDoctorsParams())
          .listen((Either<Failure, List<DoctorEntity>> r) {
            if (isClosed) {
              return;
            }
            r.fold((_) {}, (List<DoctorEntity> l) {
              final List<DoctorEntity> here = l
                  .where((DoctorEntity d) => d.isActive && d.worksIn(branchId))
                  .toList();
              emit(state.copyWith(doctors: here));
              for (final DoctorEntity d in here) {
                _watchSettings(d.id);
              }
              if (state.weekDoctorId == null && here.isNotEmpty) {
                chooseWeekDoctor(here.first.id);
              }
            });
          }),
    );
    _timer = Timer.periodic(const Duration(minutes: 1), (_) => _tick());
  }

  void _tick() {
    if (isClosed) {
      return;
    }
    final ClinicNow now = ClinicTime.at(clock.now(), state.rules.timezone);
    final bool newDay = state.today != null && state.today != now.date;
    emit(state.copyWith(today: now.date, nowMin: now.minutes));
    if (newDay) {
      _watchConfirm();
    }
  }

  void _watchSettings(String doctorId) {
    if (!_hours.containsKey(doctorId)) {
      _hours[doctorId] = watchDoctorHoursUsecase(params: doctorId)
          .listen((Either<Failure, DoctorHours> r) {
            if (!isClosed) {
              r.fold((_) {}, (DoctorHours h) {
                emit(state.copyWith(hours: <String, DoctorHours>{...state.hours, doctorId: h}));
              });
            }
          });
    }
    if (_settings.containsKey(doctorId)) {
      return;
    }
    _settings[doctorId] = watchBookingSettingsUsecase(params: doctorId).listen((
      Either<Failure, BookingSettings> r,
    ) {
      if (!isClosed) {
        r.fold((_) {}, (BookingSettings s) {
          emit(state.copyWith(settings: <String, BookingSettings>{...state.settings, doctorId: s}));
        });
      }
    });
  }

  void goToday() {
    final DateTime? t = state.today;
    if (t != null) {
      showDay(t);
    }
  }

  void moveDay(int delta) {
    final DateTime? d = state.day ?? state.today;
    if (d != null) {
      showDay(DateTime(d.year, d.month, d.day + delta));
    }
  }

  void showDay(DateTime d) {
    final DateTime day = DateTime(d.year, d.month, d.day);
    emit(state.copyWith(day: day));
    unawaited(_day?.cancel());
    _day = watchDayCalendarUsecase(params: (branchId: branchId, day: day))
        .listen((Either<Failure, DayCalendar> r) {
          if (!isClosed) {
            r.fold(
              (Failure f) => emit(state.copyWith(failure: () => f)),
              (DayCalendar c) => emit(state.copyWith(calendar: c, loaded: true)),
            );
          }
        });
    _watchWeek();
  }

  void chooseWeekDoctor(String id) {
    emit(state.copyWith(weekDoctorId: () => id));
    _watchWeek();
  }

  void _watchWeek() {
    final String? id = state.weekDoctorId;
    final DateTime? d = state.day ?? state.today;
    if (id == null || d == null) {
      return;
    }
    unawaited(_week?.cancel());
    _week = watchDoctorWeekUsecase(params: (doctorId: id, weekStart: state.weekStartOf(d)))
        .listen((Either<Failure, List<AppointmentEntity>> r) {
          if (!isClosed) {
            r.fold((_) {}, (List<AppointmentEntity> l) => emit(state.copyWith(week: l)));
          }
        });
  }

  void _watchConfirm() {
    final DateTime? t = state.today;
    if (t == null) {
      return;
    }
    unawaited(_confirm?.cancel());
    _confirm = watchConfirmListUsecase(params: (branchId: branchId, today: t))
        .listen((Either<Failure, ConfirmList> r) {
          if (!isClosed) {
            r.fold((_) {}, (ConfirmList c) => emit(state.copyWith(confirm: c)));
          }
        });
  }

  /// Free times of the appointment's doctor on [day] (for "Change time").
  Stream<Either<Failure, List<FreeTime>>> freeTimes(AppointmentEntity a, DateTime day) {
    final int length = (a.startsMin != null && a.endsMin != null)
        ? (a.endsMin! - a.startsMin!) % (24 * 60)
        : 0;
    return watchFreeTimesUsecase(
      params: FreeTimesParams(
        doctorId: a.doctorId,
        branchId: a.branchId,
        day: day,
        minutes: length,
        notBeforeMin: day == state.today ? state.nowMin : null,
      ),
    );
  }

  Future<bool> _run<T>(Future<Either<Failure, T>> Function() f) async {
    emit(state.copyWith(busy: true, failure: () => null));
    final Either<Failure, T> r = await f();
    if (isClosed) {
      return false;
    }
    return r.fold(
      (Failure e) {
        emit(state.copyWith(busy: false, failure: () => e));
        return false;
      },
      (_) {
        emit(state.copyWith(busy: false, done: state.done + 1));
        return true;
      },
    );
  }

  /// Moves [a] to [startsMin] on [day], with [doctorId] when it changes doctor (drag and drop).
  Future<bool> reschedule(AppointmentEntity a, DateTime day, int startsMin, {String? doctorId}) =>
      _run<Unit>(
        () => rescheduleUsecase(
          params: RescheduleParams(
            member: member,
            appointment: a,
            date: day,
            startsMin: startsMin,
            doctorId: doctorId,
            settings: state.settingsOf(doctorId ?? a.doctorId),
          ),
        ),
      );

  Future<bool> cancel(AppointmentEntity a, ({String code, String text}) reason) => _run<Unit>(
    () => cancelUsecase(
      params: CancelParams(
        member: member,
        appointment: a,
        reasonCode: reason.code,
        reasonText: reason.text,
      ),
    ),
  );

  /// Confirm (it becomes a booking) or Decline (with [reason]; the place is freed) a website request.
  Future<bool> answerRequest(AppointmentEntity a, {required bool confirm, String? reason}) {
    final AnswerRequestUsecase? u = answerRequestUsecase;
    if (u == null) {
      return Future<bool>.value(false);
    }
    return _run<Unit>(
      () => u(
        params: AnswerRequestParams(
          member: member,
          appointment: a,
          confirm: confirm,
          reason: reason,
        ),
      ),
    );
  }

  Future<bool> noShow(List<AppointmentEntity> list) =>
      _run<Unit>(() => markNoShowUsecase(params: (member: member, appointments: list)));

  Future<bool> arrive(AppointmentEntity a) => _run<TicketEntity>(
    () => arriveUsecase(
      params: ArriveParams(member: member, appointment: a, settings: state.settingsOf(a.doctorId)),
    ),
  );

  Future<bool> confirmCall(
    AppointmentEntity a,
    ConfirmOutcome outcome, [
    ({String code, String text})? reason,
  ]) => _run<Unit>(
    () => recordConfirmCallUsecase(
      params: ConfirmCallParams(
        member: member,
        appointment: a,
        outcome: outcome,
        reasonCode: reason?.code,
        reasonText: reason?.text,
      ),
    ),
  );

  @override
  Future<void> close() async {
    _timer?.cancel();
    await Future.wait(<Future<void>>[
      for (final StreamSubscription<dynamic> s in <StreamSubscription<dynamic>?>[
        ..._subs,
        _day,
        _week,
        _confirm,
        ..._settings.values,
        ..._hours.values,
      ].whereType<StreamSubscription<dynamic>>())
        s.cancel(),
    ]);
    return super.close();
  }
}
