import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/settings/domain/entities/ads_settings.dart';
import 'package:synapse/features/settings/domain/usecases/ads_settings_usecases.dart';

class AdsSettingsState extends Equatable {
  const AdsSettingsState({this.loaded = false, this.settings, this.busy = false, this.failure});

  final bool loaded;

  /// The clinic's ad settings on this PC; null until the row has synced.
  final AdsSettings? settings;
  final bool busy;
  final Failure? failure;

  AdsSettingsState copyWith({
    bool? loaded,
    AdsSettings? Function()? settings,
    bool? busy,
    Failure? Function()? failure,
  }) => AdsSettingsState(
    loaded: loaded ?? this.loaded,
    settings: settings == null ? this.settings : settings(),
    busy: busy ?? this.busy,
    failure: failure == null ? this.failure : failure(),
  );

  @override
  List<Object?> get props => <Object?>[loaded, settings, busy, failure];
}

/// Settings › Ads (specs/018 T016). [canSend] is `reports.money_ads`: only then the "Send outcomes to Meta" switch
/// can be changed. Works offline: the switch uploads through `merge_row`.
class AdsSettingsCubit extends Cubit<AdsSettingsState> {
  AdsSettingsCubit({required this.canSend, required this.watchUsecase, required this.sendUsecase})
    : super(const AdsSettingsState());

  final bool canSend;
  final WatchAdsSettingsUsecase watchUsecase;
  final SetSendOutcomesUsecase sendUsecase;

  StreamSubscription<Either<Failure, AdsSettings?>>? _sub;

  void start() {
    _sub ??= watchUsecase(params: const NoParams()).listen(
      (Either<Failure, AdsSettings?> r) => r.fold(
        (Failure f) => _emit(state.copyWith(loaded: true, failure: () => f)),
        (AdsSettings? s) => _emit(state.copyWith(loaded: true, settings: () => s)),
      ),
    );
  }

  void _emit(AdsSettingsState s) {
    if (!isClosed) {
      emit(s);
    }
  }

  /// Turns "Send outcomes to Meta" on or off. Answers whether it was saved on this PC.
  Future<bool> setSendOutcomes({required bool on}) async {
    final AdsSettings? s = state.settings;
    if (s == null) {
      return false;
    }
    _emit(state.copyWith(busy: true, failure: () => null));
    final Either<Failure, Unit> r = await sendUsecase(
      params: SendOutcomesParams(id: s.id, on: on),
    );
    _emit(state.copyWith(busy: false, failure: () => r.fold((Failure f) => f, (_) => null)));
    return r.isRight();
  }

  @override
  Future<void> close() async {
    await _sub?.cancel();
    return super.close();
  }
}
