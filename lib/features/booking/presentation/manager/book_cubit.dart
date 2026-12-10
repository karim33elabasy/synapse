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
import 'package:synapse/features/booking/domain/entities/appointment_story.dart';
import 'package:synapse/features/booking/domain/params/booking_params.dart';
import 'package:synapse/features/booking/domain/rules/booking_numbers.dart';
import 'package:synapse/features/booking/domain/rules/doctor_choice.dart';
import 'package:synapse/features/booking/domain/rules/entry_service.dart';
import 'package:synapse/features/booking/domain/rules/follow_up_policy.dart';
import 'package:synapse/features/booking/domain/rules/free_times.dart';
import 'package:synapse/features/booking/domain/rules/period_capacity.dart';
import 'package:synapse/features/booking/domain/rules/slot_grid.dart';
import 'package:synapse/features/booking/domain/usecases/appointment_story_usecase.dart';
import 'package:synapse/features/booking/domain/usecases/booking_usecases.dart';
import 'package:synapse/features/booking/presentation/manager/doctor_board.dart';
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
import 'package:synapse/features/queue/domain/usecases/queue_usecases.dart';

/// What the sheet still needs before it can save.
enum BookMissing { patient, specialty, doctor, time, period }

class BookState extends Equatable {
  const BookState({
    this.patient,
    this.patientResults = const <PatientSummaryEntity>[],
    this.services = const <ServiceEntity>[],
    this.departments = const <DepartmentEntity>[],
    this.departmentId,
    this.advice,
    this.todayOnly = false,
    this.doctorQuery = '',
    this.doctorByApp = false,
    this.bookBy = BookBy.both,
    this.days = const <String, List<DayChoice>>{},
    this.waiting,
    this.doctorDay = const <AppointmentEntity>[],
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
    this.savedPlace,
    this.servicesLoaded = false,
    this.doctorsLoaded = false,
  });

  final PatientSummaryEntity? patient;
  final List<PatientSummaryEntity> patientResults;
  final List<ServiceEntity> services;
  final List<DepartmentEntity> departments;

  /// The specialty reception tapped (null = none yet); [picker] knows the one in effect.
  final String? departmentId;

  /// New visit or follow-up, suggested from the clinic's rules, with the reason.
  final VisitAdvice? advice;

  /// "Today's doctors": only doctors working today are listed, of every specialty.
  final bool todayOnly;

  /// The doctor's name as typed in the picker's search.
  final String doctorQuery;

  /// The app chose the doctor (the first available one); false once reception taps a doctor herself.
  final bool doctorByApp;

  /// The clinic's setting: start a booking by specialty, by doctor, or both.
  final BookBy bookBy;

  /// Each doctor's next days with their free times (doctor id → days from today).
  final Map<String, List<DayChoice>> days;

  /// Patients waiting now per doctor; null when the queue is not known.
  final Map<String, int>? waiting;

  /// The chosen doctor's bookings on the chosen day (read-only list in the sheet).
  final List<AppointmentEntity> doctorDay;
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

  /// The place a period booking took (its number, or its turn in arrival order): the estimate is from it.
  final int? savedPlace;
  final bool servicesLoaded;
  final bool doctorsLoaded;

  /// The times grid applies: fixed time, and mixed (times, with walk-ins seen between them). A period may
  /// book its own way ("morning by appointment, evening first come"): then the day shows what its periods take.
  bool get showsTimes => periods.isEmpty
      ? settings.policy.takesTimes
      : periods.any((PeriodDay x) => x.period.policyOr(settings.policy).takesTimes);

  /// The periods list applies: a period, or a period with a turn number (booking order).
  bool get showsPeriods => periods.isEmpty
      ? settings.policy.takesPlaces
      : periods.any((PeriodDay x) => x.period.policyOr(settings.policy).takesPlaces);

  /// The periods of the day that take places (a turn or a number), for the periods list.
  List<PeriodDay> get placePeriods => <PeriodDay>[
    for (final PeriodDay x in periods)
      if (x.period.policyOr(settings.policy).takesPlaces) x,
  ];

  /// The chosen period gives numbers (booking order).
  bool get numbered => period?.policyOr(settings.policy) == BookingPolicy.bookingOrder;

  /// The patient's estimated time in the chosen period (the clinic's "tell an estimated time"), from the
  /// place the booking takes; null when not asked for or no period is chosen.
  int? estimateFor(int place) {
    final PeriodEntity? p = period;
    if (!settings.estimateTimes || p == null) {
      return null;
    }
    return SlotGrid.estimateFor(
      periodStartMin: p.startsMin,
      place: place,
      slotMinutes: settings.slotMinutes,
    );
  }

