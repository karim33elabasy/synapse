import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/booking_policy.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/booking/domain/rules/follow_up_policy.dart';
import 'package:synapse/features/booking/domain/usecases/booking_usecases.dart';
import 'package:synapse/features/catalog/domain/entities/department_entity.dart';
import 'package:synapse/features/catalog/domain/usecases/catalog_usecases.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_branch_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/usecases/doctor_usecases.dart';
import 'package:synapse/features/doctors/domain/usecases/period_usecases.dart';
import 'package:synapse/features/patients/domain/entities/patient_summary_entity.dart';
import 'package:synapse/features/patients/domain/usecases/watch_patients_usecase.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';
import 'package:synapse/features/queue/domain/params/queue_params.dart';
import 'package:synapse/features/queue/domain/rules/queue_rules.dart';
import 'package:synapse/features/queue/domain/usecases/queue_usecases.dart';

class WalkInState extends Equatable {
  const WalkInState({
    this.patient,
    this.results = const <PatientSummaryEntity>[],
    this.doctors = const <DoctorEntity>[],
    this.doctor,
    this.busyLine,
    this.settings = const BookingSettings(),
    this.settingsDoctorId,
    this.departments = const <DepartmentEntity>[],
    this.branchName,
    this.full = false,
    this.failure,
    this.busy = false,
    this.added,
    this.advice,
    this.followUp = false,
  });

  final PatientSummaryEntity? patient;
  final List<PatientSummaryEntity> results;
  final List<DoctorEntity> doctors;
  final DoctorEntity? doctor;
  final DoctorBusy? busyLine;
  final BookingSettings settings;

  /// The doctor [settings] were resolved for (the rules shown never belong to the previous doctor).
  final String? settingsDoctorId;

  /// Specialties, to name where a rule comes from ("From the Dental department").
  final List<DepartmentEntity> departments;

  /// This PC's branch name, for the same purpose.
  final String? branchName;

  /// The chosen doctor's own policy has arrived.
  bool get policyReady => doctor != null && settingsDoctorId == doctor!.id;

  /// The doctor sees walk-ins: walk-in only, mixed, or any system with walk-ins between bookings.
  bool get takesWalkIns =>
      settings.policy == BookingPolicy.walkIn ||
      settings.policy == BookingPolicy.mixed ||
      settings.walkInsBetween;

  /// The period is full: "Add anyway" is offered when the doctor allows going over.
  final bool full;
  final Failure? failure;
  final bool busy;
  final TicketEntity? added;

  /// New visit or follow-up, suggested from the clinic's rules (specs/visit-flow §3).
  final VisitAdvice? advice;

  /// Reception's choice: a follow-up of the last visit (starts as the suggestion).
  final bool followUp;

  WalkInState copyWith({
    PatientSummaryEntity? Function()? patient,
    List<PatientSummaryEntity>? results,
    List<DoctorEntity>? doctors,
    DoctorEntity? Function()? doctor,
    DoctorBusy? Function()? busyLine,
    BookingSettings? settings,
    String? Function()? settingsDoctorId,
    List<DepartmentEntity>? departments,
    String? branchName,
    bool? full,
    Failure? Function()? failure,
    bool? busy,
    TicketEntity? added,
    VisitAdvice? Function()? advice,
    bool? followUp,
  }) => WalkInState(
    patient: patient != null ? patient() : this.patient,
    results: results ?? this.results,
    doctors: doctors ?? this.doctors,
    doctor: doctor != null ? doctor() : this.doctor,
    busyLine: busyLine != null ? busyLine() : this.busyLine,
    settings: settings ?? this.settings,
    settingsDoctorId: settingsDoctorId != null ? settingsDoctorId() : this.settingsDoctorId,
    departments: departments ?? this.departments,
    branchName: branchName ?? this.branchName,
    full: full ?? this.full,
    failure: failure != null ? failure() : this.failure,
    busy: busy ?? this.busy,
    added: added ?? this.added,
    advice: advice != null ? advice() : this.advice,
    followUp: followUp ?? this.followUp,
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
    departments,
    branchName,
    full,
    failure,
    busy,
    added,
    advice,
    followUp,
  ];
}

