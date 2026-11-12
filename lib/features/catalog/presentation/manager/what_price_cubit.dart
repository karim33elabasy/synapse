import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';
import 'package:synapse/features/catalog/domain/params/price_params.dart';
import 'package:synapse/features/catalog/domain/rules/price_resolver.dart';
import 'package:synapse/features/catalog/domain/usecases/catalog_usecases.dart';
import 'package:synapse/features/catalog/domain/usecases/price_usecases.dart';
import 'package:synapse/features/catalog/domain/usecases/resolve_price_usecase.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_branch_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_service_rule_entity.dart';
import 'package:synapse/features/doctors/domain/rules/offered_services.dart';
import 'package:synapse/features/doctors/domain/usecases/doctor_usecases.dart';
import 'package:synapse/features/doctors/domain/usecases/period_usecases.dart';

class WhatPriceState extends Equatable {
  const WhatPriceState({
    this.services = const <ServiceEntity>[],
    this.branches = const <DoctorBranchEntity>[],
    this.doctors = const <DoctorEntity>[],
    this.currency,
    this.itemId,
    this.branchId,
    this.doctorId,
    this.applied,
    this.busy = false,
    this.failure,
  });

  final List<ServiceEntity> services;
  final List<DoctorBranchEntity> branches;

  /// The doctors who offer the chosen service (offered by specialty or by an include).
  final List<DoctorEntity> doctors;
  final CurrencyCode? currency;
  final String? itemId;
  final String? branchId;
  final String? doctorId;
  final AppliedPrice? applied;
  final bool busy;
  final Failure? failure;

  WhatPriceState copyWith({
    List<ServiceEntity>? services,
    List<DoctorBranchEntity>? branches,
    List<DoctorEntity>? doctors,
    CurrencyCode? currency,
    String? itemId,
    String? branchId,
    bool clearBranch = false,
    String? doctorId,
    bool clearDoctor = false,
    AppliedPrice? applied,
    bool? busy,
    Failure? failure,
    bool clearFailure = false,
  }) => WhatPriceState(
    services: services ?? this.services,
    branches: branches ?? this.branches,
    doctors: doctors ?? this.doctors,
    currency: currency ?? this.currency,
    itemId: itemId ?? this.itemId,
    branchId: clearBranch ? null : (branchId ?? this.branchId),
    doctorId: clearDoctor ? null : (doctorId ?? this.doctorId),
    applied: applied ?? this.applied,
    busy: busy ?? this.busy,
    failure: clearFailure ? null : (failure ?? this.failure),
  );

  ServiceEntity? get service {
    for (final ServiceEntity s in services) {
      if (s.id == itemId) {
        return s;
      }
    }
    return null;
  }

  @override
  List<Object?> get props => <Object?>[
    services,
    branches,
    doctors,
    currency,
    itemId,
    branchId,
    doctorId,
    applied,
    busy,
    failure,
  ];
}

/// The "What will the patient pay?" view (specs/003 T114): the price for a service at a branch and with a
/// doctor, the reason it applies, and the clinic price to set when none is set.
class WhatPriceCubit extends Cubit<WhatPriceState> {
  WhatPriceCubit({
    required this.watchServicesUsecase,
    required this.watchBranchesUsecase,
    required this.watchDoctorsUsecase,
    required this.watchRulesUsecase,
    required this.watchCurrencyUsecase,
    required this.resolveUsecase,
    required this.setClinicPriceUsecase,
    required this.member,
  }) : super(const WhatPriceState());

  final WatchServicesUsecase watchServicesUsecase;
  final WatchBranchesUsecase watchBranchesUsecase;
  final WatchDoctorsUsecase watchDoctorsUsecase;
  final WatchAllServiceRulesUsecase watchRulesUsecase;
  final WatchClinicCurrencyUsecase watchCurrencyUsecase;
  final ResolvePriceUsecase resolveUsecase;
  final SetClinicPriceUsecase setClinicPriceUsecase;
  final CurrentMember? member;

