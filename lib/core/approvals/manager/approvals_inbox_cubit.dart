import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/approvals/domain/entities/approval.dart';
import 'package:synapse/core/approvals/domain/params/approval_params.dart';
import 'package:synapse/core/approvals/domain/usecases/approvals_usecases.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';

enum InboxStatus { loading, ready, error }

class ApprovalsInboxState extends Equatable {
  const ApprovalsInboxState({
    this.status = InboxStatus.loading,
    this.items = const <Approval>[],
    this.busyId,
    this.failure,
    this.decided = 0,
    this.lastApproved = true,
  });

  final InboxStatus status;
  final List<Approval> items;
  final String? busyId;
  final Failure? failure;

  /// Bumps on each successful decision so the screen can show one toast.
  final int decided;
  final bool lastApproved;

  ApprovalsInboxState copyWith({
    InboxStatus? status,
    List<Approval>? items,
    String? busyId,
    bool clearBusy = false,
    Failure? failure,
    bool clearFailure = false,
    int? decided,
    bool? lastApproved,
  }) => ApprovalsInboxState(
    status: status ?? this.status,
    items: items ?? this.items,
    busyId: clearBusy ? null : (busyId ?? this.busyId),
    failure: clearFailure ? null : (failure ?? this.failure),
    decided: decided ?? this.decided,
    lastApproved: lastApproved ?? this.lastApproved,
  );

  @override
  List<Object?> get props => <Object?>[
    status,
    items.map((Approval a) => a.id).toList(),
    busyId,
    failure,
    decided,
    lastApproved,
  ];
}

/// Pending requests for a manager: approve or reject from this PC.
class ApprovalsInboxCubit extends Cubit<ApprovalsInboxState> {
  ApprovalsInboxCubit({required this.watch, required this.approve, required this.reject})
    : super(const ApprovalsInboxState()) {
    start();
  }

  final WatchPendingApprovalsUsecase watch;
  final DecideApprovalUsecase approve;
  final DecideApprovalUsecase reject;
  StreamSubscription<Either<Failure, List<Approval>>>? _sub;

  void start() {
    emit(state.copyWith(status: InboxStatus.loading, clearFailure: true));
    _sub?.cancel();
    _sub = watch(params: const NoParams()).listen(
      (Either<Failure, List<Approval>> r) {
        if (isClosed) return;
        r.fold(
          (Failure f) => emit(state.copyWith(status: InboxStatus.error, failure: f)),
          (List<Approval> v) => emit(state.copyWith(status: InboxStatus.ready, items: v)),
        );
      },
      onError: (Object _) {
        if (isClosed) return;
        emit(
          state.copyWith(
            status: InboxStatus.error,
            failure: const StorageFailure(errorMessage: 'approvals_stream'),
          ),
        );
      },
    );
  }

  Future<void> decide(Approval a, {required bool ok, String? rejectReason}) async {
    if (state.busyId != null) return;
    emit(state.copyWith(busyId: a.id, clearFailure: true));
    final DecideApprovalParams p = DecideApprovalParams(
      approvalId: a.id,
      rejectReason: rejectReason,
    );
    final Either<Failure, void> r = await (ok ? approve : reject)(params: p);
    if (isClosed) return;
    r.fold(
      (Failure f) => emit(state.copyWith(clearBusy: true, failure: f)),
      (_) => emit(state.copyWith(clearBusy: true, decided: state.decided + 1, lastApproved: ok)),
    );
  }

  @override
  Future<void> close() {
    _sub?.cancel();
    return super.close();
  }
}