  /// The chosen doctor's own policy has arrived: the booking steps can follow it.
  bool get policyReady => doctor != null && settingsDoctorId == doctor!.id;

  /// The turn number the next booking in [d] gets (booking order): 1 + the highest number held.
  int nextNoIn(PeriodDay d) => nextBookingNo(d.lites, periodId: d.period.id);

  /// Walk-in-only doctors take no future booking: reception points to the Walk-in action (unless a period of
  /// the day books ahead).
  bool get walkInOnly =>
      settings.policy == BookingPolicy.walkIn &&
      !periods.any((PeriodDay x) => x.period.policyOr(settings.policy) != BookingPolicy.walkIn);

  /// Services and doctors have arrived at least once (so an empty list means "none yet").
  bool get loadedLists => servicesLoaded && doctorsLoaded;

  /// The active doctors who work at the chosen branch.
  List<DoctorEntity> get branchDoctors => <DoctorEntity>[
    for (final DoctorEntity d in doctors)
      if (d.isActive && (branchId == null || d.worksIn(branchId!))) d,
  ];

  /// "Who will see the patient": specialties, rows and the first available doctor.
  DoctorPicker get picker => DoctorPicker(
    doctors: branchDoctors,
    today: today ?? DateTime(1970),
    departments: departments,
    bookBy: bookBy,
    departmentId: departmentId,
    todayOnly: todayOnly,
    query: doctorQuery,
    days: days,
    waiting: waiting,
    wanted: day,
  );

  /// The doctors listed in the picker, best first.
  List<DoctorEntity> get doctorsToChoose => <DoctorEntity>[
    for (final DoctorOption o in picker.rows) o.doctor,
  ];

  /// Specialties that have at least one active doctor at the branch.
  List<DepartmentEntity> get departmentsWithDoctors => picker.specialties;

  /// The chosen doctor's live bookings of the chosen day, in the order they will be seen.
  List<AppointmentEntity> get doctorDayLive {
    final List<AppointmentEntity> list = <AppointmentEntity>[
      for (final AppointmentEntity a in doctorDay)
        if (a.takesPlace) a,
    ];
    int key(AppointmentEntity a) => a.startsMin ?? (1 << 20) + (a.bookingNo ?? 0);
    return list..sort((AppointmentEntity a, AppointmentEntity b) => key(a).compareTo(key(b)));
  }

  /// What is still needed before saving, in the order reception fills the sheet; null when ready.
  /// [byPeriod] is true when the doctor books by period (a turn) and not by a fixed time.
  BookMissing? missingFor({required bool byPeriod}) {
    if (patient == null) {
      return BookMissing.patient;
    }
    if (doctor == null) {
      return picker.waitsForSpecialty ? BookMissing.specialty : BookMissing.doctor;
    }
    if (byPeriod) {
      return (period == null || day == null || branchId == null) ? BookMissing.period : null;
    }
    return (time == null || day == null || branchId == null) ? BookMissing.time : null;
  }

  /// The service the visit opens with, chosen by the system (never typed by reception): the doctor's
  /// follow-up service for a follow-up, else the consultation of the doctor's specialty. Null when the
  /// clinic has none: the slot then uses the default length and services are added at checkout.
  ServiceEntity? get entryService {
    final DoctorEntity? d = doctor;
    if (d == null) {
      return null;
    }
    return EntryService.pick(
      offered: OfferedServices.resolve(doctor: d, allServices: services, rules: rules),
      departmentId: d.departmentId,
      followUp: kind == AppointmentKind.followUp,
      // The booking carries the service even for a free follow-up (its length); the item is left off
      // the appointment on save when the follow-up is free.
      fee: advice?.fee == FollowUpFee.free ? FollowUpFee.paid : advice?.fee,
    );
  }

