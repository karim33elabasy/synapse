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

enum IssueOutcome { retried, discarded, dismissed }

class IssueActionDone extends IssueActionState {
  const IssueActionDone(this.outcome);

  final IssueOutcome outcome;

  @override
  List<Object?> get props => <Object?>[outcome];
}

/// "Try again", "Dismiss" and "Set aside" for one item or one group of items.
class IssueActionCubit extends Cubit<IssueActionState> {
  IssueActionCubit({
    required this.retryUsecase,
    required this.discardUsecase,
    required this.issueIds,
    required this.memberId,
    this.dismissUsecase,
  }) : super(const IssueActionIdle());

  final RetrySyncIssueUsecase retryUsecase;
  final DiscardSyncIssueUsecase discardUsecase;
  final DismissSyncIssuesUsecase? dismissUsecase;

  /// The items this sheet is about (one for a single item, several for a group).
  final List<String> issueIds;
  final String memberId;

  /// Sends each change again, one by one. Done when the clinic accepts all of them; when some are
  /// refused again the ones that were accepted leave the list and the rest stay, with the failure.
  Future<void> retry() async {
    emit(const IssueActionBusy());
    Failure? failure;
    for (final String id in issueIds) {
      final Either<Failure, Unit> result = await retryUsecase(params: id);
      if (isClosed) {
        return;
      }
      final Failure? f = result.fold((Failure f) => f, (_) => null);
      if (f != null) {
        failure = f;
        if (f is NeedsInternetFailure) {
          break;
        }
      }
    }
    emit(
      failure == null
          ? const IssueActionDone(IssueOutcome.retried)
          : IssueActionIdle(failure: failure),
    );
  }

  /// Clears the notices from the list (this PC only).
  Future<void> dismiss() async {
    final DismissSyncIssuesUsecase? use = dismissUsecase;
    if (use == null) {
      emit(const IssueActionIdle(failure: NotAllowedFailure()));
      return;
    }
    emit(const IssueActionBusy());
    final Either<Failure, Unit> result = await use(
      params: DismissIssuesRequest(memberId: memberId, issueIds: issueIds),
    );
    if (isClosed) {
      return;
    }
    emit(
      result.fold(
        (Failure f) => IssueActionIdle(failure: f),
        (_) => const IssueActionDone(IssueOutcome.dismissed),
      ),
    );
  }

  Future<void> discard(String reason) async {
    emit(const IssueActionBusy());
    Failure? failure;
    for (final String id in issueIds) {
      final Either<Failure, Unit> result = await discardUsecase(
        params: DiscardIssueRequest(
          memberId: memberId,
          params: DiscardIssueParams(issueId: id, reason: reason),
        ),
      );
      if (isClosed) {
        return;
      }
      failure = result.fold((Failure f) => f, (_) => null);
      if (failure != null) {
        break;
      }
    }
    emit(
      failure == null
          ? const IssueActionDone(IssueOutcome.discarded)
          : IssueActionIdle(failure: failure),
    );
  }
}
