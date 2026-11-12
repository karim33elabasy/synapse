import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/sync/domain/sync_status_entity.dart';

abstract class SyncRepo {
  /// The one sync status shown in the top bar, live (needs attention > offline > waiting >
  /// up to date).
  Stream<Either<Failure, SyncStatusEntity>> watchStatus();
}
