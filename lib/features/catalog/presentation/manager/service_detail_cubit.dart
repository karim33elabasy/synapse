import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/features/catalog/domain/entities/item_price_overrides_entity.dart';
import 'package:synapse/features/catalog/domain/entities/price_change_entity.dart';
import 'package:synapse/features/catalog/domain/entities/visit_charge_rule.dart';
import 'package:synapse/features/catalog/domain/params/manage_params.dart';
import 'package:synapse/features/catalog/domain/params/price_params.dart';
import 'package:synapse/features/catalog/domain/usecases/charge_rules_usecases.dart';
import 'package:synapse/features/catalog/domain/usecases/manage_usecases.dart';
import 'package:synapse/features/catalog/domain/usecases/price_usecases.dart';
import 'package:synapse/features/catalog/domain/usecases/set_branch_price_usecase.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_branch_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/usecases/doctor_usecases.dart';
import 'package:synapse/features/doctors/domain/usecases/period_usecases.dart';

class ServiceDetailState extends Equatable {
  const ServiceDetailState({
    this.currency,
    this.history = const <PriceChangeEntity>[],
    this.loaded = false,
    this.failure,
    this.busy = false,
    this.overrides = ItemPriceOverrides.none,
    this.branches = const <DoctorBranchEntity>[],
    this.doctors = const <DoctorEntity>[],
    this.chargeRules = const <VisitChargeRule>[],
  });

  /// The clinic's automatic visit charges (this service's specialty rule is shown and set here).
  final List<VisitChargeRule> chargeRules;

  /// The clinic's currency; null until it has been read (editing waits for it).
  final CurrencyCode? currency;
  final List<PriceChangeEntity> history;
  final bool loaded;
  final Failure? failure;
  final bool busy;

  /// Branch and doctor price overrides of this service.
  final ItemPriceOverrides overrides;

  /// The clinic's active branches (the branch section shows only with more than one).
  final List<DoctorBranchEntity> branches;

  /// The clinic's doctors, for the doctor prices list.
  final List<DoctorEntity> doctors;

  ServiceDetailState copyWith({
    CurrencyCode? currency,
    List<PriceChangeEntity>? history,
    bool? loaded,
    Failure? failure,
    bool clearFailure = false,
    bool? busy,
    ItemPriceOverrides? overrides,
    List<DoctorBranchEntity>? branches,
    List<DoctorEntity>? doctors,
    List<VisitChargeRule>? chargeRules,
  }) => ServiceDetailState(
    chargeRules: chargeRules ?? this.chargeRules,
    overrides: overrides ?? this.overrides,
    branches: branches ?? this.branches,
    doctors: doctors ?? this.doctors,
    currency: currency ?? this.currency,
    history: history ?? this.history,
    loaded: loaded ?? this.loaded,
    failure: clearFailure ? null : (failure ?? this.failure),
    busy: busy ?? this.busy,
  );

  @override
  List<Object?> get props => <Object?>[
    currency,
    history,
    loaded,
    failure,
    busy,
    overrides,
    branches,
    doctors,
    chargeRules,
  ];
}

/// One service's price history, live, and the change of its clinic price.
class ServiceDetailCubit extends Cubit<ServiceDetailState> {
  ServiceDetailCubit({
    required this.watchHistoryUsecase,
    required this.setPriceUsecase,
    required this.watchCurrencyUsecase,
    required this.setActiveUsecase,
    required this.itemId,
    required this.member,
    required this.watchOverridesUsecase,
    required this.watchBranchesUsecase,
    required this.watchDoctorsUsecase,
    required this.setBranchPriceUsecase,
    this.watchChargeRules,
    this.setChargeRule,
  }) : super(const ServiceDetailState());

  /// «بيتحسب تلقائي مع زيارات التخصص» (phase 2); null hides it.
  final WatchChargeRulesUsecase? watchChargeRules;
  final SetChargeRuleUsecase? setChargeRule;
  StreamSubscription<dynamic>? _charges;

  /// The specialty's automatic charge of this service; null: not charged automatically.
  AutoCharge? autoChargeIn(String departmentId) => state.chargeRules
      .where(
        (VisitChargeRule r) => r.departmentId == departmentId && r.itemId == itemId && r.isActive,
      )
      .firstOrNull
      ?.appliesOn;

  /// Sets (or clears, [on] null) the specialty's automatic charge of this service.
  Future<void> setAutoCharge(String departmentId, AutoCharge? on) async {
    final SetChargeRuleUsecase? u = setChargeRule;
    if (u == null) {
      return;
    }
    _emitIfOpen(state.copyWith(busy: true, clearFailure: true));
    final Either<Failure, Unit> r = await u(
      params: SetChargeRuleParams(
        itemId: itemId,
        departmentId: departmentId,
        appliesOn: on,
        member: member,
      ),
    );
    r.fold(
      (Failure f) => _emitIfOpen(state.copyWith(busy: false, failure: f)),
      (_) => _emitIfOpen(state.copyWith(busy: false, clearFailure: true)),
    );
  }

