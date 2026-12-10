import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:powersync/powersync.dart' show CrudEntry, UpdateType;
import 'package:synapse/core/auth/data/member_model.dart';
import 'package:synapse/core/auth/data/session_datasource.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/sync/data/issue_replayer.dart';
import 'package:synapse/core/sync/data/sync_issues_store.dart';
import 'package:synapse/core/sync/data/sync_repo_impl.dart';
import 'package:synapse/core/sync/data/upload_classifier.dart';
import 'package:synapse/core/sync/domain/entities/sync_issue_entity.dart';
import 'package:synapse/core/sync/domain/entities/sync_status_entity.dart';
import 'package:synapse/core/sync/domain/params/discard_issue_params.dart';

import '../../helpers/test_database.dart';

SyncRepoImpl _repo(TestDatabase t, {IssueReplayerRef? replayer}) => SyncRepoImpl(
  db: t.db,
  sessions: LocalSessionDatasource(db: t.db, clock: t.clock),
  replayer: replayer ?? IssueReplayerRef(),
  clock: t.clock,
);

MemberModel _member(String id, String name, Set<Permission> permissions) => MemberModel(
  id: id,
  displayName: name,
  signInName: name.toLowerCase(),
  roleKey: RoleKey.owner,
  isActive: true,
  hasPin: false,
  mustChangePassword: false,
  permissions: permissions,
  pinHash: null,
);

class _Replayer implements IssueReplayer {
  _Replayer(this.result);

  UploadDecision? result;
  int calls = 0;

  @override
  Future<UploadDecision?> replay(List<CrudEntry> entries, {required int attempts}) async {
    calls++;
    return result;
  }
}

CrudEntry _newPatient() => CrudEntry(1, UpdateType.put, 'contacts', 'p1', 1, <String, Object?>{
  'code': 'MN-A-1',
  'full_name': 'Hala Samir',
}, metadata: '{"m":"m1","t":"2026-11-12T09:00:00.000Z"}');

Future<void> _park(TestDatabase t, {String reason = 'member_session_ended'}) =>
    SyncIssuesStore(db: t.db).park(
      entries: <CrudEntry>[_newPatient()],
      reasonCode: reason,
      serverCode: null,
      memberId: 'm1',
      attempts: 0,
    );

Future<List<DbRow>> _openIssues(TestDatabase t) =>
    t.db.getAll("SELECT * FROM sync_issues WHERE status = 'open'");

Failure _left<T>(Either<Failure, T> e) => e.fold((Failure f) => f, (_) => fail('expected Left'));

Future<void> _settle() => Future<void>.delayed(const Duration(milliseconds: 250));

