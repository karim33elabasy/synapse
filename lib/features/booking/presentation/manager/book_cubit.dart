import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/booking_policy.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/region/clinic_rules.dart';
import 'package:synapse/core/region/clinic_rules_usecases.dart';
import 'package:synapse/core/region/visit_settings.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/booking/domain/params/booking_params.dart';
import 'package:synapse/features/booking/domain/rules/booking_numbers.dart';
import 'package:synapse/features/booking/domain/rules/follow_up_policy.dart';
import 'package:synapse/features/booking/domain/rules/free_times.dart';
import 'package:synapse/features/booking/domain/rules/period_capacity.dart';
import 'package:synapse/features/booking/domain/usecases/booking_usecases.dart';
import 'package:synapse/features/catalog/domain/entities/department_entity.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';
import 'package:synapse/features/catalog/domain/usecases/catalog_usecases.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_branch_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_service_rule_entity.dart';
import 'package:synapse/features/doctors/domain/entities/period_entity.dart';
import 'package:synapse/features/doctors/domain/rules/offered_services.dart';
import 'package:synapse/features/doctors/domain/usecases/doctor_usecases.dart';
import 'package:synapse/features/doctors/domain/usecases/period_usecases.dart';
import 'package:synapse/features/patients/domain/entities/patient_summary_entity.dart';
import 'package:synapse/features/patients/domain/usecases/watch_patients_usecase.dart';

/// What the sheet still needs before it can save.
enum BookMissing { patient, doctor, time, period }

class BookState extends Equatable {
  const BookState({
    this.patient,
    this.patientResults = const <PatientSummaryEntity>[],
    this.services = const <ServiceEntity>[],
    this.departments = const <DepartmentEntity>[],
    this.departmentId,
    this.advice,
    this.nextFree = const <String, DateTime>{},
    this.doctors = const <DoctorEntity>[],
    this.rules = const <DoctorServiceRuleEntity>[],
    this.doctor,
    this.branches = const <DoctorBranchEntity>[],
    this.branchId,
    this.today,
    this.day,
    this.freeTimes = const <FreeTime>[],
    this.dayChoices = const <DayChoice>[],
    this.time,
    this.kind = AppointmentKind.newVisit,
    this.source = AppointmentSource.desk,
    this.settings = const BookingSettings(),
    this.settingsDoctorId,
    this.periods = const <PeriodDay>[],
    this.period,
    this.decision,
    this.failure,
    this.missing,
    this.busy = false,
    this.sameDayAsked = false,
    this.savedId,
    this.savedNo,
    this.servicesLoaded = false,
    this.doctorsLoaded = false,
  });

  final PatientSummaryEntity? patient;
  final List<PatientSummaryEntity> patientResults;
  final List<ServiceEntity> services;
  final List<DepartmentEntity> departments;

  /// The specialty chosen to find a doctor (null = every doctor).
  final String? departmentId;

  /// New visit or follow-up, suggested from the clinic's rules, with the reason.
  final VisitAdvice? advice;

  /// The first day each doctor of the chosen specialty has a free time (doctor id → day).
  final Map<String, DateTime> nextFree;
  final List<DoctorEntity> doctors;
  final List<DoctorServiceRuleEntity> rules;
  final DoctorEntity? doctor;
  final List<DoctorBranchEntity> branches;
  final String? branchId;

  /// The clinic's today, in its own time zone.
  final DateTime? today;
  final DateTime? day;
  final List<FreeTime> freeTimes;

  /// The next 14 days of the chosen doctor, with their free-time counts.
  final List<DayChoice> dayChoices;
  final FreeTime? time;
  final AppointmentKind kind;
  final AppointmentSource source;
  final BookingSettings settings;

  /// The doctor [settings] were resolved for; until it matches the chosen doctor, the sheet does not
  /// show any booking step (no step of the previous doctor's system stays on screen).
  final String? settingsDoctorId;

  /// The doctor's periods of the chosen day, each with its load (period / booking-order policies).
  final List<PeriodDay> periods;

  /// The period chosen for the booking.
  final PeriodEntity? period;

