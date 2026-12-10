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
import 'package:synapse/features/catalog/domain/params/price_params.dart';
import 'package:synapse/features/catalog/domain/usecases/price_usecases.dart';
import 'package:synapse/features/catalog/domain/usecases/set_branch_price_usecase.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_branch_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/usecases/doctor_usecases.dart';
import 'package:synapse/features/doctors/domain/usecases/period_usecases.dart';

class PriceExceptionsState extends Equatable {
  const PriceExceptionsState({
    this.overrides = ItemPriceOverrides.none,
    this.branches = const <DoctorBranchEntity>[],
    this.doctors = const <DoctorEntity>[],
    this.currency,
    this.busy = false,
    this.failure,
  });

  final ItemPriceOverrides overrides;

  /// The clinic's active branches.
  final List<DoctorBranchEntity> branches;

  /// The clinic's working doctors.
  final List<DoctorEntity> doctors;
  final CurrencyCode? currency;
  final bool busy;
  final Failure? failure;

  int get count => overrides.branchMinor.length + overrides.doctorMinor.length;

  Map<String, Money> get branchPrices => _money(overrides.branchMinor);

  Map<String, Money> get doctorPrices => _money(overrides.doctorMinor);

  Map<String, Money> _money(Map<String, int> m) => currency == null
      ? const <String, Money>{}
      : <String, Money>{
          for (final MapEntry<String, int> e in m.entries) e.key: Money(e.value, currency!),
        };

  PriceExceptionsState copyWith({
    ItemPriceOverrides? overrides,
    List<DoctorBranchEntity>? branches,
    List<DoctorEntity>? doctors,
    CurrencyCode? currency,
    bool? busy,
    Failure? failure,
    bool clearFailure = false,
  }) => PriceExceptionsState(
    overrides: overrides ?? this.overrides,
    branches: branches ?? this.branches,
    doctors: doctors ?? this.doctors,
    currency: currency ?? this.currency,
    busy: busy ?? this.busy,
    failure: clearFailure ? null : (failure ?? this.failure),
  );

  @override
  List<Object?> get props => <Object?>[overrides, branches, doctors, currency, busy, failure];
}

/// The branch and doctor prices of one service (specs/012 T043), live, with add, change and remove.
class PriceExceptionsCubit extends Cubit<PriceExceptionsState> {
  PriceExceptionsCubit({
    required this.itemId,
    required this.member,
    required this.watchOverridesUsecase,
    required this.watchBranchesUsecase,
    required this.watchDoctorsUsecase,
    required this.watchCurrencyUsecase,
    required this.setBranchPriceUsecase,
    required this.setDoctorPriceUsecase,
  }) : super(const PriceExceptionsState());

  final String itemId;
  final CurrentMember? member;
  final WatchItemPricesUsecase watchOverridesUsecase;
  final WatchBranchesUsecase watchBranchesUsecase;
  final WatchDoctorsUsecase watchDoctorsUsecase;
  final WatchClinicCurrencyUsecase watchCurrencyUsecase;
  final SetBranchPriceUsecase setBranchPriceUsecase;
  final SetDoctorPriceUsecase setDoctorPriceUsecase;

  final List<StreamSubscription<dynamic>> _subs = <StreamSubscription<dynamic>>[];

  void watch() {
    for (final StreamSubscription<dynamic> s in _subs) {
      unawaited(s.cancel());
    }
    _subs
      ..clear()
      ..add(
        watchOverridesUsecase(params: itemId).listen((Either<Failure, ItemPriceOverrides> r) {
          r.fold((_) {}, (ItemPriceOverrides o) => _emit(state.copyWith(overrides: o)));
        }),
      )
      ..add(
        watchBranchesUsecase(params: const NoParams()).listen((
          Either<Failure, List<DoctorBranchEntity>> r,
        ) {
          r.fold((_) {}, (List<DoctorBranchEntity> b) => _emit(state.copyWith(branches: b)));
        }),
      )
      ..add(
        watchDoctorsUsecase(params: const WatchDoctorsParams()).listen((
          Either<Failure, List<DoctorEntity>> r,
        ) {
          r.fold(
            (_) {},
            (List<DoctorEntity> d) =>
                _emit(state.copyWith(doctors: d.where((DoctorEntity x) => x.isActive).toList())),
          );
        }),
      )
      ..add(
        watchCurrencyUsecase(params: const NoParams()).listen((Either<Failure, CurrencyCode> r) {
          r.fold((_) {}, (CurrencyCode c) => _emit(state.copyWith(currency: c)));
        }),
      );
  }

  /// Sets (null removes) a branch's own price. Returns true when saved.
  Future<bool> setBranchPrice(String branchId, Money? price) => _run(
    setBranchPriceUsecase(
      params: SetBranchPriceParams(
        itemId: itemId,
        branchId: branchId,
        newMinor: price?.minor,
        member: member,
      ),
    ),
  );

  /// Sets (null removes) a doctor's own price, used in every branch. Returns true when saved.
  Future<bool> setDoctorPrice(String doctorId, Money? price) => _run(
    setDoctorPriceUsecase(
      params: SetDoctorPriceParams(
        itemId: itemId,
        doctorId: doctorId,
        newMinor: price?.minor,
        member: member,
      ),
    ),
  );

  Future<bool> _run(Future<Either<Failure, Unit>> call) async {
    _emit(state.copyWith(busy: true, clearFailure: true));
    final Either<Failure, Unit> r = await call;
    r.fold(
      (Failure f) => _emit(state.copyWith(busy: false, failure: f)),
      (_) => _emit(state.copyWith(busy: false, clearFailure: true)),
    );
    return r.isRight();
  }

  void _emit(PriceExceptionsState s) {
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
