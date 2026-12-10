import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/booking_policy.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/region/online_booking.dart';
import 'package:synapse/core/region/online_preset_remote.dart';
import 'package:synapse/core/region/policy_repository.dart';
import 'package:synapse/core/region/policy_resolver.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_branch_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/usecases/period_usecases.dart';

class DoctorBookingState extends Equatable {
  const DoctorBookingState({
    this.rows = const <PolicyRow>[],
    this.branches = const <DoctorBranchEntity>[],
    this.branchId,
    this.busy = false,
    this.failure,
    this.saved = 0,
  });

  final List<PolicyRow> rows;

  /// The clinic's branches the doctor works in.
  final List<DoctorBranchEntity> branches;

  /// The branch being edited: null edits the doctor's value for every branch.
  final String? branchId;
  final bool busy;
  final Failure? failure;
  final int saved;

  DoctorBookingState copyWith({
    List<PolicyRow>? rows,
    List<DoctorBranchEntity>? branches,
    String? Function()? branchId,
    bool? busy,
    Failure? Function()? failure,
    int? saved,
  }) => DoctorBookingState(
    rows: rows ?? this.rows,
    branches: branches ?? this.branches,
    branchId: branchId != null ? branchId() : this.branchId,
    busy: busy ?? this.busy,
    failure: failure != null ? failure() : this.failure,
    saved: saved ?? this.saved,
  );

  @override
  List<Object?> get props => <Object?>[rows, branches, branchId, busy, failure, saved];
}

/// The doctor's «الحجز والمتابعة» tab (review B item 3): every booking rule in force for the doctor, where it
/// comes from, and the doctor's own value (for every branch, or for one branch when the doctor works in more).
class DoctorBookingCubit extends Cubit<DoctorBookingState> {
  DoctorBookingCubit({
    required this.doctor,
    required this.policies,
    required WatchBranchesUsecase watchBranches,
    this.presets,
  }) : super(const DoctorBookingState()) {
    _rows = policies.watchRows().listen((List<PolicyRow> r) {
      if (!isClosed) {
        emit(state.copyWith(rows: r));
      }
    });
    _branches = watchBranches(params: const NoParams())
        .listen((Either<Failure, List<DoctorBranchEntity>> r) {
          if (!isClosed) {
            r.fold((_) {}, (List<DoctorBranchEntity> all) {
              emit(
                state.copyWith(
                  branches: <DoctorBranchEntity>[
                    for (final DoctorBranchEntity b in all)
                      if (doctor.worksIn(b.id)) b,
                  ],
                ),
              );
            });
          }
        });
  }

  final DoctorEntity doctor;
  final PolicyRepository policies;

  /// Applies an online-booking preset in one call; null leaves the preset cards inert.
  final OnlinePresetRemote? presets;
  StreamSubscription<dynamic>? _rows;
  StreamSubscription<dynamic>? _branches;

  /// The branch the values in force are read for: the chosen one, else the doctor's first.
  String? get _readBranch =>
      state.branchId ?? (state.branches.isEmpty ? null : state.branches.first.id);

  bool _own(PolicyRow r) =>
      r.level == PolicyLevel.doctor && r.doctorId == doctor.id && r.branchId == state.branchId;

  /// The rules in force for the doctor (at the chosen branch), with where each comes from.
  BookingSettings get inForce => const PolicyResolver().resolve(
    rows: state.rows,
    branchId: _readBranch,
    doctorId: doctor.id,
    departmentId: doctor.departmentId.isEmpty ? null : doctor.departmentId,
  );

  /// What the doctor would follow without their own value: shown beside «زي التخصص / الفرع / العيادة».
  BookingSettings get above => const PolicyResolver().resolve(
    rows: <PolicyRow>[
      for (final PolicyRow r in state.rows)
        if (!_own(r)) r,
    ],
    branchId: _readBranch,
    doctorId: doctor.id,
    departmentId: doctor.departmentId.isEmpty ? null : doctor.departmentId,
  );

  /// The doctor sets [k] themselves (for the chosen branch, or for every branch).
  bool overrides(PolicyKey k) => state.rows.any((PolicyRow r) => _own(r) && r.key == k);

  void chooseBranch(String? id) => emit(state.copyWith(branchId: () => id, failure: () => null));

  Future<void> set(PolicyKey key, Object? value) async {
    if (state.busy) {
      return;
    }
    emit(state.copyWith(busy: true, failure: () => null));
    final Either<Failure, int> r = await policies.set(
      level: PolicyLevel.doctor,
      doctorId: doctor.id,
      branchId: state.branchId,
      key: key,
      value: value,
    );
    if (isClosed) {
      return;
    }
    r.fold(
      (Failure f) => emit(state.copyWith(busy: false, failure: () => f)),
      (_) => emit(state.copyWith(busy: false, saved: state.saved + 1)),
    );
  }

  /// One online-booking preset for the doctor (at the chosen branch, or every branch).
  Future<void> applyPreset(OnlinePreset preset) async {
    final OnlinePresetRemote? remote = presets;
    if (remote == null || state.busy) {
      return;
    }
    emit(state.copyWith(busy: true, failure: () => null));
    final Either<Failure, int> r = await remote.apply(
      level: PolicyLevel.doctor,
      doctorId: doctor.id,
      branchId: state.branchId,
      preset: preset,
    );
    if (isClosed) {
      return;
    }
    r.fold(
      (Failure f) => emit(state.copyWith(busy: false, failure: () => f)),
      (_) => emit(state.copyWith(busy: false, saved: state.saved + 1)),
    );
  }

  /// «زي التخصص»: removes the doctor's own value for [key].
  Future<void> follow(PolicyKey key) => set(key, null);

  @override
  Future<void> close() async {
    await _rows?.cancel();
    await _branches?.cancel();
    return super.close();
  }
}