  /// What the last period booking attempt decided (full, needs approval, ...); null when it booked or none was tried.
  final BookDecision? decision;
  final Failure? failure;
  final BookMissing? missing;
  final bool busy;
  final bool sameDayAsked;
  final String? savedId;

  /// The turn number a booking-order booking was given (shown in the confirmation).
  final int? savedNo;
  final bool servicesLoaded;
  final bool doctorsLoaded;

  /// The times grid applies: fixed time, and mixed (times, with walk-ins seen between them).
  bool get showsTimes =>
      settings.policy == BookingPolicy.fixedTime || settings.policy == BookingPolicy.mixed;

  /// The periods list applies: a period, or a period with a turn number (booking order).
  bool get showsPeriods =>
      settings.policy == BookingPolicy.period || settings.policy == BookingPolicy.bookingOrder;

  /// The chosen doctor's own policy has arrived: the booking steps can follow it.
  bool get policyReady => doctor != null && settingsDoctorId == doctor!.id;

  /// The turn number the next booking in [d] gets (booking order): 1 + the highest number held.
  int nextNoIn(PeriodDay d) => nextBookingNo(d.lites, periodId: d.period.id);

  /// Walk-in-only doctors take no future booking: reception points to the Walk-in action.
  bool get walkInOnly => settings.policy == BookingPolicy.walkIn;

  /// Services and doctors have arrived at least once (so an empty list means "none yet").
  bool get loadedLists => servicesLoaded && doctorsLoaded;

  /// The doctors who work at the branch, of the chosen specialty; soonest free first when known.
  List<DoctorEntity> get doctorsToChoose {
    final List<DoctorEntity> list = <DoctorEntity>[
      for (final DoctorEntity d in doctors)
        if (d.isActive &&
            (branchId == null || d.worksIn(branchId!)) &&
            (departmentId == null || d.departmentId == departmentId))
          d,
    ];
    if (departmentId != null) {
      final DateTime far = DateTime(9999);
      list.sort(
        (DoctorEntity a, DoctorEntity b) =>
            (nextFree[a.id] ?? far).compareTo(nextFree[b.id] ?? far),
      );
    }
    return list;
  }

  /// Specialties that have at least one active doctor.
  List<DepartmentEntity> get departmentsWithDoctors => <DepartmentEntity>[
    for (final DepartmentEntity dep in departments)
      if (dep.isActive && doctors.any((DoctorEntity d) => d.isActive && d.departmentId == dep.id))
        dep,
  ];

  /// The service the visit opens with, chosen by the system (never typed by reception): the doctor's
  /// follow-up service for a follow-up, else the consultation of the doctor's specialty. Null when the
  /// clinic has none: the slot then uses the default length and services are added at checkout.
  ServiceEntity? get entryService {
    final DoctorEntity? d = doctor;
    if (d == null) {
      return null;
    }
    final List<ServiceEntity> offered = OfferedServices.resolve(
      doctor: d,
      allServices: services,
      rules: rules,
    );
    ServiceEntity? pick(ServiceType t) {
      for (final ServiceEntity s in offered) {
        if (s.serviceType == t && s.departmentId == d.departmentId) {
          return s;
        }
      }
      for (final ServiceEntity s in offered) {
        if (s.serviceType == t) {
          return s;
        }
      }
      return null;
    }

    return (kind == AppointmentKind.followUp ? pick(ServiceType.followUp) : null) ??
        pick(ServiceType.consultation);
  }