/// The status the top bar shows, from the real local database (specs/002 US5).
void main() {
  test('never connected, nothing waiting, nothing refused: offline', () async {
    final TestDatabase t = await TestDatabase.open();
    addTearDown(t.dispose);
    final List<SyncStatusEntity> seen = <SyncStatusEntity>[];
    final StreamSubscription<Either<Failure, SyncStatusEntity>> sub = _repo(t)
        .watchStatus()
        .listen((Either<Failure, SyncStatusEntity> e) => e.fold((_) {}, seen.add));
    addTearDown(sub.cancel);
    await _settle();
    expect(seen.last.state, SyncState.offline);
    expect(seen.last.waitingCount, 0);
  });

  test('a change made here counts as waiting; a parked change makes it needs attention', () async {
    final TestDatabase t = await TestDatabase.open();
    addTearDown(t.dispose);
    final List<SyncStatusEntity> seen = <SyncStatusEntity>[];
    final StreamSubscription<Either<Failure, SyncStatusEntity>> sub = _repo(t)
        .watchStatus()
        .listen((Either<Failure, SyncStatusEntity> e) => e.fold((_) {}, seen.add));
    addTearDown(sub.cancel);
    await _settle();

    await t.db.writeTransaction((DbTransaction tx) async {
      await tx.executeLocal(
        'INSERT INTO contacts (id, full_name, code, _metadata) VALUES (?, ?, ?, ?)',
        <Object?>['p1', 'Queued Patient', 'MN-A-1', '{"m":"m1","t":"2026-11-12T09:00:00.000Z"}'],
      );
    });
    await _settle();
    expect(seen.last.waitingCount, 1, reason: 'one local change in the queue');
    expect(seen.last.state, SyncState.offline, reason: 'not connected: offline outranks waiting');

    await t.db.writeTransaction((DbTransaction tx) async {
      await tx.executeLocal(
        "INSERT INTO sync_issues (id, kind, reason_code, member_id, status, attempts) VALUES ('i1', 'contact_new', 'refused_by_server', 'm1', 'open', 0)",
      );
    });
    await _settle();
    expect(seen.last.state, SyncState.needsAttention);
    expect(seen.last.issueCount, 1);

    await t.db.writeTransaction((DbTransaction tx) async {
      await tx.executeLocal("UPDATE sync_issues SET status = 'resolved'");
    });
    await _settle();
    expect(seen.last.issueCount, 0, reason: 'a resolved item no longer needs attention');
    expect(seen.last.state, SyncState.offline);
  });

  group('"Needs attention" items', () {
    late TestDatabase t;
    setUp(() async {
      t = await TestDatabase.open();
      final LocalSessionDatasource sessions = LocalSessionDatasource(db: t.db, clock: t.clock);
      await sessions.recordSignIn(_member('owner', 'Sara', <Permission>{Permission.syncDiscard}));
      await sessions.recordSignIn(_member('mona', 'Mona', <Permission>{Permission.patientsView}));
    });
    tearDown(() => t.dispose());

    test('they are listed with who made the change and what it was about', () async {
      await _park(t);
      final Either<Failure, List<SyncIssueEntity>> first = await _repo(t).watchIssues().first;
      final SyncIssueEntity item = first.getOrElse(() => <SyncIssueEntity>[]).single;
      expect(item.isNewPatient, isTrue);
      expect(item.reasonCode, 'member_session_ended');
      expect(item.patientCode, 'MN-A-1');
      expect(item.madeAt, DateTime.utc(2026, 11, 12, 9));
    });

    test('try again: accepted by the clinic resolves it as sent', () async {
      await _park(t);
      final _Replayer sender = _Replayer(null);
      final IssueReplayerRef ref = IssueReplayerRef()..current = sender;
      final id = (await _openIssues(t)).single['id']! as String;
      expect((await _repo(t, replayer: ref).retryIssue(issueId: id)).isRight(), isTrue);
      expect(sender.calls, 1);
      expect(await _openIssues(t), isEmpty);
      final DbRow row = (await t.db.getAll('SELECT * FROM sync_issues')).single;
      expect(row['resolution'], 'sent');
    });

    test('try again: refused again keeps it open with the new reason', () async {
      await _park(t);
      final IssueReplayerRef ref = IssueReplayerRef()
        ..current = _Replayer(const UploadDecision.park('refused_by_server', serverCode: '42501'));
      final id = (await _openIssues(t)).single['id']! as String;
      final Failure f = _left(await _repo(t, replayer: ref).retryIssue(issueId: id));
      expect(f, isA<ChangeStillRefusedFailure>());
      final DbRow row = (await _openIssues(t)).single;
      expect(row['reason_code'], 'refused_by_server');
      expect(row['server_code'], '42501');
      expect(row['attempts'], 1);
    });

    test('try again with no connection says it needs the internet and keeps it', () async {
      await _park(t);
      final IssueReplayerRef ref = IssueReplayerRef()
        ..current = _Replayer(const UploadDecision.retry());
      final id = (await _openIssues(t)).single['id']! as String;
      expect(
        _left(await _repo(t, replayer: ref).retryIssue(issueId: id)),
        isA<NeedsInternetFailure>(),
      );
      expect(await _openIssues(t), hasLength(1));
      // Sync not started at all: the same answer.
      expect(_left(await _repo(t).retryIssue(issueId: id)), isA<NeedsInternetFailure>());
    });

    test('after signing in again, changes set aside for a missing sign-in are sent', () async {
      await _park(t, reason: SyncReasons.memberSessionMissing);
      final IssueReplayerRef ref = IssueReplayerRef()..current = _Replayer(null);
      expect(await _repo(t, replayer: ref).resendAfterSignIn('m1'), 1);
      expect(await _openIssues(t), isEmpty);
      // Another member's sign-in sends nothing of m1's, and a server refusal is left alone.
      await _park(t, reason: SyncReasons.refusedByServer);
      expect(await _repo(t, replayer: ref).resendAfterSignIn('m1'), 0);
      expect(await _repo(t, replayer: ref).resendAfterSignIn('m2'), 0);
      expect(await _openIssues(t), hasLength(1));
    });

    test('discard needs sync.discard, and a reason', () async {
      await _park(t);
      final id = (await _openIssues(t)).single['id']! as String;
      final SyncRepoImpl repo = _repo(t);
      expect(
        _left(
          await repo.discardIssue(
            request: DiscardIssueRequest(
              memberId: 'mona',
              params: DiscardIssueParams(issueId: id, reason: 'duplicate'),
            ),
          ),
        ),
        isA<NotAllowedFailure>(),
      );
      expect(
        _left(
          await repo.discardIssue(
            request: DiscardIssueRequest(
              memberId: 'owner',
              params: DiscardIssueParams(issueId: id, reason: '   '),
            ),
          ),
        ),
        isA<ValidationFailure>(),
      );
      expect(await _openIssues(t), hasLength(1), reason: 'nothing changed');
    });

    test('discard resolves it with who, when and why, and writes an audit row', () async {
      await _park(t);
      final id = (await _openIssues(t)).single['id']! as String;
      final result = await _repo(t).discardIssue(
        request: DiscardIssueRequest(
          memberId: 'owner',
          params: DiscardIssueParams(issueId: id, reason: 'Entered twice by mistake'),
        ),
      );
      expect(result.isRight(), isTrue);
      expect(await _openIssues(t), isEmpty);
      final DbRow row = (await t.db.getAll('SELECT * FROM sync_issues')).single;
      expect(row['resolution'], 'discarded');
      expect(row['resolved_by'], 'owner');
      expect(row['reason'], 'Entered twice by mistake');
      expect(row['resolved_at'], isNotNull);

      final List<DbRow> queue = await t.db.getAll(
        "SELECT data FROM ps_crud WHERE data LIKE '%audit_log%'",
      );
      expect(queue, hasLength(1), reason: 'the audit row is queued to reach the server');
      final String queued = queue.single['data']! as String;
      expect(queued, contains('sync_change_discarded'));
      expect(queued, contains('Entered twice by mistake'));
      expect(
        queued,
        isNot(contains('Hala')),
        reason: 'the patient name stays out of the audit log',
      );
    });
  });
}
