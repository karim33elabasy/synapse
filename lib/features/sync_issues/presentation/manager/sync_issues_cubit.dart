import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/sync/domain/entities/sync_issue_entity.dart';
import 'package:synapse/core/sync/domain/params/discard_issue_params.dart';
import 'package:synapse/core/sync/domain/usecases/sync_usecases.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';

/// The changes the clinic did not accept, live; and clearing their notices from the list.
class SyncIssuesCubit extends StreamCubit<List<SyncIssueEntity>> {
  SyncIssuesCubit({required this.watchSyncIssuesUsecase, this.dismissUsecase, this.memberId = ''});

  final WatchSyncIssuesUsecase watchSyncIssuesUsecase;

  /// Clears notices; null where nobody may (and in tests that only read).
  final DismissSyncIssuesUsecase? dismissUsecase;

  /// The member working now (recorded in the audit log).
  final String memberId;

  void watch() => listenTo(watchSyncIssuesUsecase(params: const NoParams()));

  /// Clears the notices [ids] from the list (this PC only). Null when it worked, else why not.
  Future<Failure?> dismiss(List<String> ids) async {
    final DismissSyncIssuesUsecase? use = dismissUsecase;
    if (use == null) {
      return const NotAllowedFailure();
    }
    final Either<Failure, Unit> r = await use(
      params: DismissIssuesRequest(memberId: memberId, issueIds: ids),
    );
    return r.fold((Failure f) => f, (_) => null);
  }
}