  BookState copyWith({
    PatientSummaryEntity? Function()? patient,
    List<PatientSummaryEntity>? patientResults,
    List<ServiceEntity>? services,
    List<DepartmentEntity>? departments,
    String? Function()? departmentId,
    VisitAdvice? Function()? advice,
    Map<String, DateTime>? nextFree,
    List<DoctorEntity>? doctors,
    List<DoctorServiceRuleEntity>? rules,
    DoctorEntity? Function()? doctor,
    List<DoctorBranchEntity>? branches,
    String? Function()? branchId,
    DateTime? today,
    DateTime? Function()? day,
    List<FreeTime>? freeTimes,
    List<DayChoice>? dayChoices,
    FreeTime? Function()? time,
    AppointmentKind? kind,
    AppointmentSource? source,
    BookingSettings? settings,
    String? Function()? settingsDoctorId,
    List<PeriodDay>? periods,
    PeriodEntity? Function()? period,
    BookDecision? Function()? decision,
    Failure? Function()? failure,
    BookMissing? Function()? missing,
    bool? busy,
    bool? sameDayAsked,
    String? savedId,
    int? savedNo,
    bool? servicesLoaded,
    bool? doctorsLoaded,
  }) => BookState(
    patient: patient != null ? patient() : this.patient,
    patientResults: patientResults ?? this.patientResults,
    services: services ?? this.services,
    departments: departments ?? this.departments,
    departmentId: departmentId != null ? departmentId() : this.departmentId,
    advice: advice != null ? advice() : this.advice,
    nextFree: nextFree ?? this.nextFree,
    doctors: doctors ?? this.doctors,
    rules: rules ?? this.rules,
    doctor: doctor != null ? doctor() : this.doctor,
    branches: branches ?? this.branches,
    branchId: branchId != null ? branchId() : this.branchId,
    today: today ?? this.today,
    day: day != null ? day() : this.day,
    freeTimes: freeTimes ?? this.freeTimes,
    dayChoices: dayChoices ?? this.dayChoices,
    time: time != null ? time() : this.time,
    kind: kind ?? this.kind,
    source: source ?? this.source,
    settings: settings ?? this.settings,
    settingsDoctorId: settingsDoctorId != null ? settingsDoctorId() : this.settingsDoctorId,
    periods: periods ?? this.periods,
    period: period != null ? period() : this.period,
    decision: decision != null ? decision() : this.decision,
    failure: failure != null ? failure() : this.failure,
    missing: missing != null ? missing() : this.missing,
    busy: busy ?? this.busy,
    sameDayAsked: sameDayAsked ?? this.sameDayAsked,
    savedId: savedId ?? this.savedId,
    savedNo: savedNo ?? this.savedNo,
    servicesLoaded: servicesLoaded ?? this.servicesLoaded,
    doctorsLoaded: doctorsLoaded ?? this.doctorsLoaded,
  );

  @override
  List<Object?> get props => <Object?>[
    patient,
    patientResults,
    services,
    departments,
    departmentId,
    advice,
    nextFree,
    doctors,
    rules,
    doctor,
    branches,
    branchId,
    today,
    day,
    freeTimes,
    dayChoices,
    time,
    kind,
    source,
    settings,
    settingsDoctorId,
    periods,
    period,
    decision,
    failure,
    missing,
    busy,
    sameDayAsked,
    savedId,
    savedNo,
    servicesLoaded,
    doctorsLoaded,
  ];
}

/// The Book sheet (specs/004 T033): patient, service, doctor, branch, day, time, then save.
class BookCubit extends Cubit<BookState> {
  BookCubit({
    required this.watchPatientsUsecase,
    required this.watchServicesUsecase,
    required this.watchDoctorsUsecase,
    required this.watchAllServiceRulesUsecase,
    required this.watchBranchesUsecase,
    required this.watchClinicRulesUsecase,
    required this.watchBookingSettingsUsecase,
    required this.watchFreeTimesUsecase,
    required this.watchDayChoicesUsecase,
    required this.adviseVisitKindUsecase,
    this.watchDepartmentsUsecase,
    required this.bookAppointmentUsecase,
    this.watchResolvedPolicyUsecase,
    this.watchDoctorPeriodsUsecase,
    this.bookPeriodUsecase,
    required this.clock,
    required this.member,
  }) : super(const BookState());

