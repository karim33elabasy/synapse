import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/room/domain/room_repository.dart';
import 'package:synapse/features/room/domain/room_view.dart';

class RoomState extends Equatable {
  const RoomState({this.view, this.sending = false, this.sentSeq = 0, this.failed = false});

  /// `null` until the first local read.
  final RoomView? view;
  final bool sending;

  /// Bumps each time Ready is sent, so the page shows the confirmation again.
  final int sentSeq;
  final bool failed;

  RoomState copyWith({RoomView? view, bool? sending, int? sentSeq, bool? failed}) => RoomState(
    view: view ?? this.view,
    sending: sending ?? this.sending,
    sentSeq: sentSeq ?? this.sentSeq,
    failed: failed ?? this.failed,
  );

  @override
  List<Object?> get props => <Object?>[view, sending, sentSeq, failed];
}

/// One doctor's room screen (specs/010 US7).
class RoomCubit extends Cubit<RoomState> {
  RoomCubit({
    required this.doctorId,
    required this.branchId,
    required this.clock,
    required this.repo,
  }) : super(const RoomState());

  final String doctorId;
  final String branchId;
  final ClockService clock;
  final RoomRepository repo;

  StreamSubscription<RoomView>? _sub;

  void start() {
    final DateTime day = ClinicTime.at(clock.now(), ClinicTime.clinicZone).date;
    _sub = repo.watch(doctorId, branchId, day).listen((RoomView v) {
      if (!isClosed) {
        emit(state.copyWith(view: v));
      }
    }, onError: (_) {});
  }

  /// "Ready for next": tells reception. Safe to press twice.
  Future<void> ready() async {
    if (state.sending) {
      return;
    }
    emit(state.copyWith(sending: true, failed: false));
    try {
      await repo.setReady(doctorId, branchId);
      if (!isClosed) {
        emit(state.copyWith(sending: false, sentSeq: state.sentSeq + 1));
      }
    } catch (_) {
      if (!isClosed) {
        emit(state.copyWith(sending: false, failed: true));
      }
    }
  }

  @override
  Future<void> close() async {
    await _sub?.cancel();
    return super.close();
  }
}