/// The walk-in step (specs/004 T046): patient, doctor, the "how busy" line, then Add.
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
    this.adviseVisitKindUsecase,
    this.watchDepartmentsUsecase,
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
  final AdviseVisitKindUsecase? adviseVisitKindUsecase;

  /// Optional: names the department and branch a rule comes from.
  final WatchDepartmentsUsecase? watchDepartmentsUsecase;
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
    final WatchDepartmentsUsecase? deps = watchDepartmentsUsecase;
    if (deps != null) {
      _names.add(
        deps(params: const NoParams()).listen((Either<Failure, List<DepartmentEntity>> r) {
          if (!isClosed) {
            r.fold((_) {}, (List<DepartmentEntity> l) => emit(state.copyWith(departments: l)));
          }
        }),
      );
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
    _doctors = watchDoctorsUsecase(params: const WatchDoctorsParams()).listen((
      Either<Failure, List<DoctorEntity>> r,
    ) {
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
            chooseDoctor(d);
          }
        }
      });
    });
  }

  void search(String q) {
    unawaited(_patients?.cancel());
    if (q.trim().isEmpty) {
      emit(state.copyWith(results: const <PatientSummaryEntity>[]));
      return;
    }
    _patients = watchPatientsUsecase(params: WatchPatientsParams(query: q, limit: 6)).listen((
      Either<Failure, List<PatientSummaryEntity>> r,
    ) {
      if (!isClosed) {
        r.fold((_) {}, (List<PatientSummaryEntity> l) => emit(state.copyWith(results: l)));
      }
    });
  }

  void choosePatient(PatientSummaryEntity? p) {
    emit(state.copyWith(patient: () => p, results: const <PatientSummaryEntity>[]));
    unawaited(_advise());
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

  void chooseDoctor(DoctorEntity d) {
    emit(
      state.copyWith(
        doctor: () => d,
        busyLine: () => null,
        full: false,
        failure: () => null,
        settingsDoctorId: () => null,
      ),
    );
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
    _settings = watchBookingSettingsUsecase(params: d.id).listen((
      Either<Failure, BookingSettings> r,
    ) {
      if (!isClosed) {
        r.fold(
          (_) {},
          (BookingSettings s) => emit(state.copyWith(settings: s, settingsDoctorId: () => d.id)),
        );
      }
    });
  }

  Future<void> add({bool anyway = false}) async {
    final PatientSummaryEntity? p = state.patient;
    final DoctorEntity? d = state.doctor;
    // A doctor who takes no walk-ins is booked instead (the sheet offers it).
    if (p == null || d == null || !state.policyReady || !state.takesWalkIns) {
      return;
    }
    emit(state.copyWith(busy: true, failure: () => null));
    final Either<Failure, TicketEntity> r = await addWalkInUsecase(
      params: WalkInParams(
        member: member,
        contactId: p.id,
        doctorId: d.id,
        branchId: branchId,
        settings: state.settings,
        overConfirmed: anyway,
        isFollowUp: state.followUp,
        followUpOf: state.followUp ? state.advice?.last?.visitId : null,
        kindSuggested: state.advice?.kind,
      ),
    );
    if (isClosed) {
      return;
    }
    r.fold(
      (Failure f) =>
          emit(state.copyWith(busy: false, full: f is PeriodFullFailure, failure: () => f)),
      (TicketEntity t) => emit(state.copyWith(busy: false, added: t)),
    );
  }

  @override
  Future<void> close() async {
    await _doctors?.cancel();
    await _patients?.cancel();
    await _busy?.cancel();
    await _settings?.cancel();
    for (final StreamSubscription<dynamic> s in _names) {
      await s.cancel();
    }
    return super.close();
  }
}