  final WatchPatientsUsecase watchPatientsUsecase;
  final WatchServicesUsecase watchServicesUsecase;
  final WatchDoctorsUsecase watchDoctorsUsecase;
  final WatchAllServiceRulesUsecase watchAllServiceRulesUsecase;
  final WatchBranchesUsecase watchBranchesUsecase;
  final WatchClinicRulesUsecase watchClinicRulesUsecase;
  final WatchBookingSettingsUsecase watchBookingSettingsUsecase;
  final WatchFreeTimesUsecase watchFreeTimesUsecase;
  final WatchDayChoicesUsecase watchDayChoicesUsecase;
  final AdviseVisitKindUsecase adviseVisitKindUsecase;
  final WatchDepartmentsUsecase? watchDepartmentsUsecase;
  final BookAppointmentUsecase bookAppointmentUsecase;
  final WatchResolvedPolicyUsecase? watchResolvedPolicyUsecase;
  final WatchDoctorPeriodsUsecase? watchDoctorPeriodsUsecase;
  final BookPeriodUsecase? bookPeriodUsecase;
  final ClockService clock;
  final CurrentMember? member;

  final List<StreamSubscription<dynamic>> _subs = <StreamSubscription<dynamic>>[];
  StreamSubscription<dynamic>? _patients;
  StreamSubscription<dynamic>? _settings;
  StreamSubscription<dynamic>? _free;
  StreamSubscription<dynamic>? _days;
  StreamSubscription<dynamic>? _periods;
  final List<StreamSubscription<dynamic>> _nextFreeSubs = <StreamSubscription<dynamic>>[];
  String? _daysKey;
  ClinicRules _clinic = const ClinicRules();

  void _on<T>(Stream<Either<Failure, T>> s, void Function(T v) f) {
    _subs.add(
      s.listen((Either<Failure, T> r) {
        if (!isClosed) {
          r.fold((Failure e) => emit(state.copyWith(failure: () => e)), f);
        }
      }),
    );
  }

  /// Starts the lists; [patient] is preselected when the sheet opens from a patient.
  /// [doctorId], [day] and [kind] prefill the sheet ("book the next visit" after checkout).
  String? _wantDoctor;

  void start({
    PatientSummaryEntity? patient,
    String? doctorId,
    DateTime? day,
    AppointmentKind? kind,
  }) {
    _wantDoctor = doctorId;
    if (patient != null) {
      emit(state.copyWith(patient: () => patient));
    }
    if (day != null) {
      emit(state.copyWith(day: () => DateTime(day.year, day.month, day.day)));
    }
    if (kind != null) {
      emit(state.copyWith(kind: kind));
    }
    _on(watchClinicRulesUsecase(params: const NoParams()), (ClinicRules c) {
      _clinic = c;
      final DateTime today = ClinicTime.at(clock.now(), c.timezone).date;
      emit(state.copyWith(today: today, day: () => state.day ?? today));
      _watchFree();
    });
    _on(
      watchServicesUsecase(params: const WatchServicesParams()),
      (List<ServiceEntity> s) =>
          emit(state.copyWith(services: s.where((e) => e.isActive).toList(), servicesLoaded: true)),
    );
    _on(watchDoctorsUsecase(params: const WatchDoctorsParams()), (List<DoctorEntity> d) {
      emit(state.copyWith(doctors: d, doctorsLoaded: true));
      final String? want = _wantDoctor;
      if (want != null && state.doctor == null) {
        _wantDoctor = null;
        for (final DoctorEntity x in d) {
          if (x.id == want) {
            chooseDoctor(x);
          }
        }
      }
    });
    _on(
      watchAllServiceRulesUsecase(params: const NoParams()),
      (List<DoctorServiceRuleEntity> r) => emit(state.copyWith(rules: r)),
    );
    final WatchDepartmentsUsecase? deps = watchDepartmentsUsecase;
    if (deps != null) {
      _on(
        deps(params: const NoParams()),
        (List<DepartmentEntity> d) => emit(state.copyWith(departments: d)),
      );
    }
    _on(watchBranchesUsecase(params: const NoParams()), (List<DoctorBranchEntity> b) {
      final String? before = state.branchId;
      emit(
        state.copyWith(
          branches: b,
          branchId: () => state.branchId ?? (b.isEmpty ? null : b.first.id),
        ),
      );
      // A doctor prefilled before the branches arrived was resolved without a branch: resolve again
      // so a branch-level policy is not missed.
      final DoctorEntity? d = state.doctor;
      if (before == null && state.branchId != null && d != null) {
        chooseDoctor(d);
      }
    });
  }

