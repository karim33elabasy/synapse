import 'package:synapse/core/sync/domain/entities/sync_issue_entity.dart';
import 'package:synapse/core/sync/domain/usecases/sync_usecases.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';

/// The changes the clinic did not accept, live.
class SyncIssuesCubit extends StreamCubit<List<SyncIssueEntity>> {
  SyncIssuesCubit({required this.watchSyncIssuesUsecase});

  final WatchSyncIssuesUsecase watchSyncIssuesUsecase;

  void watch() => listenTo(watchSyncIssuesUsecase(params: const NoParams()));
}
