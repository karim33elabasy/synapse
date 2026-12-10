import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/region/clinic_rules.dart';
import 'package:synapse/core/region/clinic_rules_usecases.dart';
import 'package:synapse/core/region/visit_settings.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/booking/domain/entities/doctor_hours.dart';
import 'package:synapse/features/booking/domain/rules/doctor_choice.dart';
import 'package:synapse/features/booking/domain/rules/follow_up_policy.dart';
import 'package:synapse/features/booking/domain/rules/intake_rules.dart';
import 'package:synapse/features/booking/domain/usecases/booking_usecases.dart';
import 'package:synapse/features/booking/presentation/manager/doctor_board.dart';
import 'package:synapse/features/catalog/domain/entities/department_entity.dart';
import 'package:synapse/features/catalog/domain/usecases/catalog_usecases.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_branch_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/entities/period_entity.dart';
import 'package:synapse/features/doctors/domain/usecases/doctor_usecases.dart';
import 'package:synapse/features/doctors/domain/usecases/period_usecases.dart';
import 'package:synapse/features/patients/domain/entities/patient_summary_entity.dart';
import 'package:synapse/features/patients/domain/usecases/watch_patients_usecase.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';
import 'package:synapse/features/queue/domain/params/queue_params.dart';
import 'package:synapse/features/queue/domain/rules/queue_rules.dart';
import 'package:synapse/features/queue/domain/usecases/queue_usecases.dart';

/// What the walk-in sheet still needs before it can add the patient.
enum WalkInMissing { patient, specialty, doctor }

class WalkInState extends Equatable {
  const WalkInState({
    this.patient,
    this.results = const <PatientSummaryEntity>[],
    this.doctors = const <DoctorEntity>[],
    this.doctor,
    this.busyLine,
    this.settings = const BookingSettings(),
    this.settingsDoctorId,
    this.branchName,
    this.full = false,
    this.late = false,
    this.failure,
    this.busy = false,
    this.added,
    this.advice,
    this.followUp = false,
    this.departments = const <DepartmentEntity>[],
    this.departmentId,
    this.todayOnly = false,
    this.doctorQuery = '',
    this.doctorByApp = false,
    this.bookBy = BookBy.both,
    this.days = const <String, List<DayChoice>>{},
    this.waiting,
    this.today,
    this.missing,
    this.hoursDoctorId,
    this.offToday = false,
  });

  /// The doctor the hours below were read for, and whether that doctor has hours but none today here.
  final String? hoursDoctorId;
  final bool offToday;

  /// The chosen doctor is off today (hours on other days, none today): only a manager adds, with a reason.
  bool get doctorOffToday => doctor != null && hoursDoctorId == doctor!.id && offToday;

  final PatientSummaryEntity? patient;
  final List<PatientSummaryEntity> results;
  final List<DoctorEntity> doctors;
  final DoctorEntity? doctor;
  final DoctorBusy? busyLine;
  final BookingSettings settings;

  /// The doctor [settings] were resolved for (the rules shown never belong to the previous doctor).
  final String? settingsDoctorId;

  /// This PC's branch name, for the same purpose.
  final String? branchName;

  /// The chosen doctor's own policy has arrived.
  bool get policyReady => doctor != null && settingsDoctorId == doctor!.id;

  /// The doctor sees walk-ins: walk-in only, mixed, or any system with walk-ins between bookings.
  bool get takesWalkIns => IntakeRules.takesWalkIns(settings);

  /// The period is full: "Add anyway" is offered when the doctor allows going over.
  final bool full;

  /// The doctor's day is ending (the walk-in cut-off) or has ended: "Add anyway" adds when the doctor agrees.
  final bool late;
  final Failure? failure;
  final bool busy;
  final TicketEntity? added;

  /// New visit or follow-up, suggested from the clinic's rules (specs/visit-flow §3).
  final VisitAdvice? advice;

  /// Reception's choice: a follow-up of the last visit (starts as the suggestion).
  final bool followUp;
  final List<DepartmentEntity> departments;

  /// The specialty reception tapped; [picker] knows the one in effect.
  final String? departmentId;

  /// "Today's doctors": only doctors on shift today are listed.
  final bool todayOnly;
  final String doctorQuery;

  /// The app chose the doctor (on shift today, shortest queue); false once reception taps one.
  final bool doctorByApp;
  final BookBy bookBy;

