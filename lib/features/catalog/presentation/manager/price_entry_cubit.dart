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
import 'package:synapse/features/catalog/domain/usecases/catalog_usecases.dart';
import 'package:synapse/features/catalog/domain/usecases/price_usecases.dart';

class PriceEntryState extends Equatable {
  const PriceEntryState({
    this.services = const <ServiceEntity>[],
    this.currency,
    this.loaded = false,
    this.failure,
  });

  /// Unpriced first, then by specialty and name, so the work to do comes first.
  final List<ServiceEntity> services;
  final CurrencyCode? currency;
  final bool loaded;
  final Failure? failure;

  int get remaining => services.where((ServiceEntity s) => s.needsPrice).length;

  PriceEntryState copyWith({
    List<ServiceEntity>? services,
    CurrencyCode? currency,
    bool? loaded,
    Failure? failure,
    bool clearFailure = false,
  }) => PriceEntryState(
    services: services ?? this.services,
    currency: currency ?? this.currency,
    loaded: loaded ?? this.loaded,
    failure: clearFailure ? null : (failure ?? this.failure),
  );

  @override
  List<Object?> get props => <Object?>[services, currency, loaded, failure];
}

/// Enter prices, keyboard first: one row per service, unpriced first.
class PriceEntryCubit extends Cubit<PriceEntryState> {
  PriceEntryCubit({
    required this.watchServicesUsecase,
    required this.watchCurrencyUsecase,
    required this.setClinicPriceUsecase,
    required this.member,
  }) : super(const PriceEntryState());

  final WatchServicesUsecase watchServicesUsecase;
  final WatchClinicCurrencyUsecase watchCurrencyUsecase;
  final SetClinicPriceUsecase setClinicPriceUsecase;
  final CurrentMember? member;

  StreamSubscription<dynamic>? _services;
  StreamSubscription<dynamic>? _currency;

  void watch() {
    _services?.cancel();
    _services = watchServicesUsecase(params: const WatchServicesParams()).listen((dynamic r) {
      r.fold(
        (Failure f) => _emitIfOpen(state.copyWith(failure: f, loaded: true)),
        (List<ServiceEntity> list) =>
            _emitIfOpen(state.copyWith(services: _ordered(list), loaded: true, clearFailure: true)),
      );
    });
    _currency?.cancel();
    _currency = watchCurrencyUsecase(params: const NoParams()).listen((dynamic r) {
      r.fold((_) {}, (CurrencyCode c) => _emitIfOpen(state.copyWith(currency: c)));
    });
  }

  static List<ServiceEntity> _ordered(List<ServiceEntity> list) {
    final List<ServiceEntity> out = List<ServiceEntity>.of(list);
    out.sort((ServiceEntity a, ServiceEntity b) {
      if (a.needsPrice != b.needsPrice) {
        return a.needsPrice ? -1 : 1;
      }
      final int d = (a.departmentName ?? '').compareTo(b.departmentName ?? '');
      return d != 0 ? d : a.name.compareTo(b.name);
    });
    return out;
  }

  /// Saves one price. A blank field is not saved here (the screen just moves on).
  Future<void> save(ServiceEntity service, Money money) => saveItem(service.id, money);

  /// Saves the clinic price of the service [itemId] (also right after a new service is saved).
  Future<void> saveItem(String itemId, Money money) async {
    final Either<Failure, Unit> r = await setClinicPriceUsecase(
      params: SetClinicPriceParams(itemId: itemId, price: money, member: member),
    );
    r.fold(
      (Failure f) => _emitIfOpen(state.copyWith(failure: f)),
      (_) => _emitIfOpen(state.copyWith(clearFailure: true)),
    );
  }

  void _emitIfOpen(PriceEntryState s) {
    if (!isClosed) {
      emit(s);
    }
  }

  @override
  Future<void> close() async {
    await _services?.cancel();
    await _currency?.cancel();
    return super.close();
  }
}
