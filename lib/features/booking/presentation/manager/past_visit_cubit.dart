import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/booking/domain/params/booking_params.dart';
import 'package:synapse/features/booking/domain/usecases/booking_usecases.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/usecases/doctor_usecases.dart';

class PastVisitState extends Equatable {
  const PastVisitState({
    this.doctors = const <DoctorEntity>[],
    this.doctor,
    this.date,
    this.startsMin,
    this.reason = '',
    this.busy = false,
    this.failure,
    this.savedId,
  });

  final List<DoctorEntity> doctors;
  final DoctorEntity? doctor;
  final DateTime? date;
  final int? startsMin;
  final String reason;
  final bool busy;
  final Failure? failure;

  /// The appointment made for the visit: Record visit opens on it.
  final String? savedId;

  bool get ready => doctor != null && date != null && reason.trim().length >= 3;

  PastVisitState copyWith({
    List<DoctorEntity>? doctors,
    DoctorEntity? Function()? doctor,
    DateTime? Function()? date,
    int? Function()? startsMin,
    String? reason,
    bool? busy,
    Failure? Function()? failure,
    String? savedId,
  }) => PastVisitState(
    doctors: doctors ?? this.doctors,
    doctor: doctor != null ? doctor() : this.doctor,
    date: date != null ? date() : this.date,
    startsMin: startsMin != null ? startsMin() : this.startsMin,
    reason: reason ?? this.reason,
    busy: busy ?? this.busy,
    failure: failure != null ? failure() : this.failure,
    savedId: savedId ?? this.savedId,
  );

  @override
  List<Object?> get props => <Object?>[
    doctors,
    doctor,
    date,
    startsMin,
    reason,
    busy,
    failure,
    savedId,
  ];
}

/// «تسجيل زيارة فاتت» (review B item 5): the doctor, the day (before today by the trusted clock), about when,
/// and why it is late; saving makes the visit and tells the owner.
class PastVisitCubit extends Cubit<PastVisitState> {
  PastVisitCubit({
    required this.watchDoctors,
    required this.record,
    required this.clock,
    required this.member,
    required this.branchId,
  }) : super(const PastVisitState()) {
    _doctors = watchDoctors(params: const WatchDoctorsParams())
        .listen((Either<Failure, List<DoctorEntity>> r) {
          if (!isClosed) {
            r.fold(
              (_) {},
              (List<DoctorEntity> l) => emit(
                state.copyWith(
                  doctors: <DoctorEntity>[
                    for (final DoctorEntity d in l)
                      if (d.isActive && d.worksIn(branchId)) d,
                  ],
                ),
              ),
            );
          }
        });
  }

  final WatchDoctorsUsecase watchDoctors;
  final RecordPastVisitUsecase record;

  /// The trusted clock (phase 1): "yesterday" is never read from the PC's own clock.
  final ClockService clock;
  final CurrentMember? member;
  final String branchId;
  StreamSubscription<dynamic>? _doctors;

  /// The clinic's today by the trusted clock.
  DateTime get today => ClinicTime.at(clock.now(), ClinicTime.clinicZone).date;

  void chooseDoctor(DoctorEntity d) => emit(state.copyWith(doctor: () => d, failure: () => null));
  void chooseDate(DateTime? d) => emit(state.copyWith(date: () => d, failure: () => null));
  void chooseTime(int? m) => emit(state.copyWith(startsMin: () => m));
  void setReason(String r) => emit(state.copyWith(reason: r, failure: () => null));

  Future<void> save({
    required String contactId,
    required String patientName,
    required String ownerTitle,
    required String ownerNote,
  }) async {
    final DoctorEntity? d = state.doctor;
    final DateTime? day = state.date;
    if (d == null || day == null || state.busy) {
      return;
    }
    emit(state.copyWith(busy: true, failure: () => null));
    final Either<Failure, String> r = await record(
      params: PastVisitParams(
        member: member,
        contactId: contactId,
        patientName: patientName,
        doctorId: d.id,
        branchId: branchId,
        date: day,
        startsMin: state.startsMin,
        reason: state.reason,
        ownerTaskTitle: ownerTitle,
        ownerTaskNote: ownerNote,
      ),
    );
    if (isClosed) {
      return;
    }
    r.fold(
      (Failure f) => emit(state.copyWith(busy: false, failure: () => f)),
      (String id) => emit(state.copyWith(busy: false, savedId: id)),
    );
  }

  @override
  Future<void> close() async {
    await _doctors?.cancel();
    return super.close();
  }
}