  void searchPatients(String query) {
    unawaited(_patients?.cancel());
    if (query.trim().isEmpty) {
      emit(state.copyWith(patientResults: const <PatientSummaryEntity>[]));
      return;
    }
    _patients = watchPatientsUsecase(params: WatchPatientsParams(query: query, limit: 6)).listen((
      Either<Failure, List<PatientSummaryEntity>> r,
    ) {
      if (!isClosed) {
        r.fold((_) {}, (List<PatientSummaryEntity> l) => emit(state.copyWith(patientResults: l)));
      }
    });
  }

  void choosePatient(PatientSummaryEntity? p) {
    emit(
      state.copyWith(
        patient: () => p,
        patientResults: const <PatientSummaryEntity>[],
        missing: () => null,
      ),
    );
    unawaited(_advise());
  }

  /// A specialty narrows the doctors to its own, soonest free first. Null shows every doctor.
  void chooseDepartment(String? id) {
    final DoctorEntity? d = state.doctor;
    emit(state.copyWith(departmentId: () => id, nextFree: const <String, DateTime>{}));
    if (d != null && id != null && d.departmentId != id) {
      unawaited(_settings?.cancel());
      emit(
        state.copyWith(
          doctor: () => null,
          time: () => null,
          period: () => null,
          decision: () => null,
          settingsDoctorId: () => null,
          freeTimes: const <FreeTime>[],
          periods: const <PeriodDay>[],
          advice: () => null,
        ),
      );
    }
    _watchNextFree();
  }

  /// The first free day of each doctor of the chosen specialty (to list the soonest first).
  void _watchNextFree() {
    for (final StreamSubscription<dynamic> s in _nextFreeSubs) {
      unawaited(s.cancel());
    }
    _nextFreeSubs.clear();
    final DateTime? today = state.today;
    final String? branch = state.branchId;
    if (state.departmentId == null || today == null || branch == null) {
      return;
    }
    for (final DoctorEntity d in state.doctorsToChoose.take(8)) {
      _nextFreeSubs.add(
        watchDayChoicesUsecase(
          params: DayChoicesParams(
            doctorId: d.id,
            branchId: branch,
            from: today,
            minutes: state.settings.defaultMinutes,
            nowMin: ClinicTime.at(clock.now(), _clinic.timezone).minutes,
          ),
        ).listen((Either<Failure, List<DayChoice>> r) {
          if (isClosed) {
            return;
          }
          r.fold((_) {}, (List<DayChoice> l) {
            final DayChoice? first = l.where((DayChoice c) => c.free > 0).firstOrNull;
            final Map<String, DateTime> next = <String, DateTime>{...state.nextFree};
            if (first == null) {
              next.remove(d.id);
            } else {
              next[d.id] = first.day;
            }
            emit(state.copyWith(nextFree: next));
          });
        }),
      );
    }
  }

  /// A new doctor (or the same one at another branch) starts the booking steps over: nothing chosen
  /// for the previous doctor's system stays filled, and no step shows until this doctor's policy
  /// (doctor > department > branch > institution) has arrived.
  void chooseDoctor(DoctorEntity d) {
    emit(
      state.copyWith(
        doctor: () => d,
        missing: () => null,
        time: () => null,
        period: () => null,
        decision: () => null,
        settingsDoctorId: () => null,
        freeTimes: const <FreeTime>[],
        periods: const <PeriodDay>[],
        failure: () => null,
      ),
    );
    unawaited(_settings?.cancel());
    final WatchResolvedPolicyUsecase? resolved = watchResolvedPolicyUsecase;
    final Stream<Either<Failure, BookingSettings>> settings = resolved != null
        ? resolved(params: (doctorId: d.id, branchId: state.branchId))
        : watchBookingSettingsUsecase(params: d.id);
    _settings = settings.listen((Either<Failure, BookingSettings> r) {
      if (!isClosed) {
        r.fold((_) {}, (BookingSettings s) {
          final BookingSettings before = state.settings;
          final bool first = state.settingsDoctorId != d.id;
          final bool systemChanged = before.policy != s.policy;
          emit(
            state.copyWith(
              settings: s,
              settingsDoctorId: () => d.id,
              // The owner changed the system while the sheet is open: drop what no longer applies.
              time: systemChanged && !first ? () => null : null,
              period: systemChanged && !first ? () => null : null,
            ),
          );
          // Slot length or system may differ from the previous doctor's: recount the free times.
          if (first || systemChanged || before.defaultMinutes != s.defaultMinutes) {
            _daysKey = null;
            _watchFree();
          }
          unawaited(_advise());
        });
      }
    });
    _watchFree();
  }