  final List<StreamSubscription<dynamic>> _subs = <StreamSubscription<dynamic>>[];
  StreamSubscription<dynamic>? _resolve;
  List<DoctorServiceRuleEntity> _rules = const <DoctorServiceRuleEntity>[];
  List<DoctorEntity> _allDoctors = const <DoctorEntity>[];

  void watch() {
    _subs
      ..add(
        watchServicesUsecase(params: const WatchServicesParams()).listen((dynamic r) {
          r.fold((_) {}, (List<ServiceEntity> list) => _set(state.copyWith(services: list)));
        }),
      )
      ..add(
        watchBranchesUsecase(params: const NoParams()).listen((dynamic r) {
          r.fold((_) {}, (List<DoctorBranchEntity> list) => _set(state.copyWith(branches: list)));
        }),
      )
      ..add(
        watchDoctorsUsecase(params: const WatchDoctorsParams()).listen((dynamic r) {
          r.fold((_) {}, (List<DoctorEntity> list) {
            _allDoctors = list;
            _set(state.copyWith(doctors: _offering()));
          });
        }),
      )
      ..add(
        watchRulesUsecase(params: const NoParams()).listen((dynamic r) {
          r.fold((_) {}, (List<DoctorServiceRuleEntity> list) {
            _rules = list;
            _set(state.copyWith(doctors: _offering()));
          });
        }),
      )
      ..add(
        watchCurrencyUsecase(params: const NoParams()).listen((dynamic r) {
          r.fold((_) {}, (CurrencyCode c) => _set(state.copyWith(currency: c)));
        }),
      );
  }

  /// The doctors who offer the chosen service, from their specialty and their exceptions.
  List<DoctorEntity> _offering() {
    final ServiceEntity? s = state.service;
    if (s == null) {
      return const <DoctorEntity>[];
    }
    return <DoctorEntity>[
      for (final DoctorEntity d in _allDoctors)
        if (d.isActive &&
            OfferedServices.resolve(
              doctor: d,
              allServices: <ServiceEntity>[s],
              rules: _rules,
            ).isNotEmpty)
          d,
    ];
  }

  void chooseService(String itemId) {
    _set(
      WhatPriceState(
        services: state.services,
        branches: state.branches,
        currency: state.currency,
        itemId: itemId,
        branchId: state.branchId,
      ),
    );
    _set(state.copyWith(doctors: _offering()));
    _resolveNow();
  }

  void chooseBranch(String? branchId) {
    _set(state.copyWith(branchId: branchId, clearBranch: branchId == null));
    _resolveNow();
  }

  void chooseDoctor(String? doctorId) {
    _set(state.copyWith(doctorId: doctorId, clearDoctor: doctorId == null));
    _resolveNow();
  }

  void _resolveNow() {
    _resolve?.cancel();
    final String? itemId = state.itemId;
    if (itemId == null) {
      return;
    }
    _resolve =
        resolveUsecase(
          params: ResolvePriceParams(
            itemId: itemId,
            branchId: state.branchId,
            doctorId: state.doctorId,
          ),
        ).listen((dynamic r) {
          r.fold(
            (Failure f) => _set(state.copyWith(failure: f)),
            (AppliedPrice p) => _set(state.copyWith(applied: p, clearFailure: true)),
          );
        });
  }

  /// Sets the clinic price of the chosen service (the owner, when none is set). Returns true when saved.
  Future<bool> setClinicPrice(Money price) async {
    final String? itemId = state.itemId;
    if (itemId == null) {
      return false;
    }
    _set(state.copyWith(busy: true, clearFailure: true));
    final Either<Failure, Unit> r = await setClinicPriceUsecase(
      params: SetClinicPriceParams(itemId: itemId, price: price, member: member),
    );
    final bool ok = r.isRight();
    r.fold(
      (Failure f) => _set(state.copyWith(busy: false, failure: f)),
      (_) => _set(state.copyWith(busy: false, clearFailure: true)),
    );
    return ok;
  }

  void _set(WhatPriceState s) {
    if (!isClosed) {
      emit(s);
    }
  }

  @override
  Future<void> close() async {
    for (final StreamSubscription<dynamic> s in _subs) {
      await s.cancel();
    }
    await _resolve?.cancel();
    return super.close();
  }
}