  /// Each doctor's next days (doctor id → days from today).
  final Map<String, List<DayChoice>> days;

  /// Patients waiting now per doctor; null when the queue is not known.
  final Map<String, int>? waiting;

  /// The clinic's working date.
  final DateTime? today;

  /// What Add still needs; set when reception presses Add too early.
  final WalkInMissing? missing;

  /// "Who will see the patient": on shift today first, then the shortest queue.
  DoctorPicker get picker => DoctorPicker(
    doctors: doctors,
    today: today ?? DateTime(1970),
    departments: departments,
    bookBy: bookBy,
    departmentId: departmentId,
    todayOnly: todayOnly,
    query: doctorQuery,
    days: days,
    waiting: waiting,
    walkIn: true,
  );

  WalkInState copyWith({
    PatientSummaryEntity? Function()? patient,
    List<PatientSummaryEntity>? results,
    List<DoctorEntity>? doctors,
    DoctorEntity? Function()? doctor,
    DoctorBusy? Function()? busyLine,
    BookingSettings? settings,
    String? Function()? settingsDoctorId,
    String? branchName,
    bool? full,
    bool? late,
    Failure? Function()? failure,
    bool? busy,
    TicketEntity? added,
    VisitAdvice? Function()? advice,
    bool? followUp,
    List<DepartmentEntity>? departments,
    String? Function()? departmentId,
    bool? todayOnly,
    String? doctorQuery,
    bool? doctorByApp,
    BookBy? bookBy,
    Map<String, List<DayChoice>>? days,
    Map<String, int>? waiting,
    DateTime? today,
    WalkInMissing? Function()? missing,
    String? Function()? hoursDoctorId,
    bool? offToday,
  }) => WalkInState(
    patient: patient != null ? patient() : this.patient,
    results: results ?? this.results,
    doctors: doctors ?? this.doctors,
    doctor: doctor != null ? doctor() : this.doctor,
    busyLine: busyLine != null ? busyLine() : this.busyLine,
    settings: settings ?? this.settings,
    settingsDoctorId: settingsDoctorId != null ? settingsDoctorId() : this.settingsDoctorId,
    branchName: branchName ?? this.branchName,
    full: full ?? this.full,
    late: late ?? this.late,
    failure: failure != null ? failure() : this.failure,
    busy: busy ?? this.busy,
    added: added ?? this.added,
    advice: advice != null ? advice() : this.advice,
    followUp: followUp ?? this.followUp,
    departments: departments ?? this.departments,
    departmentId: departmentId != null ? departmentId() : this.departmentId,
    todayOnly: todayOnly ?? this.todayOnly,
    doctorQuery: doctorQuery ?? this.doctorQuery,
    doctorByApp: doctorByApp ?? this.doctorByApp,
    bookBy: bookBy ?? this.bookBy,
    days: days ?? this.days,
    waiting: waiting ?? this.waiting,
    today: today ?? this.today,
    missing: missing != null ? missing() : this.missing,
    hoursDoctorId: hoursDoctorId != null ? hoursDoctorId() : this.hoursDoctorId,
    offToday: offToday ?? this.offToday,
  );

  @override
  List<Object?> get props => <Object?>[
    patient,
    results,
    doctors,
    doctor,
    busyLine,
    settings,
    settingsDoctorId,
    branchName,
    full,
    late,
    failure,
    busy,
    added,
    advice,
    followUp,
    departments,
    departmentId,
    todayOnly,
    doctorQuery,
    doctorByApp,
    bookBy,
    days,
    waiting,
    today,
    missing,
    hoursDoctorId,
    offToday,
  ];
}

/// The walk-in step (specs/004 T046): patient, specialty (the app picks the doctor on shift with the
/// shortest queue), the "how busy" line, then Add.
class WalkInCubit extends Cubit<WalkInState> {
  WalkInCubit({
    required this.branchId,
    required this.member,
    required this.clock,
    required this.watchPatientsUsecase,
    required this.watchDoctorsUsecase,
    required this.watchBookingSettingsUsecase,
    required this.watchDoctorBusyUsecase,
    required this.addWalkInUsecase,
    this.watchDoctorHoursUsecase,
    this.adviseVisitKindUsecase,
    this.watchDayChoicesUsecase,
    this.watchWaitingCountsUsecase,
    this.watchDepartmentsUsecase,
    this.watchClinicRulesUsecase,
    this.watchBranchesUsecase,
  }) : super(const WalkInState());