  void chooseBranch(String id) {
    emit(state.copyWith(branchId: () => id, time: () => null, period: () => null));
    final DoctorEntity? d = state.doctor;
    if (d != null && watchResolvedPolicyUsecase != null) {
      chooseDoctor(d);
      return;
    }
    _watchFree();
  }

  void chooseDay(DateTime d) {
    emit(
      state.copyWith(
        day: () => DateTime(d.year, d.month, d.day),
        time: () => null,
        period: () => null,
        decision: () => null,
      ),
    );
    _watchFree();
    unawaited(_advise());
  }

  void choosePeriod(PeriodEntity p) =>
      emit(state.copyWith(period: () => p, decision: () => null, missing: () => null));

  void chooseTime(FreeTime t) => emit(state.copyWith(time: () => t, missing: () => null));

  void chooseKind(AppointmentKind k) {
    final int before = _minutes;
    emit(state.copyWith(kind: k));
    // A follow-up may have its own service with another length.
    if (_minutes != before) {
      emit(state.copyWith(time: () => null));
      _watchFree();
    }
  }

  void chooseSource(AppointmentSource s) => emit(state.copyWith(source: s));

  /// How the clinic starts a booking: specialty chips, the doctor list, or both.
  BookBy get bookBy => _clinic.visit.bookBy;

  int get _minutes => state.entryService?.durationMin ?? state.settings.defaultMinutes;

  void _watchFree() {
    unawaited(_free?.cancel());
    final DoctorEntity? d = state.doctor;
    final DateTime? day = state.day;
    final String? branch = state.branchId;
    if (d == null || day == null || branch == null) {
      emit(
        state.copyWith(
          freeTimes: const <FreeTime>[],
          dayChoices: const <DayChoice>[],
          periods: const <PeriodDay>[],
        ),
      );
      _daysKey = null;
      unawaited(_periods?.cancel());
      return;
    }
    _watchDays(d.id, branch);
    _watchPeriods(d.id, branch, day);
    final bool isToday = day == state.today;
    _free =
        watchFreeTimesUsecase(
          params: FreeTimesParams(
            doctorId: d.id,
            branchId: branch,
            day: day,
            minutes: _minutes,
            notBeforeMin: isToday ? ClinicTime.at(clock.now(), _clinic.timezone).minutes : null,
          ),
        ).listen((Either<Failure, List<FreeTime>> r) {
          if (isClosed) {
            return;
          }
          r.fold((Failure f) => emit(state.copyWith(failure: () => f)), (List<FreeTime> l) {
            final FreeTime? kept = state.time != null && l.contains(state.time) ? state.time : null;
            emit(state.copyWith(freeTimes: l, time: () => kept));
          });
        });
  }

  /// The doctor's periods of the chosen day with their load.
  void _watchPeriods(String doctorId, String branchId, DateTime day) {
    unawaited(_periods?.cancel());
    final WatchDoctorPeriodsUsecase? u = watchDoctorPeriodsUsecase;
    if (u == null) {
      return;
    }
    _periods = u(params: (doctorId: doctorId, branchId: branchId, date: day)).listen((
      Either<Failure, List<PeriodDay>> r,
    ) {
      if (!isClosed) {
        r.fold((_) {}, (List<PeriodDay> all) {
          // Today, a period that is already over cannot be booked.
          final int? nowMin = day == state.today
              ? ClinicTime.at(clock.now(), _clinic.timezone).minutes
              : null;
          final List<PeriodDay> l = nowMin == null
              ? all
              : all
                    .where((PeriodDay x) => x.period.startsMin + x.period.lengthMin > nowMin)
                    .toList();
          final String? chosen = state.period?.id;
          final bool kept = chosen != null && l.any((PeriodDay x) => x.period.id == chosen);
          emit(state.copyWith(periods: l, period: kept ? null : () => null));
        });
      }
    });
  }

