import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/patients/domain/entities/came_from.dart';
import 'package:synapse/features/patients/domain/usecases/lead_usecases.dart';

class CameFromState extends Equatable {
  const CameFromState({this.cameFrom, this.linkWaiting = false, this.loaded = false});

  final CameFrom? cameFrom;

  /// A lead was linked to this person on this PC and waits for the internet.
  final bool linkWaiting;
  final bool loaded;

  @override
  List<Object?> get props => <Object?>[cameFrom, linkWaiting, loaded];
}

/// The profile's "Came from" (specs/016 T033) and its "Will link when online" note.
class CameFromCubit extends Cubit<CameFromState> {
  CameFromCubit({required this.watchCameFromUsecase, required this.watchLeadLinkWaitingUsecase})
    : super(const CameFromState());

  final WatchCameFromUsecase watchCameFromUsecase;
  final WatchLeadLinkWaitingUsecase watchLeadLinkWaitingUsecase;

  final List<StreamSubscription<Object?>> _subs = <StreamSubscription<Object?>>[];

  void watch(String contactId) {
    for (final StreamSubscription<Object?> s in _subs) {
      unawaited(s.cancel());
    }
    _subs
      ..clear()
      ..add(
        watchCameFromUsecase(params: contactId).listen((Either<Failure, CameFrom?> r) {
          if (!isClosed) {
            r.fold(
              (_) => emit(
                CameFromState(
                  cameFrom: state.cameFrom,
                  linkWaiting: state.linkWaiting,
                  loaded: true,
                ),
              ),
              (CameFrom? c) =>
                  emit(CameFromState(cameFrom: c, linkWaiting: state.linkWaiting, loaded: true)),
            );
          }
        }),
      )
      ..add(
        watchLeadLinkWaitingUsecase(params: contactId).listen((Either<Failure, bool> r) {
          if (!isClosed) {
            emit(
              CameFromState(
                cameFrom: state.cameFrom,
                linkWaiting: r.getOrElse(() => false),
                loaded: state.loaded,
              ),
            );
          }
        }),
      );
  }

  @override
  Future<void> close() async {
    for (final StreamSubscription<Object?> s in _subs) {
      await s.cancel();
    }
    return super.close();
  }
}