  BookState copyWith({
    PatientSummaryEntity? Function()? patient,
    List<PatientSummaryEntity>? patientResults,
    List<ServiceEntity>? services,
    List<DepartmentEntity>? departments,
    String? Function()? departmentId,
    VisitAdvice? Function()? advice,
    bool? todayOnly,
    String? doctorQuery,
    bool? doctorByApp,
    BookBy? bookBy,
    Map<String, List<DayChoice>>? days,
    Map<String, int>? waiting,
    List<AppointmentEntity>? doctorDay,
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
    int? savedPlace,
    bool? servicesLoaded,
    bool? doctorsLoaded,
  }) => BookState(
    patient: patient != null ? patient() : this.patient,
    patientResults: patientResults ?? this.patientResults,
    services: services ?? this.services,
    departments: departments ?? this.departments,
    departmentId: departmentId != null ? departmentId() : this.departmentId,
    advice: advice != null ? advice() : this.advice,
    todayOnly: todayOnly ?? this.todayOnly,
    doctorQuery: doctorQuery ?? this.doctorQuery,
    doctorByApp: doctorByApp ?? this.doctorByApp,
    bookBy: bookBy ?? this.bookBy,
    days: days ?? this.days,
    waiting: waiting ?? this.waiting,
    doctorDay: doctorDay ?? this.doctorDay,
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
    savedPlace: savedPlace ?? this.savedPlace,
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
    todayOnly,
    doctorQuery,
    doctorByApp,
    bookBy,
    days,
    waiting,
    doctorDay,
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
    savedPlace,
    servicesLoaded,
    doctorsLoaded,
  ];
}

