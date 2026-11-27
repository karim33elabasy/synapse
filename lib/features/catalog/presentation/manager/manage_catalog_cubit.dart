import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/catalog/domain/params/manage_params.dart';
import 'package:synapse/features/catalog/domain/usecases/manage_usecases.dart';

class ManageCatalogState extends Equatable {
  const ManageCatalogState({
    this.busy = false,
    this.failure,
    this.duplicateAsked = false,
    this.savedId,
    this.dependency,
  });

  final bool busy;
  final Failure? failure;

  /// The name is already used in the specialty: the sheet asks whether to save anyway.
  final bool duplicateAsked;

  /// Set after a successful save: the id of the service or specialty.
  final String? savedId;

  /// Set when a specialty cannot be turned off: the counts to show.
  final DependencyFailure? dependency;

  @override
  List<Object?> get props => <Object?>[busy, failure, duplicateAsked, savedId, dependency];
}

/// Saves services and specialties, and turns them on or off. One action at a time.
class ManageCatalogCubit extends Cubit<ManageCatalogState> {
  ManageCatalogCubit({
    required this.saveServiceUsecase,
    required this.saveDepartmentUsecase,
    required this.setServiceActiveUsecase,
    required this.setDepartmentActiveUsecase,
    this.setDepartmentFollowUpUsecase,
    this.setConsultPriceUsecase,
  }) : super(const ManageCatalogState());

  final SetDepartmentFollowUpUsecase? setDepartmentFollowUpUsecase;

  /// «سعر الكشف» on the specialty form; null hides the field.
  final SetSpecialtyConsultPriceUsecase? setConsultPriceUsecase;

  /// Saves the specialty's follow-up policy (null = like the clinic).
  Future<void> setDepartmentFollowUp(
    String id,
    Map<String, Object?>? policy,
    CurrentMember? member,
  ) async {
    final SetDepartmentFollowUpUsecase? u = setDepartmentFollowUpUsecase;
    if (u == null) {
      return;
    }
    emit(const ManageCatalogState(busy: true));
    final Either<Failure, Unit> r = await u(params: (id: id, policy: policy, member: member));
    if (isClosed) {
      return;
    }
    r.fold(
      (Failure f) => emit(ManageCatalogState(failure: f)),
      (_) => emit(ManageCatalogState(savedId: id)),
    );
  }

  final SaveServiceUsecase saveServiceUsecase;
  final SaveDepartmentUsecase saveDepartmentUsecase;
  final SetServiceActiveUsecase setServiceActiveUsecase;
  final SetDepartmentActiveUsecase setDepartmentActiveUsecase;

  Future<void> saveService(SaveServiceParams params) async {
    emit(const ManageCatalogState(busy: true));
    final Either<Failure, String> r = await saveServiceUsecase(params: params);
    if (isClosed) {
      return;
    }
    r.fold((Failure f) {
      if (f is NameExistsWarning) {
        emit(const ManageCatalogState(duplicateAsked: true));
      } else {
        emit(ManageCatalogState(failure: f));
      }
    }, (String id) => emit(ManageCatalogState(savedId: id)));
  }

  Future<void> saveDepartment(SaveDepartmentParams params) async {
    emit(const ManageCatalogState(busy: true));
    final Either<Failure, String> r = await saveDepartmentUsecase(params: params);
    if (isClosed) {
      return;
    }
    r.fold(
      (Failure f) => emit(ManageCatalogState(failure: f)),
      (String id) => emit(ManageCatalogState(savedId: id)),
    );
  }

  Future<void> setServiceActive(SetActiveParams params) async {
    emit(const ManageCatalogState(busy: true));
    final Either<Failure, Unit> r = await setServiceActiveUsecase(params: params);
    if (isClosed) {
      return;
    }
    r.fold(
      (Failure f) => emit(ManageCatalogState(failure: f)),
      (_) => emit(ManageCatalogState(savedId: params.id)),
    );
  }

  Future<void> setDepartmentActive(SetActiveParams params) async {
    emit(const ManageCatalogState(busy: true));
    final Either<Failure, Unit> r = await setDepartmentActiveUsecase(params: params);
    if (isClosed) {
      return;
    }
    r.fold((Failure f) {
      if (f is DependencyFailure) {
        emit(ManageCatalogState(dependency: f));
      } else {
        emit(ManageCatalogState(failure: f));
      }
    }, (_) => emit(ManageCatalogState(savedId: params.id)));
  }
}
