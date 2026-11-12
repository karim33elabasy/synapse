import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/sync/domain/params/discard_issue_params.dart';
import 'package:synapse/core/sync/domain/usecases/sync_usecases.dart';

sealed class IssueActionState extends Equatable {
  const IssueActionState();

  @override
  List<Object?> get props => const <Object?>[];
}

class IssueActionIdle extends IssueActionState {
  const IssueActionIdle({this.failure});

  final Failure? failure;

  @override
  List<Object?> get props => <Object?>[failure];
}

class IssueActionBusy extends IssueActionState {
  const IssueActionBusy();
}

enum IssueOutcome { retried, discarded }

class IssueActionDone extends IssueActionState {
  const IssueActionDone(this.outcome);

  final IssueOutcome outcome;

  @override
  List<Object?> get props => <Object?>[outcome];
}

/// "Try again" and "Set aside" for one item.
class IssueActionCubit extends Cubit<IssueActionState> {
  IssueActionCubit({
    required this.retryUsecase,
    required this.discardUsecase,
    required this.issueId,
    required this.memberId,
  }) : super(const IssueActionIdle());

  final RetrySyncIssueUsecase retryUsecase;
  final DiscardSyncIssueUsecase discardUsecase;
  final String issueId;
  final String memberId;

  Future<void> retry() async {
    emit(const IssueActionBusy());
    final Either<Failure, Unit> result = await retryUsecase(params: issueId);
    if (isClosed) {
      return;
    }
    emit(
      result.fold(
        (Failure f) => IssueActionIdle(failure: f),
        (_) => const IssueActionDone(IssueOutcome.retried),
      ),
    );
  }

  Future<void> discard(String reason) async {
    emit(const IssueActionBusy());
    final Either<Failure, Unit> result = await discardUsecase(
      params: DiscardIssueRequest(
        memberId: memberId,
        params: DiscardIssueParams(issueId: issueId, reason: reason),
      ),
    );
    if (isClosed) {
      return;
    }
    emit(
      result.fold(
        (Failure f) => IssueActionIdle(failure: f),
        (_) => const IssueActionDone(IssueOutcome.discarded),
      ),
    );
  }
}
