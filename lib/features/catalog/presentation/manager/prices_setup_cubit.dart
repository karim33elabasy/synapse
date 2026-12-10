import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/features/catalog/domain/entities/department_entity.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';
import 'package:synapse/features/catalog/domain/params/price_params.dart';
import 'package:synapse/features/catalog/domain/usecases/catalog_setup_usecases.dart';
import 'package:synapse/features/catalog/domain/usecases/catalog_usecases.dart';
import 'package:synapse/features/catalog/domain/usecases/price_usecases.dart';

/// One specialty's services on the prices page.
class PriceGroup extends Equatable {
  const PriceGroup({required this.department, required this.services});

  final DepartmentEntity department;
  final List<ServiceEntity> services;

  int get unpriced => services.where((ServiceEntity s) => s.needsPrice).length;

  @override
  List<Object?> get props => <Object?>[department, services];
}

class PricesSetupState extends Equatable {
  const PricesSetupState({
    this.services = const <ServiceEntity>[],
    this.departments = const <DepartmentEntity>[],
    this.exceptions = const <String, int>{},
    this.currency,
    this.loaded = false,
    this.failure,
  });

  final List<ServiceEntity> services;
  final List<DepartmentEntity> departments;

  /// Service id → its branch and doctor prices.
  final Map<String, int> exceptions;
  final CurrencyCode? currency;
  final bool loaded;
  final Failure? failure;

  int get unpriced => services.where((ServiceEntity s) => s.needsPrice).length;

  /// The working specialties that have services, in the clinic's order; services by name.
  List<PriceGroup> get groups => <PriceGroup>[
    for (final DepartmentEntity d in departments)
      if (d.isActive && services.any((ServiceEntity s) => s.departmentId == d.id))
        PriceGroup(
          department: d,
          services: services.where((ServiceEntity s) => s.departmentId == d.id).toList(),
        ),
  ];

  PricesSetupState copyWith({
    List<ServiceEntity>? services,
    List<DepartmentEntity>? departments,
    Map<String, int>? exceptions,
    CurrencyCode? currency,
    bool? loaded,
    Failure? failure,
    bool clearFailure = false,
  }) => PricesSetupState(
    services: services ?? this.services,
    departments: departments ?? this.departments,
    exceptions: exceptions ?? this.exceptions,
    currency: currency ?? this.currency,
    loaded: loaded ?? this.loaded,
    failure: clearFailure ? null : (failure ?? this.failure),
  );

  @override
  List<Object?> get props => <Object?>[
    services,
    departments,
    exceptions,
    currency,
    loaded,
    failure,
  ];
}

/// The prices page of the setup guide (specs/012 T044): the clinic's working services grouped by
/// specialty, the unpriced ones counted, and the number of exceptions per service, live.
class PricesSetupCubit extends Cubit<PricesSetupState> {
  PricesSetupCubit({
    required this.watchServicesUsecase,
    required this.watchDepartmentsUsecase,
    required this.watchCurrencyUsecase,
    required this.watchExceptionsUsecase,
    required this.setClinicPriceUsecase,
    required this.member,
  }) : super(const PricesSetupState());

  final WatchServicesUsecase watchServicesUsecase;
  final WatchDepartmentsUsecase watchDepartmentsUsecase;
  final WatchClinicCurrencyUsecase watchCurrencyUsecase;
  final WatchPriceExceptionCountsUsecase watchExceptionsUsecase;
  final SetClinicPriceUsecase setClinicPriceUsecase;
  final CurrentMember? member;

  final List<StreamSubscription<dynamic>> _subs = <StreamSubscription<dynamic>>[];

  void watch() {
    for (final StreamSubscription<dynamic> s in _subs) {
      unawaited(s.cancel());
    }
    _subs
      ..clear()
      ..add(
        watchServicesUsecase(params: const WatchServicesParams())
            .listen((Either<Failure, List<ServiceEntity>> r) {
              r.fold(
                (Failure f) => _emit(state.copyWith(failure: f, loaded: true)),
                (List<ServiceEntity> list) =>
                    _emit(state.copyWith(services: list, loaded: true, clearFailure: true)),
              );
            }),
      )
      ..add(
        watchDepartmentsUsecase(params: const NoParams())
            .listen((Either<Failure, List<DepartmentEntity>> r) {
              r.fold((_) {}, (List<DepartmentEntity> d) => _emit(state.copyWith(departments: d)));
            }),
      )
      ..add(
        watchCurrencyUsecase(params: const NoParams()).listen((Either<Failure, CurrencyCode> r) {
          r.fold((_) {}, (CurrencyCode c) => _emit(state.copyWith(currency: c)));
        }),
      )
      ..add(
        watchExceptionsUsecase(params: const NoParams())
            .listen((Either<Failure, Map<String, int>> r) {
              r.fold((_) {}, (Map<String, int> m) => _emit(state.copyWith(exceptions: m)));
            }),
      );
  }

  /// Saves one clinic price. Returns the failure, or null when saved.
  Future<Failure?> save(ServiceEntity service, Money price) async {
    final Either<Failure, Unit> r = await setClinicPriceUsecase(
      params: SetClinicPriceParams(itemId: service.id, price: price, member: member),
    );
    return r.fold((Failure f) => f, (_) => null);
  }

  void _emit(PricesSetupState s) {
    if (!isClosed) {
      emit(s);
    }
  }

  @override
  Future<void> close() async {
    for (final StreamSubscription<dynamic> s in _subs) {
      await s.cancel();
    }
    return super.close();
  }
}
