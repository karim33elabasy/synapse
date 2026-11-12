import 'package:synapse/core/sync/domain/entities/sync_status_entity.dart';
import 'package:synapse/core/sync/domain/usecases/sync_usecases.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';

/// The sync status for the top bar (app-wide).
class SyncStatusCubit extends StreamCubit<SyncStatusEntity> {
  SyncStatusCubit({required this.watchSyncStatusUsecase});

  final WatchSyncStatusUsecase watchSyncStatusUsecase;

  void watch() => listenTo(watchSyncStatusUsecase(params: const NoParams()));
}