/// The Book sheet (specs/004 T033): patient, specialty (the app picks the doctor), day, time, then save.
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
    this.watchDoctorDayUsecase,
    this.watchWaitingCountsUsecase,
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
  final WatchDoctorDayUsecase? watchDoctorDayUsecase;
  final WatchWaitingCountsUsecase? watchWaitingCountsUsecase;
  final ClockService clock;
  final CurrentMember? member;

  final List<StreamSubscription<dynamic>> _subs = <StreamSubscription<dynamic>>[];
  StreamSubscription<dynamic>? _patients;
  StreamSubscription<dynamic>? _settings;
  StreamSubscription<dynamic>? _free;
  StreamSubscription<dynamic>? _days;
  StreamSubscription<dynamic>? _periods;
  StreamSubscription<dynamic>? _doctorDay;
  String? _daysKey;
  String? _doctorDayKey;

  late final DoctorBoard _board = DoctorBoard(
    watchDayChoicesUsecase: watchDayChoicesUsecase,
    watchWaitingCountsUsecase: watchWaitingCountsUsecase,
    onDays: (String id, List<DayChoice> l) {
      if (!isClosed) {
        emit(state.copyWith(days: <String, List<DayChoice>>{...state.days, id: l}));
        _pickFirstAvailable();
      }
    },
    onWaiting: (Map<String, int> w) {
      if (!isClosed) {
        emit(state.copyWith(waiting: w));
      }
    },
  );

  /// The app still owes a choice of doctor (a specialty was chosen and its doctors are loading).
  bool _pickPending = false;

  /// Reception (or the caller) chose the day; the app then never moves it.
  bool _dayByUser = false;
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
    AppointmentSource? source,
  }) {
    _wantDoctor = doctorId;
    if (source != null) {
      emit(state.copyWith(source: source));
    }
    // One specialty in the clinic: the app picks the first available doctor as the sheet opens.
    _pickPending = doctorId == null;
    _dayByUser = day != null;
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
      emit(state.copyWith(today: today, day: () => state.day ?? today, bookBy: c.visit.bookBy));
      _watchFree();
      _watchBoard();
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
            // The chips show the asked doctor's specialty, so the list under them stays short.
            emit(state.copyWith(departmentId: () => x.departmentId));
            chooseDoctor(x);
          }
        }
      }
      _watchBoard();
    });
    _on(
      watchAllServiceRulesUsecase(params: const NoParams()),
      (List<DoctorServiceRuleEntity> r) => emit(state.copyWith(rules: r)),
    );
    final WatchDepartmentsUsecase? deps = watchDepartmentsUsecase;
    if (deps != null) {
      _on(deps(params: const NoParams()), (List<DepartmentEntity> d) {
        emit(state.copyWith(departments: d));
        _pickFirstAvailable();
      });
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
        _setDoctor(d, byApp: state.doctorByApp);
      }
      _watchBoard();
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

  /// A specialty lists its doctors and the app picks the first available one. Null clears the choice.
  void chooseDepartment(String? id) {
    final DoctorEntity? d = state.doctor;
    emit(state.copyWith(departmentId: () => id, todayOnly: false, doctorQuery: ''));
    if (id == null) {
      return;
    }
    if (d != null && (d.departmentId != id || state.doctorByApp)) {
      _clearDoctor();
    }
    _pickPending = state.doctor == null;
    _pickFirstAvailable();
  }

  /// "Today's doctors": only doctors working today, of every specialty, and the day goes to today.
  void chooseTodayOnly(bool on) {
    emit(state.copyWith(todayOnly: on, departmentId: () => null, doctorQuery: ''));
    if (!on) {
      return;
    }
    final DateTime? today = state.today;
    if (today != null && state.day != today) {
      chooseDay(today);
    }
    final DoctorEntity? d = state.doctor;
    if (d != null && !state.picker.rows.any((DoctorOption o) => o.doctor.id == d.id)) {
      _clearDoctor();
    }
    _pickPending = state.doctor == null;
    _pickFirstAvailable();
  }

  /// The patient asked for a doctor by name: the rows are filtered as reception types.
  void searchDoctors(String query) => emit(state.copyWith(doctorQuery: query));

  void _clearDoctor() {
    unawaited(_settings?.cancel());
    emit(
      state.copyWith(
        doctor: () => null,
        doctorByApp: false,
        time: () => null,
        period: () => null,
        decision: () => null,
        settingsDoctorId: () => null,
        freeTimes: const <FreeTime>[],
        periods: const <PeriodDay>[],
        advice: () => null,
      ),
    );
    _watchFree();
  }

  /// Watches every doctor of the branch for the picker's rows.
  void _watchBoard() {
    final DateTime? today = state.today;
    final String? branch = state.branchId;
    if (today == null || branch == null || !state.doctorsLoaded) {
      return;
    }
    _board.watch(
      doctors: state.branchDoctors,
      branchId: branch,
      today: today,
      nowMin: ClinicTime.at(clock.now(), _clinic.timezone).minutes,
    );
    _pickFirstAvailable();
  }

  /// Chooses the first available doctor once the rows are loaded, unless reception already chose.
  void _pickFirstAvailable() {
    if (!_pickPending || _wantDoctor != null) {
      return;
    }
    if (state.doctor != null && !state.doctorByApp) {
      _pickPending = false;
      return;
    }
    final DoctorPicker p = state.picker;
    if (state.today == null || p.rows.isEmpty || !p.settled) {
      return;
    }
    final DoctorOption? best = p.firstAvailable;
    if (best == null) {
      // Nothing narrows the list yet (no specialty): keep waiting for reception's tap.
      _pickPending = p.specialtyId == null && !p.todayOnly;
      return;
    }
    _pickPending = false;
    // The doctor is full on the day in view: jump to the first free day, unless reception chose the day.
    final DateTime? free = best.freeDay;
    final bool moved = !_dayByUser && free != null && free != state.day;
    if (moved) {
      emit(state.copyWith(day: () => free, time: () => null, period: () => null));
    }
    if (best.doctor.id != state.doctor?.id) {
      _setDoctor(best.doctor, byApp: true);
    } else if (moved) {
      _watchFree();
      unawaited(_advise());
    }
  }

  /// Reception taps a doctor ("the patient asked for Dr X").
  void chooseDoctor(DoctorEntity d) {
    _pickPending = false;
    _setDoctor(d, byApp: false);
  }

  /// A new doctor (or the same one at another branch) starts the booking steps over: nothing chosen
  /// for the previous doctor's system stays filled, and no step shows until this doctor's policy
  /// (doctor > department > branch > institution) has arrived.
  void _setDoctor(DoctorEntity d, {required bool byApp}) {
    emit(
      state.copyWith(
        doctor: () => d,
        doctorByApp: byApp,
        doctorQuery: '',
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
    if (d != null && (!d.worksIn(id) || state.doctorByApp)) {
      _clearDoctor();
      _pickPending = true;
    } else if (d != null && watchResolvedPolicyUsecase != null) {
      _setDoctor(d, byApp: false);
    } else {
      _watchFree();
    }
    _watchBoard();
  }

  void chooseDay(DateTime d) {
    _dayByUser = true;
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
  BookBy get bookBy => state.bookBy;

  /// The booking's length: the entry service's slots on the doctor's grid.
  int get _minutes => SlotGrid.minutesOf(state.entryService, state.settings.slotMinutes);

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
          doctorDay: const <AppointmentEntity>[],
        ),
      );
      _daysKey = null;
      _doctorDayKey = null;
      unawaited(_periods?.cancel());
      unawaited(_days?.cancel());
      unawaited(_doctorDay?.cancel());
      return;
    }
    _watchDays(d.id, branch);
    _watchDoctorDay(d.id, day);
    _watchPeriods(d.id, branch, day);
    final bool isToday = day == state.today;
    _free =
        watchFreeTimesUsecase(
          params: FreeTimesParams(
            doctorId: d.id,
            branchId: branch,
            day: day,
            minutes: _minutes,
            step: state.policyReady ? state.settings.slotMinutes : null,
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

  /// The chosen doctor's bookings of the chosen day ("what does Dr X have today?").
  void _watchDoctorDay(String doctorId, DateTime day) {
    final WatchDoctorDayUsecase? u = watchDoctorDayUsecase;
    final String key = '$doctorId|$day';
    if (u == null || key == _doctorDayKey) {
      return;
    }
    _doctorDayKey = key;
    unawaited(_doctorDay?.cancel());
    emit(state.copyWith(doctorDay: const <AppointmentEntity>[]));
    _doctorDay = u(params: (doctorId: doctorId, day: day))
        .listen((Either<Failure, List<AppointmentEntity>> r) {
          if (!isClosed) {
            r.fold((_) {}, (List<AppointmentEntity> l) => emit(state.copyWith(doctorDay: l)));
          }
        });
  }

  /// The doctor's periods of the chosen day with their load.
  void _watchPeriods(String doctorId, String branchId, DateTime day) {
    unawaited(_periods?.cancel());
    final WatchDoctorPeriodsUsecase? u = watchDoctorPeriodsUsecase;
    if (u == null) {
      return;
    }
    _periods = u(params: (doctorId: doctorId, branchId: branchId, date: day))
        .listen((Either<Failure, List<PeriodDay>> r) {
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
            step: state.policyReady ? state.settings.slotMinutes : null,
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
    // A time chosen books the time; otherwise a period that takes places books a place.
    if (state.policyReady && state.time == null && state.showsPeriods) {
      return savePeriod(notes: notes, sameDayConfirmed: sameDayConfirmed);
    }
    return save(notes: notes, sameDayConfirmed: sameDayConfirmed);
  }

  Future<void> save({String? notes, bool sameDayConfirmed = false}) async {
    final BookMissing? missing = state.missingFor(byPeriod: false);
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
    final BookMissing? missing = state.missingFor(byPeriod: true);
    if (u == null || missing != null) {
      emit(state.copyWith(missing: () => missing));
      return;
    }
    emit(
      state.copyWith(busy: true, failure: () => null, sameDayAsked: false, decision: () => null),
    );
    final bool numbered = state.numbered;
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
          ? emit(
              state.copyWith(
                busy: false,
                savedNo: expectedNo,
                savedPlace:
                    expectedNo ??
                    (chosenDay == null
                        ? null
                        : chosenDay.appointments
                                  .where((AppointmentEntity a) => a.takesPlace && !a.isWalkIn)
                                  .length +
                              1),
                savedId: o.id,
              ),
            )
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
      ?_doctorDay?.cancel(),
      _board.close(),
    ]);
    return super.close();
  }
}

/// One patient's appointments, live (the patient profile section).
class PatientAppointmentsCubit extends StreamCubit<List<AppointmentEntity>> {
  PatientAppointmentsCubit({
    required this.watchPatientAppointmentsUsecase,
    this.member,
    this.answerRequestUsecase,
  });

  final WatchPatientAppointmentsUsecase watchPatientAppointmentsUsecase;
  final CurrentMember? member;

  /// Confirm / Decline on a website request that holds a place (specs/024 FR-034a); null hides them.
  final AnswerRequestUsecase? answerRequestUsecase;

  void watch(String contactId) => listenTo(watchPatientAppointmentsUsecase(params: contactId));

  /// Confirm (it becomes a booking) or Decline (with [reason]) a website request. Null when done, else why not.
  Future<Failure?> answerRequest(
    AppointmentEntity a, {
    required bool confirm,
    String? reason,
  }) async {
    final AnswerRequestUsecase? u = answerRequestUsecase;
    if (u == null) {
      return const NotAllowedFailure();
    }
    final Either<Failure, Unit> r = await u(
      params: AnswerRequestParams(member: member, appointment: a, confirm: confirm, reason: reason),
    );
    return r.fold((Failure f) => f, (_) => null);
  }
}

/// One appointment's story for the details sheet (review A item 22).
class AppointmentStoryCubit extends StreamCubit<AppointmentStory?> {
  AppointmentStoryCubit({required this.watchAppointmentStoryUsecase});

  final WatchAppointmentStoryUsecase watchAppointmentStoryUsecase;

  void watch(String appointmentId) => listenTo(watchAppointmentStoryUsecase(params: appointmentId));
}