  final String branchId;
  final CurrentMember? member;
  final ClockService clock;
  final WatchPatientsUsecase watchPatientsUsecase;
  final WatchDoctorsUsecase watchDoctorsUsecase;
  final WatchBookingSettingsUsecase watchBookingSettingsUsecase;
  final WatchDoctorBusyUsecase watchDoctorBusyUsecase;
  final AddWalkInUsecase addWalkInUsecase;

  /// Optional: tells the sheet at once that the doctor is off today.
  final WatchDoctorHoursUsecase? watchDoctorHoursUsecase;
  final AdviseVisitKindUsecase? adviseVisitKindUsecase;
  final WatchDayChoicesUsecase? watchDayChoicesUsecase;
  final WatchWaitingCountsUsecase? watchWaitingCountsUsecase;
  final WatchDepartmentsUsecase? watchDepartmentsUsecase;
  final WatchClinicRulesUsecase? watchClinicRulesUsecase;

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
        _pickFirstAvailable();
      }
    },
  );

  /// The app still owes a choice of doctor (the rows are loading).
  bool _pickPending = false;
  StreamSubscription<dynamic>? _departments;
  StreamSubscription<dynamic>? _clinic;

  /// Optional: names the branch a rule comes from ("From the Nasr City branch").
  final WatchBranchesUsecase? watchBranchesUsecase;

  StreamSubscription<dynamic>? _doctors;
  StreamSubscription<dynamic>? _patients;
  StreamSubscription<dynamic>? _busy;
  StreamSubscription<dynamic>? _settings;
  final List<StreamSubscription<dynamic>> _names = <StreamSubscription<dynamic>>[];

  /// [doctorId] and [patient] prefill the sheet (for example from the Book sheet of a walk-in-only
  /// doctor).
  void start({String? doctorId, PatientSummaryEntity? patient}) {
    if (patient != null) {
      choosePatient(patient);
    }
    final WatchBranchesUsecase? branches = watchBranchesUsecase;
    if (branches != null) {
      _names.add(
        branches(params: const NoParams()).listen((Either<Failure, List<DoctorBranchEntity>> r) {
          if (!isClosed) {
            r.fold((_) {}, (List<DoctorBranchEntity> l) {
              final String? name = l
                  .where((DoctorBranchEntity b) => b.id == branchId)
                  .firstOrNull
                  ?.name;
              if (name != null) {
                emit(state.copyWith(branchName: name));
              }
            });
          }
        }),
      );
    }
    _pickPending = doctorId == null;
    emit(state.copyWith(today: today));
    _departments = watchDepartmentsUsecase?.call(params: const NoParams()).listen((
      Either<Failure, List<DepartmentEntity>> r,
    ) {
      if (!isClosed) {
        r.fold((_) {}, (List<DepartmentEntity> l) {
          emit(state.copyWith(departments: l));
          _pickFirstAvailable();
        });
      }
    });
    _clinic = watchClinicRulesUsecase?.call(params: const NoParams()).listen((
      Either<Failure, ClinicRules> r,
    ) {
      if (!isClosed) {
        r.fold((_) {}, (ClinicRules c) => emit(state.copyWith(bookBy: c.visit.bookBy)));
      }
    });
    _doctors = watchDoctorsUsecase(params: const WatchDoctorsParams())
        .listen((Either<Failure, List<DoctorEntity>> r) {
          if (isClosed) {
            return;
          }
          r.fold((_) {}, (List<DoctorEntity> l) {
            final List<DoctorEntity> here = l
                .where((DoctorEntity d) => d.isActive && d.worksIn(branchId))
                .toList();
            emit(state.copyWith(doctors: here));
            if (state.doctor == null && doctorId != null) {
              final DoctorEntity? d = here.where((DoctorEntity x) => x.id == doctorId).firstOrNull;
              if (d != null) {
                emit(state.copyWith(departmentId: () => d.departmentId));
                chooseDoctor(d);
              }
            }
            final ClinicNow now = ClinicTime.at(clock.now(), ClinicTime.clinicZone);
            _board.watch(doctors: here, branchId: branchId, today: now.date, nowMin: now.minutes);
            _pickFirstAvailable();
          });
        });
  }

  void search(String q) {
    unawaited(_patients?.cancel());
    if (q.trim().isEmpty) {
      emit(state.copyWith(results: const <PatientSummaryEntity>[]));
      return;
    }
    _patients = watchPatientsUsecase(params: WatchPatientsParams(query: q, limit: 6))
        .listen((Either<Failure, List<PatientSummaryEntity>> r) {
          if (!isClosed) {
            r.fold((_) {}, (List<PatientSummaryEntity> l) => emit(state.copyWith(results: l)));
          }
        });
  }

  void choosePatient(PatientSummaryEntity? p) {
    emit(
      state.copyWith(
        patient: () => p,
        results: const <PatientSummaryEntity>[],
        missing: () => null,
      ),
    );
    unawaited(_advise());
  }

  /// A specialty lists its doctors and the app picks the one on shift with the shortest queue.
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

  /// "Today's doctors": only doctors on shift today, of every specialty.
  void chooseTodayOnly(bool on) {
    emit(state.copyWith(todayOnly: on, departmentId: () => null, doctorQuery: ''));
    if (!on) {
      return;
    }
    final DoctorEntity? d = state.doctor;
    if (d != null && !state.picker.rows.any((DoctorOption o) => o.doctor.id == d.id)) {
      _clearDoctor();
    }
    _pickPending = state.doctor == null;
    _pickFirstAvailable();
  }

  /// The patient asked for a doctor by name.
  void searchDoctors(String query) => emit(state.copyWith(doctorQuery: query));

  void _clearDoctor() {
    unawaited(_busy?.cancel());
    unawaited(_settings?.cancel());
    emit(
      state.copyWith(
        doctor: () => null,
        doctorByApp: false,
        busyLine: () => null,
        full: false,
        late: false,
        advice: () => null,
        followUp: false,
      ),
    );
  }

  /// Chooses the doctor on shift today with the shortest queue, unless reception already chose.
  void _pickFirstAvailable() {
    if (!_pickPending) {
      return;
    }
    if (state.doctor != null && !state.doctorByApp) {
      _pickPending = false;
      return;
    }
    final DoctorPicker p = state.picker;
    // The queue must be known first: the choice goes to the shortest one.
    final bool queueKnown = watchWaitingCountsUsecase == null || state.waiting != null;
    if (p.rows.isEmpty || !p.settled || !queueKnown) {
      return;
    }
    final DoctorOption? best = p.firstAvailable;
    if (best == null) {
      // Nothing narrows the list yet (no specialty): keep waiting for reception's tap.
      _pickPending = p.specialtyId == null && !p.todayOnly;
      return;
    }
    _pickPending = false;
    if (best.doctor.id != state.doctor?.id) {
      _setDoctor(best.doctor, byApp: true);
    }
  }

  /// The clinic's working date, for "N days ago" in the advice.
  DateTime get today => ClinicTime.at(clock.now(), ClinicTime.clinicZone).date;

  void setFollowUp(bool v) => emit(state.copyWith(followUp: v));

  Future<void> _advise() async {
    final AdviseVisitKindUsecase? u = adviseVisitKindUsecase;
    final PatientSummaryEntity? p = state.patient;
    final DoctorEntity? d = state.doctor;
    if (u == null || p == null || d == null) {
      emit(state.copyWith(advice: () => null, followUp: false));
      return;
    }
    final Either<Failure, VisitAdvice> r = await u(
      params: (contactId: p.id, doctorId: d.id, day: today),
    );
    if (!isClosed) {
      r.fold(
        (_) {},
        (VisitAdvice a) =>
            emit(state.copyWith(advice: () => a, followUp: a.kind == AppointmentKind.followUp)),
      );
    }
  }

  /// Reception taps a doctor ("the patient asked for Dr X").
  void chooseDoctor(DoctorEntity d) {
    _pickPending = false;
    _setDoctor(d, byApp: false);
  }

  void _setDoctor(DoctorEntity d, {required bool byApp}) {
    emit(
      state.copyWith(
        doctor: () => d,
        doctorByApp: byApp,
        doctorQuery: '',
        busyLine: () => null,
        full: false,
        late: false,
        missing: () => null,
        failure: () => null,
        settingsDoctorId: () => null,
        hoursDoctorId: () => null,
        offToday: false,
      ),
    );
    _watchHours(d);
    unawaited(_advise());
    final ClinicNow now = ClinicTime.at(clock.now(), ClinicTime.clinicZone);
    unawaited(_busy?.cancel());
    _busy =
        watchDoctorBusyUsecase(
          params: DoctorBusyParams(
            doctorId: d.id,
            branchId: branchId,
            day: now.date,
            nowMin: now.minutes,
          ),
        ).listen((Either<Failure, DoctorBusy> r) {
          if (!isClosed) {
            r.fold((_) {}, (DoctorBusy b) => emit(state.copyWith(busyLine: () => b)));
          }
        });
    unawaited(_settings?.cancel());
    _settings = watchBookingSettingsUsecase(params: d.id)
        .listen((Either<Failure, BookingSettings> r) {
          if (!isClosed) {
            r.fold(
              (_) {},
              (BookingSettings s) =>
                  emit(state.copyWith(settings: s, settingsDoctorId: () => d.id)),
            );
          }
        });
  }

  StreamSubscription<dynamic>? _hours;

  void _watchHours(DoctorEntity d) {
    final WatchDoctorHoursUsecase? uc = watchDoctorHoursUsecase;
    unawaited(_hours?.cancel());
    if (uc == null) {
      return;
    }
    final DateTime day = ClinicTime.at(clock.now(), ClinicTime.clinicZone).date;
    _hours = uc(params: d.id).listen((Either<Failure, DoctorHours> r) {
      if (isClosed) {
        return;
      }
      r.fold((_) {}, (DoctorHours h) {
        // Same test as the write: hours at this branch on other days, none today.
        final bool any = h.periods.any((PeriodEntity p) => p.branchId == branchId);
        final bool off = any && h.on(day, branchId: branchId).isEmpty;
        emit(state.copyWith(hoursDoctorId: () => d.id, offToday: off));
      });
    });
  }

  /// The owner or a manager can add a walk-in for a doctor who is off today (with a reason).
  bool get canAddOffDay => member?.can(Permission.adminApproveRequests) ?? false;

  Future<void> add({bool anyway = false, bool late = false, String? offDayReason}) async {
    final PatientSummaryEntity? p = state.patient;
    final DoctorEntity? d = state.doctor;
    if (p == null || d == null) {
      // Say what is missing instead of a dead button (constitution VI).
      emit(
        state.copyWith(
          missing: () => p == null
              ? WalkInMissing.patient
              : state.picker.waitsForSpecialty
              ? WalkInMissing.specialty
              : WalkInMissing.doctor,
        ),
      );
      return;
    }
    // A doctor who takes no walk-ins is booked instead (the sheet offers it).
    if (!state.policyReady || !state.takesWalkIns) {
      return;
    }
    emit(state.copyWith(busy: true, failure: () => null, missing: () => null));
    final Either<Failure, TicketEntity> r = await addWalkInUsecase(
      params: WalkInParams(
        member: member,
        contactId: p.id,
        doctorId: d.id,
        branchId: branchId,
        settings: state.settings,
        overConfirmed: anyway,
        lateConfirmed: late,
        offDayReason: offDayReason,
        followUpFee: state.followUp ? state.advice?.fee : null,
        isFollowUp: state.followUp,
        followUpOf: state.followUp ? state.advice?.last?.visitId : null,
        kindSuggested: state.advice?.kind,
        freeFollowUp: state.followUp && (state.advice?.free ?? false),
      ),
    );
    if (isClosed) {
      return;
    }
    r.fold(
      (Failure f) => emit(
        state.copyWith(
          busy: false,
          full: f is PeriodFullFailure,
          late: f is WalkInLateFailure,
          failure: () => f,
        ),
      ),
      (TicketEntity t) => emit(state.copyWith(busy: false, added: t)),
    );
  }

  @override
  Future<void> close() async {
    await _doctors?.cancel();
    await _patients?.cancel();
    await _busy?.cancel();
    await _settings?.cancel();
    await _hours?.cancel();
    for (final StreamSubscription<dynamic> s in _names) {
      await s.cancel();
    }
    await _departments?.cancel();
    await _clinic?.cancel();
    await _board.close();
    return super.close();
  }
}
