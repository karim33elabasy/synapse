import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/sync_issues_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/core/sync/data/sync_issues_store.dart';
import 'package:synapse/core/sync/domain/repo/sync_repo.dart';
import 'package:synapse/core/sync/domain/sync_status_entity.dart';

class SyncRepoImpl with RepoExecutor implements SyncRepo {
  const SyncRepoImpl({required this.db});

  final AppDatabase db;

  @override
  Stream<Either<Failure, SyncStatusEntity>> watchStatus() {
    return executeStream<SyncStatusEntity>(_combined);
  }

  /// Joins the three live inputs (connection, queue length, open issues) into one status.
  Stream<SyncStatusEntity> _combined() {
    late StreamController<SyncStatusEntity> out;
    final List<StreamSubscription<Object?>> subs = <StreamSubscription<Object?>>[];
    ConnectionStatus connection = const ConnectionStatus();
    int queued = 0;
    int issues = 0;
    DateTime? lastContact;

    void emit() {
      if (out.isClosed) {
        return;
      }
      out.add(
        SyncStatusEntity.resolve(
          connected: connection.connected,
          queued: queued,
          openIssues: issues,
          lastContactAt: lastContact,
          firstDownload: connection.connected && !connection.hasSynced,
        ),
      );
    }

    out = StreamController<SyncStatusEntity>(
      onListen: () {
        subs
          ..add(
            db.watchConnection().listen((ConnectionStatus s) {
              connection = s;
              lastContact = s.lastSyncedAt ?? lastContact;
              emit();
            }, onError: out.addError),
          )
          ..add(
            db.watchPendingUploads().listen((int n) {
              queued = n;
              emit();
            }, onError: out.addError),
          )
          ..add(
            db
                .watch(
                  'SELECT COUNT(*) AS n FROM ${Tables.syncIssues} '
                  "WHERE ${SyncIssuesCols.status} = '${SyncIssuesStore.statusOpen}'",
                )
                .listen((List<DbRow> rows) {
                  issues = (rows.first['n'] as int?) ?? 0;
                  emit();
                }, onError: out.addError),
          );
      },
      onCancel: () async {
        for (final StreamSubscription<Object?> s in subs) {
          await s.cancel();
        }
      },
    );
    return out.stream.distinct();
  }
}