  /// The day picker's counts: re-watched when the doctor, branch or service length changes.
  void _watchDays(String doctorId, String branchId) {
    final DateTime? today = state.today;
    if (today == null) {
      return;
    }
    final String key = '$doctorId|$branchId|$_minutes|$today';
    if (key == _daysKey) {
      return;
    }
    _daysKey = key;
    unawaited(_days?.cancel());
    _days =
        watchDayChoicesUsecase(
          params: DayChoicesParams(
            doctorId: doctorId,
            branchId: branchId,
            from: today,
            minutes: _minutes,
            nowMin: ClinicTime.at(clock.now(), _clinic.timezone).minutes,
          ),
        ).listen((Either<Failure, List<DayChoice>> r) {
          if (!isClosed) {
            r.fold((_) {}, (List<DayChoice> l) => emit(state.copyWith(dayChoices: l)));
          }
        });
  }

  /// Suggests new visit or follow-up from the clinic's rules and the patient's last visit with the doctor.
  /// The suggestion becomes the chosen type; reception can still change it.
  Future<void> _advise() async {
    final PatientSummaryEntity? p = state.patient;
    final DoctorEntity? d = state.doctor;
    final DateTime? day = state.day;
    if (p == null || d == null || day == null) {
      emit(state.copyWith(advice: () => null));
      return;
    }
    final Either<Failure, VisitAdvice> r = await adviseVisitKindUsecase(
      params: (contactId: p.id, doctorId: d.id, day: day),
    );
    if (isClosed) {
      return;
    }
    r.fold((_) {}, (VisitAdvice a) {
      final int before = _minutes;
      emit(state.copyWith(advice: () => a, kind: a.kind));
      if (_minutes != before) {
        emit(state.copyWith(time: () => null));
        _watchFree();
      }
    });
  }

  /// Saves by the chosen doctor's system: a time (fixed time, mixed) or a place in a period (period,
  /// booking order). A walk-in-only doctor takes no booking ahead, so nothing is saved.
  Future<void> submit({String? notes, bool sameDayConfirmed = false}) {
    if (state.policyReady && state.walkInOnly) {
      return Future<void>.value();
    }
    if (state.policyReady && state.showsPeriods) {
      return savePeriod(notes: notes, sameDayConfirmed: sameDayConfirmed);
    }
    return save(notes: notes, sameDayConfirmed: sameDayConfirmed);
  }

  Future<void> save({String? notes, bool sameDayConfirmed = false}) async {
    final BookMissing? missing = state.patient == null
        ? BookMissing.patient
        : state.doctor == null
        ? BookMissing.doctor
        : (state.time == null || state.day == null || state.branchId == null)
        ? BookMissing.time
        : null;
    if (missing != null) {
      emit(state.copyWith(missing: () => missing));
      return;
    }
    emit(state.copyWith(busy: true, failure: () => null, sameDayAsked: false));
    final Either<Failure, String> r = await bookAppointmentUsecase(
      params: BookParams(
        member: member,
        contactId: state.patient!.id,
        doctorId: state.doctor!.id,
        branchId: state.branchId!,
        // A free follow-up carries no service, so arrival makes no invoice and checkout pre-ticks nothing.
        itemId: state.kind == AppointmentKind.followUp && (state.advice?.free ?? false)
            ? null
            : state.entryService?.id,
        date: state.day!,
        startsMin: state.time!.startsMin,
        minutes: state.time!.endsMin - state.time!.startsMin,
        settings: state.settings,
        kind: state.kind,
        source: state.source,
        notes: notes,
        sameDayConfirmed: sameDayConfirmed,
        kindSuggested: state.advice?.kind,
        followUpOf: state.advice?.last?.visitId,
      ),
    );
    if (isClosed) {
      return;
    }
    r.fold(
      (Failure f) => f is SameDayBookingWarning
          ? emit(state.copyWith(busy: false, sameDayAsked: true))
          : emit(state.copyWith(busy: false, failure: () => f)),
      (String id) => emit(state.copyWith(busy: false, savedId: id)),
    );
  }

