import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/booking/domain/usecases/booking_usecases.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/usecases/doctor_usecases.dart';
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
    this.full = false,
    this.failure,
    this.busy = false,
    this.added,
  });

  final PatientSummaryEntity? patient;
  final List<PatientSummaryEntity> results;
  final List<DoctorEntity> doctors;
  final DoctorEntity? doctor;
  final DoctorBusy? busyLine;
  final BookingSettings settings;

  /// The period is full: "Add anyway" is offered when the doctor allows going over.
  final bool full;
  final Failure? failure;
  final bool busy;
  final TicketEntity? added;

  WalkInState copyWith({
    PatientSummaryEntity? Function()? patient,
    List<PatientSummaryEntity>? results,
    List<DoctorEntity>? doctors,
    DoctorEntity? Function()? doctor,
    DoctorBusy? Function()? busyLine,
    BookingSettings? settings,
    bool? full,
    Failure? Function()? failure,
    bool? busy,
    TicketEntity? added,
  }) => WalkInState(
    patient: patient != null ? patient() : this.patient,
    results: results ?? this.results,
    doctors: doctors ?? this.doctors,
    doctor: doctor != null ? doctor() : this.doctor,
    busyLine: busyLine != null ? busyLine() : this.busyLine,
    settings: settings ?? this.settings,
    full: full ?? this.full,
    failure: failure != null ? failure() : this.failure,
    busy: busy ?? this.busy,
    added: added ?? this.added,
  );

  @override
  List<Object?> get props => <Object?>[
    patient,
    results,
    doctors,
    doctor,
    busyLine,
    settings,
    full,
    failure,
    busy,
    added,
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
  }) : super(const WalkInState());

  final String branchId;
  final CurrentMember? member;
  final ClockService clock;
  final WatchPatientsUsecase watchPatientsUsecase;
  final WatchDoctorsUsecase watchDoctorsUsecase;
  final WatchBookingSettingsUsecase watchBookingSettingsUsecase;
  final WatchDoctorBusyUsecase watchDoctorBusyUsecase;
  final AddWalkInUsecase addWalkInUsecase;

  StreamSubscription<dynamic>? _doctors;
  StreamSubscription<dynamic>? _patients;
  StreamSubscription<dynamic>? _busy;
  StreamSubscription<dynamic>? _settings;

  void start({String? doctorId}) {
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

  void choosePatient(PatientSummaryEntity? p) =>
      emit(state.copyWith(patient: () => p, results: const <PatientSummaryEntity>[]));

  void chooseDoctor(DoctorEntity d) {
    emit(state.copyWith(doctor: () => d, busyLine: () => null, full: false));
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
        r.fold((_) {}, (BookingSettings s) => emit(state.copyWith(settings: s)));
      }
    });
  }

  Future<void> add({bool anyway = false}) async {
    final PatientSummaryEntity? p = state.patient;
    final DoctorEntity? d = state.doctor;
    if (p == null || d == null) {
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
    return super.close();
  }
}