  final WatchPriceHistoryUsecase watchHistoryUsecase;
  final SetClinicPriceUsecase setPriceUsecase;
  final WatchClinicCurrencyUsecase watchCurrencyUsecase;
  final SetServiceActiveUsecase setActiveUsecase;
  final String itemId;
  final CurrentMember? member;
  final WatchItemPricesUsecase watchOverridesUsecase;
  final WatchBranchesUsecase watchBranchesUsecase;
  final WatchDoctorsUsecase watchDoctorsUsecase;
  final SetBranchPriceUsecase setBranchPriceUsecase;

  StreamSubscription<dynamic>? _history;
  StreamSubscription<dynamic>? _currency;
  StreamSubscription<dynamic>? _overrides;
  StreamSubscription<dynamic>? _branches;
  StreamSubscription<dynamic>? _doctors;

  void watch() {
    _charges = watchChargeRules?.call(params: const NoParams()).listen((
      Either<Failure, List<VisitChargeRule>> r,
    ) {
      r.fold((_) {}, (List<VisitChargeRule> l) => _emitIfOpen(state.copyWith(chargeRules: l)));
    });
    _overrides?.cancel();
    _overrides = watchOverridesUsecase(params: itemId).listen((dynamic r) {
      r.fold((_) {}, (ItemPriceOverrides o) => _emitIfOpen(state.copyWith(overrides: o)));
    });
    _branches?.cancel();
    _branches = watchBranchesUsecase(params: const NoParams()).listen((dynamic r) {
      r.fold(
        (_) {},
        (List<DoctorBranchEntity> list) => _emitIfOpen(state.copyWith(branches: list)),
      );
    });
    _doctors?.cancel();
    _doctors = watchDoctorsUsecase(params: const WatchDoctorsParams(includeInactive: true))
        .listen((dynamic r) {
          r.fold((_) {}, (List<DoctorEntity> list) => _emitIfOpen(state.copyWith(doctors: list)));
        });
    _currency?.cancel();
    _currency = watchCurrencyUsecase(params: const NoParams()).listen((dynamic r) {
      r.fold((_) {}, (CurrencyCode c) => _emitIfOpen(state.copyWith(currency: c)));
    });
    _history?.cancel();
    _history = watchHistoryUsecase(params: itemId).listen((dynamic r) {
      r.fold(
        (Failure f) => _emitIfOpen(state.copyWith(failure: f, loaded: true)),
        (List<PriceChangeEntity> list) =>
            _emitIfOpen(state.copyWith(history: list, loaded: true, clearFailure: true)),
      );
    });
  }

  /// [price] null removes the price (the service then needs one again). Returns true when saved.
  Future<bool> setPrice(Money? price, {String? note}) async {
    _emitIfOpen(state.copyWith(busy: true, clearFailure: true));
    final Either<Failure, Unit> r = await setPriceUsecase(
      params: SetClinicPriceParams(itemId: itemId, price: price, member: member, note: note),
    );
    final bool ok = r.isRight();
    r.fold(
      (Failure f) => _emitIfOpen(state.copyWith(busy: false, failure: f)),
      (_) => _emitIfOpen(state.copyWith(busy: false, clearFailure: true)),
    );
    return ok;
  }

  /// Sets (null removes) a branch's own price of this service. Returns true when saved.
  Future<bool> setBranchPrice(String branchId, Money? price) async {
    _emitIfOpen(state.copyWith(busy: true, clearFailure: true));
    final Either<Failure, Unit> r = await setBranchPriceUsecase(
      params: SetBranchPriceParams(
        itemId: itemId,
        branchId: branchId,
        newMinor: price?.minor,
        member: member,
      ),
    );
    final bool ok = r.isRight();
    r.fold(
      (Failure f) => _emitIfOpen(state.copyWith(busy: false, failure: f)),
      (_) => _emitIfOpen(state.copyWith(busy: false, clearFailure: true)),
    );
    return ok;
  }

  /// Turns the service off (kept, hidden from new work) or on again.
  Future<void> setActive({required bool active}) async {
    _emitIfOpen(state.copyWith(busy: true, clearFailure: true));
    final Either<Failure, Unit> r = await setActiveUsecase(
      params: SetActiveParams(id: itemId, active: active, member: member),
    );
    r.fold(
      (Failure f) => _emitIfOpen(state.copyWith(busy: false, failure: f)),
      (_) => _emitIfOpen(state.copyWith(busy: false, clearFailure: true)),
    );
  }

  void _emitIfOpen(ServiceDetailState s) {
    if (!isClosed) {
      emit(s);
    }
  }

  @override
  Future<void> close() async {
    await _charges?.cancel();
    await _history?.cancel();
    await _currency?.cancel();
    await _overrides?.cancel();
    await _branches?.cancel();
    await _doctors?.cancel();
    return super.close();
  }
}