  /// Books the chosen period (period / booking-order policies). A full period reports its decision
  /// in [BookState.decision] and books nothing until [overbook] (extra) is confirmed.
  Future<void> savePeriod({
    String? notes,
    bool sameDayConfirmed = false,
    bool overbook = false,
    String? extraReasonCode,
    String? extraReasonText,
    String? extraApprovalId,
    String? appointmentId,
  }) async {
    final BookPeriodUsecase? u = bookPeriodUsecase;
    final BookMissing? missing = state.patient == null
        ? BookMissing.patient
        : state.doctor == null
        ? BookMissing.doctor
        : (state.period == null || state.day == null || state.branchId == null)
        ? BookMissing.period
        : null;
    if (u == null || missing != null) {
      emit(state.copyWith(missing: () => missing));
      return;
    }
    emit(
      state.copyWith(busy: true, failure: () => null, sameDayAsked: false, decision: () => null),
    );
    final bool numbered = state.settings.policy == BookingPolicy.bookingOrder;
    final PeriodDay? chosenDay = state.periods
        .where((PeriodDay x) => x.period.id == state.period!.id)
        .firstOrNull;
    final int? expectedNo = numbered && chosenDay != null ? state.nextNoIn(chosenDay) : null;
    final Either<Failure, BookPeriodOutcome> r = await u(
      params: BookPeriodParams(
        member: member,
        contactId: state.patient!.id,
        doctorId: state.doctor!.id,
        branchId: state.branchId!,
        date: state.day!,
        period: state.period!,
        mode: numbered ? AppointmentBookingMode.bookingOrder : AppointmentBookingMode.period,
        itemId: state.kind == AppointmentKind.followUp && (state.advice?.free ?? false)
            ? null
            : state.entryService?.id,
        kind: state.kind,
        source: state.source,
        notes: notes,
        kindSuggested: state.advice?.kind,
        followUpOf: state.advice?.last?.visitId,
        sameDayConfirmed: sameDayConfirmed,
        overbook: overbook,
        extraReasonCode: extraReasonCode,
        extraReasonText: extraReasonText,
        extraApprovalId: extraApprovalId,
        appointmentId: appointmentId,
      ),
    );
    if (isClosed) {
      return;
    }
    r.fold(
      (Failure f) => f is SameDayBookingWarning
          ? emit(state.copyWith(busy: false, sameDayAsked: true))
          : emit(state.copyWith(busy: false, failure: () => f)),
      (BookPeriodOutcome o) => o.booked
          ? emit(state.copyWith(busy: false, savedNo: expectedNo, savedId: o.id))
          : emit(state.copyWith(busy: false, decision: () => o.decision)),
    );
  }

  @override
  Future<void> close() async {
    await Future.wait(<Future<void>>[
      for (final StreamSubscription<dynamic> s in _subs) s.cancel(),
      ?_periods?.cancel(),
      ?_patients?.cancel(),
      ?_settings?.cancel(),
      ?_free?.cancel(),
      ?_days?.cancel(),
      for (final StreamSubscription<dynamic> s in _nextFreeSubs) s.cancel(),
    ]);
    return super.close();
  }
}

/// One patient's appointments, live (the patient profile section).
class PatientAppointmentsCubit extends StreamCubit<List<AppointmentEntity>> {
  PatientAppointmentsCubit({required this.watchPatientAppointmentsUsecase});

  final WatchPatientAppointmentsUsecase watchPatientAppointmentsUsecase;

  void watch(String contactId) => listenTo(watchPatientAppointmentsUsecase(params: contactId));
}
