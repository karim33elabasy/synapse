import 'dart:async';

import 'package:dartz/dartz.dart' show Either;
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/catalog/domain/entities/department_entity.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';
import 'package:synapse/features/catalog/domain/usecases/catalog_usecases.dart';
import 'package:synapse/features/doctor_pay/domain/entities/earning_mode.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_branch_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/usecases/doctor_usecases.dart';
import 'package:synapse/features/doctors/domain/usecases/period_usecases.dart';

/// The names the pay plan screen shows: the doctor, and the services, categories and branches a
/// rule can be for (id → name).
class PayLookups extends Equatable {
  const PayLookups({
    this.doctorName = '',
    this.services = const <String, String>{},
    this.categories = const <String, String>{},
    this.branches = const <String, String>{},
    this.clinicMode,
  });

  final String doctorName;

  /// The clinic's default earning mode for long treatments (null = the built-in default).
  final EarningMode? clinicMode;
  final Map<String, String> services;
  final Map<String, String> categories;
  final Map<String, String> branches;

  PayLookups copyWith({
    String? doctorName,
    Map<String, String>? services,
    Map<String, String>? categories,
    Map<String, String>? branches,
    EarningMode? Function()? clinicMode,
  }) => PayLookups(
    doctorName: doctorName ?? this.doctorName,
    services: services ?? this.services,
    categories: categories ?? this.categories,
    branches: branches ?? this.branches,
    clinicMode: clinicMode == null ? this.clinicMode : clinicMode(),
  );

  @override
  List<Object?> get props => <Object?>[doctorName, services, categories, branches, clinicMode];
}

class PayLookupsCubit extends Cubit<PayLookups> {
  PayLookupsCubit({
    required this.doctorId,
    required this.languageCode,
    this.watchDoctor,
    this.watchServices,
    this.watchDepartments,
    this.watchBranches,
    this.watchClinicMode,
    this.saveClinicMode,
  }) : super(const PayLookups());

  final String doctorId;
  final String languageCode;
  final WatchDoctorUsecase? watchDoctor;
  final WatchServicesUsecase? watchServices;
  final WatchDepartmentsUsecase? watchDepartments;
  final WatchBranchesUsecase? watchBranches;

  /// The clinic's default earning mode for long treatments, and its writer (specs/032 §E).
  final Stream<EarningMode?> Function()? watchClinicMode;
  final Future<bool> Function(EarningMode?)? saveClinicMode;

  /// Sets the clinic default (owner / doctors.manage; the server checks). False when it failed.
  Future<bool> setClinicMode(EarningMode? m) async {
    final Future<bool> Function(EarningMode?)? save = saveClinicMode;
    if (save == null) {
      return false;
    }
    final bool ok = await save(m);
    if (ok && !isClosed) {
      emit(state.copyWith(clinicMode: () => m));
    }
    return ok;
  }

  final List<StreamSubscription<Object?>> _subs = <StreamSubscription<Object?>>[];

  void start() {
    void on<T>(Stream<Either<Failure, T>>? s, PayLookups Function(T v) apply) {
      if (s != null) {
        _subs.add(
          s.listen(
            (Either<Failure, T> e) => e.fold((_) {}, (T v) {
              if (!isClosed) {
                emit(apply(v));
              }
            }),
          ),
        );
      }
    }

    final Stream<EarningMode?> Function()? clinic = watchClinicMode;
    if (clinic != null) {
      _subs.add(
        clinic().listen((EarningMode? m) {
          if (!isClosed) {
            emit(state.copyWith(clinicMode: () => m));
          }
        }),
      );
    }
    on<DoctorEntity?>(
      watchDoctor?.call(params: doctorId),
      (DoctorEntity? d) => state.copyWith(doctorName: d?.displayName ?? ''),
    );
    on<List<ServiceEntity>>(
      watchServices?.call(params: const WatchServicesParams()),
      (List<ServiceEntity> v) => state.copyWith(
        services: <String, String>{
          for (final ServiceEntity s in v) s.id: s.displayName(languageCode),
        },
      ),
    );
    on<List<DepartmentEntity>>(
      watchDepartments?.call(params: const NoParams()),
      (List<DepartmentEntity> v) => state.copyWith(
        categories: <String, String>{
          for (final DepartmentEntity d in v) d.id: d.displayName(languageCode),
        },
      ),
    );
    on<List<DoctorBranchEntity>>(
      watchBranches?.call(params: const NoParams()),
      (List<DoctorBranchEntity> v) => state.copyWith(
        branches: <String, String>{for (final DoctorBranchEntity b in v) b.id: b.name},
      ),
    );
  }

  @override
  Future<void> close() {
    for (final StreamSubscription<Object?> s in _subs) {
      unawaited(s.cancel());
    }
    return super.close();
  }
}
