import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/ad_cash/domain/usecases/ads_share_usecases.dart';

class PatientAdsShareState extends Equatable {
  const PatientAdsShareState({this.on, this.busy = false});

  /// The switch; null until read.
  final bool? on;

  /// A change is being written.
  final bool busy;

  @override
  List<Object?> get props => <Object?>[on, busy];
}

/// The profile's "Share with Meta" (specs/023 US1): read and written on this PC, the change uploads when online.
/// Provided only to members with `reports.money_ads`.
class PatientAdsShareCubit extends Cubit<PatientAdsShareState> {
  PatientAdsShareCubit({
    required this.contactId,
    required this.watchUsecase,
    required this.setUsecase,
  }) : super(const PatientAdsShareState());

  final String contactId;
  final WatchAdsShareUsecase watchUsecase;
  final SetAdsShareUsecase setUsecase;
  StreamSubscription<Either<Failure, bool>>? _sub;

  void start() {
    _sub ??= watchUsecase(params: contactId).listen((Either<Failure, bool> r) {
      r.fold((_) {}, (bool on) {
        if (!isClosed) {
          emit(PatientAdsShareState(on: on, busy: state.busy));
        }
      });
    });
  }

  /// Null when saved, else the failure to show.
  Future<Failure?> set({required bool on}) async {
    emit(PatientAdsShareState(on: state.on, busy: true));
    final Either<Failure, Unit> r = await setUsecase(
      params: AdsShareParams(contactId: contactId, on: on),
    );
    if (isClosed) {
      return null;
    }
    emit(PatientAdsShareState(on: r.isRight() ? on : state.on));
    return r.fold((Failure f) => f, (_) => null);
  }

  @override
  Future<void> close() async {
    await _sub?.cancel();
    return super.close();
  }
}
