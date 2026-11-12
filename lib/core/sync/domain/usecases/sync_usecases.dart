import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/sync/domain/repo/sync_repo.dart';
import 'package:synapse/core/sync/domain/sync_status_entity.dart';
import 'package:synapse/core/usecases/main_usecase.dart';

class WatchSyncStatusUsecase extends StreamUsecase<SyncStatusEntity, NoParams> {
  const WatchSyncStatusUsecase({required this.repo});

  final SyncRepo repo;

  @override
  Stream<Either<Failure, SyncStatusEntity>> call({required NoParams params}) => repo.watchStatus();
}
