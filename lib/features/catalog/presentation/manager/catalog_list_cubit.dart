import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/catalog/domain/entities/department_entity.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';
import 'package:synapse/features/catalog/domain/usecases/catalog_usecases.dart';

class CatalogListState extends Equatable {
  const CatalogListState({
    this.services = const <ServiceEntity>[],
    this.departments = const <DepartmentEntity>[],
    this.needingPrice = 0,
    this.query = '',
    this.departmentId,
    this.onlyNeedingPrice = false,
    this.includeInactive = false,
    this.loaded = false,
    this.failure,
  });

  final List<ServiceEntity> services;

  /// Every specialty, the turned-off ones last (see [activeDepartments]).
  final List<DepartmentEntity> departments;

  /// The specialties that are working: the ones a service can be put in.
  List<DepartmentEntity> get activeDepartments =>
      departments.where((DepartmentEntity d) => d.isActive).toList();
  final int needingPrice;
  final String query;
  final String? departmentId;
  final bool onlyNeedingPrice;
  final bool includeInactive;

  /// True once the first list has arrived (a blank screen is not an empty clinic).
  final bool loaded;
  final Failure? failure;

  /// Nothing has been typed and nothing is filtered.
  bool get unfiltered =>
      query.isEmpty && departmentId == null && !onlyNeedingPrice && !includeInactive;

  CatalogListState copyWith({
    List<ServiceEntity>? services,
    List<DepartmentEntity>? departments,
    int? needingPrice,
    String? query,
    String? departmentId,
    bool clearDepartment = false,
    bool? onlyNeedingPrice,
    bool? includeInactive,
    bool? loaded,
    Failure? failure,
    bool clearFailure = false,
  }) {
    return CatalogListState(
      services: services ?? this.services,
      departments: departments ?? this.departments,
      needingPrice: needingPrice ?? this.needingPrice,
      query: query ?? this.query,
      departmentId: clearDepartment ? null : (departmentId ?? this.departmentId),
      onlyNeedingPrice: onlyNeedingPrice ?? this.onlyNeedingPrice,
      includeInactive: includeInactive ?? this.includeInactive,
      loaded: loaded ?? this.loaded,
      failure: clearFailure ? null : (failure ?? this.failure),
    );
  }

  @override
  List<Object?> get props => <Object?>[
    services,
    departments,
    needingPrice,
    query,
    departmentId,
    onlyNeedingPrice,
    includeInactive,
    loaded,
    failure,
  ];
}

/// The catalog list: services with their filters, the specialties and the count of unpriced ones.
/// Typing waits 150 ms before the search runs, as the patient list does.
class CatalogListCubit extends Cubit<CatalogListState> {
  CatalogListCubit({
    required this.watchServicesUsecase,
    required this.watchDepartmentsUsecase,
    required this.watchNeedingPriceCountUsecase,
  }) : super(const CatalogListState());

  final WatchServicesUsecase watchServicesUsecase;
  final WatchDepartmentsUsecase watchDepartmentsUsecase;
  final WatchNeedingPriceCountUsecase watchNeedingPriceCountUsecase;

  static const Duration searchDelay = Duration(milliseconds: 150);

  StreamSubscription<Either<Failure, List<ServiceEntity>>>? _services;
  StreamSubscription<Either<Failure, List<DepartmentEntity>>>? _departments;
  StreamSubscription<Either<Failure, int>>? _count;
  Timer? _debounce;

  void watch() {
    _departments?.cancel();
    _departments = watchDepartmentsUsecase(params: const NoParams()).listen(
      (Either<Failure, List<DepartmentEntity>> r) => r.fold(
        (Failure f) => _fail(f),
        (List<DepartmentEntity> list) => _emitIfOpen(state.copyWith(departments: list)),
      ),
    );
    _count?.cancel();
    _count = watchNeedingPriceCountUsecase(params: const NoParams()).listen(
      (Either<Failure, int> r) =>
          r.fold((Failure f) => _fail(f), (int n) => _emitIfOpen(state.copyWith(needingPrice: n))),
    );
    _resubscribeServices();
  }

  void search(String text) {
    _debounce?.cancel();
    _debounce = Timer(searchDelay, () {
      _emitIfOpen(state.copyWith(query: text));
      _resubscribeServices();
    });
  }

  void filterDepartment(String? departmentId) {
    _emitIfOpen(state.copyWith(departmentId: departmentId, clearDepartment: departmentId == null));
    _resubscribeServices();
  }

  void toggleInactive() {
    _emitIfOpen(state.copyWith(includeInactive: !state.includeInactive));
    _resubscribeServices();
  }

  void toggleNeedingPrice() {
    _emitIfOpen(state.copyWith(onlyNeedingPrice: !state.onlyNeedingPrice));
    _resubscribeServices();
  }

  void _resubscribeServices() {
    _services?.cancel();
    _services =
        watchServicesUsecase(
          params: WatchServicesParams(
            query: state.query,
            departmentId: state.departmentId,
            onlyNeedingPrice: state.onlyNeedingPrice,
            includeInactive: state.includeInactive,
          ),
        ).listen(
          (Either<Failure, List<ServiceEntity>> r) => r.fold(
            (Failure f) => _fail(f),
            (List<ServiceEntity> list) =>
                _emitIfOpen(state.copyWith(services: list, loaded: true, clearFailure: true)),
          ),
        );
  }

  void _fail(Failure f) => _emitIfOpen(state.copyWith(failure: f, loaded: true));

  void _emitIfOpen(CatalogListState s) {
    if (!isClosed) {
      emit(s);
    }
  }

  @override
  Future<void> close() {
    _debounce?.cancel();
    _services?.cancel();
    _departments?.cancel();
    _count?.cancel();
    return super.close();
  }
}
