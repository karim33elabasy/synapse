import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/sync/domain/entities/sync_issue_entity.dart';
import 'package:synapse/core/sync/domain/entities/sync_status_entity.dart';
import 'package:synapse/core/sync/domain/params/discard_issue_params.dart';

abstract class SyncRepo {
  /// The one sync status shown in the top bar, live (needs attention > offline > waiting >
  /// up to date).
  Stream<Either<Failure, SyncStatusEntity>> watchStatus();

  /// The changes the clinic could not accept, live, oldest first.
  Stream<Either<Failure, List<SyncIssueEntity>>> watchIssues({bool openOnly = true});

  /// Sends the change again exactly as it was made. Done when the clinic accepts it.
  Future<Either<Failure, Unit>> retryIssue({required String issueId});

  /// Sets the change aside for good. Needs `sync.discard` and a reason; recorded in the audit
  /// log.
  Future<Either<Failure, Unit>> discardIssue({required DiscardIssueRequest request});

  /// Clears the notices of refused changes from the list. Needs `sync.discard`. Only the local
  /// notice goes; the clinic's data is not touched.
  Future<Either<Failure, Unit>> dismissIssues({required DismissIssuesRequest request});
}
