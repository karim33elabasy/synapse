import 'dart:async';
import 'dart:convert';

import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/data/session_datasource.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/audit_log_cols.dart';
import 'package:synapse/core/db/cols/sync_issues_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/core/sync/data/issue_replayer.dart';
import 'package:synapse/core/sync/data/sync_issue_mapper.dart';
import 'package:synapse/core/sync/data/sync_issues_store.dart';
import 'package:synapse/core/sync/data/upload_classifier.dart';
import 'package:synapse/core/sync/domain/entities/sync_issue_entity.dart';
import 'package:synapse/core/sync/domain/entities/sync_status_entity.dart';
import 'package:synapse/core/sync/domain/params/discard_issue_params.dart';
import 'package:synapse/core/sync/domain/repo/sync_repo.dart';
import 'package:synapse/core/utils/clock_service.dart';

class SyncRepoImpl with RepoExecutor implements SyncRepo {
  const SyncRepoImpl({
    required this.db,
    required this.sessions,
    required this.replayer,
    required this.clock,
  });

  final AppDatabase db;
  final MainSessionDatasource sessions;
  final IssueReplayerRef replayer;
  final ClockService clock;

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

  @override
  Stream<Either<Failure, List<SyncIssueEntity>>> watchIssues({bool openOnly = true}) {
    return executeStream<List<SyncIssueEntity>>(() {
      return SyncIssuesStore(db: db)
          .watch(openOnly: openOnly)
          .map((List<DbRow> rows) => rows.map(_issue).toList());
    });
  }

  static SyncIssueEntity _issue(DbRow r) => SyncIssueMapper.map(r);

  @override
  Future<Either<Failure, Unit>> retryIssue({required String issueId}) {
    return execute<Unit>(() async {
      final SyncIssuesStore store = SyncIssuesStore(db: db);
      final DbRow? row = await store.read(issueId);
      if (row == null || row['status'] != SyncIssuesStore.statusOpen) {
        throw const NotFoundException();
      }
      final IssueReplayer? sender = replayer.current;
      if (sender == null) {
        throw const NeedsInternetFailure();
      }
      final int attempts = ((row['attempts'] as int?) ?? 0) + 1;
      final UploadDecision? decision = await sender.replay(
        SyncIssuesStore.entriesOf(row),
        attempts: attempts,
      );
      if (decision == null) {
        await store.markSent(issueId, at: clock.now().toUtc().toIso8601String());
        return unit;
      }
      if (decision.action == UploadAction.retry) {
        throw const NeedsInternetFailure();
      }
      await store.recordRefusedAgain(
        issueId,
        reasonCode: decision.reasonCode!,
        serverCode: decision.serverCode,
        attempts: attempts,
      );
      throw const ChangeStillRefusedFailure();
    });
  }

  /// After [memberId] signed in again: sends, oldest first, the changes of theirs that were set
  /// aside only because they had no working sign-in on this PC. The clinic applies each value by
  /// the time it was made, so a late change never overwrites a newer one. Stops at the first one
  /// that needs the internet; a change the clinic refuses stays in "Needs attention" with its
  /// new reason. Returns how many were sent.
  Future<int> resendAfterSignIn(String memberId) async {
    final IssueReplayer? sender = replayer.current;
    if (sender == null) {
      return 0;
    }
    final SyncIssuesStore store = SyncIssuesStore(db: db);
    int sent = 0;
    for (final DbRow row in await store.openForMemberSession(memberId)) {
      final String id = row['id']! as String;
      final int attempts = ((row['attempts'] as int?) ?? 0) + 1;
      final UploadDecision? decision = await sender.replay(
        SyncIssuesStore.entriesOf(row),
        attempts: attempts,
      );
      if (decision == null) {
        await store.markSent(id, at: clock.now().toUtc().toIso8601String());
        sent++;
      } else if (decision.action == UploadAction.retry) {
        break;
      } else {
        await store.recordRefusedAgain(
          id,
          reasonCode: decision.reasonCode!,
          serverCode: decision.serverCode,
          attempts: attempts,
        );
      }
    }
    return sent;
  }

  @override
  Future<Either<Failure, Unit>> dismissIssues({required DismissIssuesRequest request}) {
    return execute<Unit>(() async {
      final SessionRow? member = await sessions.read(request.memberId);
      if (member == null || !member.toCurrent().can(Permission.syncDiscard)) {
        throw const NotAllowedFailure();
      }
      if (request.issueIds.isEmpty) {
        return unit;
      }
      final String at = clock.now().toUtc().toIso8601String();
      await SyncIssuesStore(db: db).dismiss(request.issueIds, memberId: request.memberId, at: at);
      // One audit line for the whole clearing: how many and which kind, never a name or a value.
      await db.writeTransaction((DbTransaction tx) async {
        await tx.insert(Tables.auditLog, <String, Object?>{
          AuditLogCols.actorMemberId: request.memberId,
          AuditLogCols.entity: 'sync_issues',
          AuditLogCols.action: 'sync_notices_dismissed',
          AuditLogCols.reason: 'dismissed',
          AuditLogCols.diff: jsonEncode(<String, Object?>{'count': request.issueIds.length}),
          AuditLogCols.at: at,
        });
      });
      return unit;
    });
  }

  @override
  Future<Either<Failure, Unit>> discardIssue({required DiscardIssueRequest request}) {
    return execute<Unit>(() async {
      final SessionRow? member = await sessions.read(request.memberId);
      if (member == null || !member.toCurrent().can(Permission.syncDiscard)) {
        throw const NotAllowedFailure();
      }
      final String reason = request.params.reason.trim();
      if (reason.isEmpty) {
        throw const ValidationFailure(
          field: 'reason',
          messageKey: 'sync.validation.reason_required',
        );
      }
      final SyncIssuesStore store = SyncIssuesStore(db: db);
      final DbRow? row = await store.read(request.params.issueId);
      if (row == null || row['status'] != SyncIssuesStore.statusOpen) {
        throw const NotFoundException();
      }
      final String at = clock.now().toUtc().toIso8601String();
      await db.writeTransaction((DbTransaction tx) async {
        // Names of patients stay out of the audit trail: only what kind of change it was.
        await tx.insert(Tables.auditLog, <String, Object?>{
          AuditLogCols.actorMemberId: request.memberId,
          AuditLogCols.entity: 'sync_issues',
          AuditLogCols.action: 'sync_change_discarded',
          AuditLogCols.reason: reason,
          AuditLogCols.diff: jsonEncode(<String, Object?>{
            'issue': request.params.issueId,
            'kind': row['kind'],
            'reason_code': row['reason_code'],
            'made_by': row['member_id'],
          }),
          AuditLogCols.at: at,
        });
        await tx.executeLocal(
          'UPDATE ${Tables.syncIssues} SET ${SyncIssuesCols.status} = ?, '
          '${SyncIssuesCols.resolution} = ?, ${SyncIssuesCols.resolvedBy} = ?, '
          '${SyncIssuesCols.resolvedAt} = ?, ${SyncIssuesCols.reason} = ? WHERE id = ?',
          <Object?>[
            SyncIssuesStore.statusResolved,
            SyncIssuesStore.resolutionDiscarded,
            request.memberId,
            at,
            reason,
            request.params.issueId,
          ],
        );
      });
      return unit;
    });
  }
}
