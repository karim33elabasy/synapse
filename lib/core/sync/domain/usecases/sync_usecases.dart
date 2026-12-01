import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/sync/domain/entities/sync_issue_entity.dart';
import 'package:synapse/core/sync/domain/entities/sync_status_entity.dart';
import 'package:synapse/core/sync/domain/params/discard_issue_params.dart';
import 'package:synapse/core/sync/domain/repo/sync_repo.dart';
import 'package:synapse/core/usecases/main_usecase.dart';

class WatchSyncStatusUsecase extends StreamUsecase<SyncStatusEntity, NoParams> {
  const WatchSyncStatusUsecase({required this.repo});

  final SyncRepo repo;

  @override
  Stream<Either<Failure, SyncStatusEntity>> call({required NoParams params}) => repo.watchStatus();
}

class WatchSyncIssuesUsecase extends StreamUsecase<List<SyncIssueEntity>, NoParams> {
  const WatchSyncIssuesUsecase({required this.repo});

  final SyncRepo repo;

  @override
  Stream<Either<Failure, List<SyncIssueEntity>>> call({required NoParams params}) =>
      repo.watchIssues();
}

class RetrySyncIssueUsecase extends MainUsecase<Unit, String> {
  const RetrySyncIssueUsecase({required this.repo});

  final SyncRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required String params}) => repo.retryIssue(issueId: params);
}

class DiscardSyncIssueUsecase extends MainUsecase<Unit, DiscardIssueRequest> {
  const DiscardSyncIssueUsecase({required this.repo});

  final SyncRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required DiscardIssueRequest params}) =>
      repo.discardIssue(request: params);
}

class DismissSyncIssuesUsecase extends MainUsecase<Unit, DismissIssuesRequest> {
  const DismissSyncIssuesUsecase({required this.repo});

  final SyncRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required DismissIssuesRequest params}) =>
      repo.dismissIssues(request: params);
}
