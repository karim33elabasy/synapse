import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/sync/data/sync_repo_impl.dart';
import 'package:synapse/core/sync/domain/sync_status_entity.dart';

import '../../helpers/test_database.dart';

Future<void> _settle() => Future<void>.delayed(const Duration(milliseconds: 250));

/// The status the top bar shows, from the real local database (specs/002 US5).
void main() {
  test('never connected, nothing waiting, nothing refused: offline', () async {
    final TestDatabase t = await TestDatabase.open();
    addTearDown(t.dispose);
    final List<SyncStatusEntity> seen = <SyncStatusEntity>[];
    final StreamSubscription<Either<Failure, SyncStatusEntity>> sub = SyncRepoImpl(
      db: t.db,
    ).watchStatus().listen((Either<Failure, SyncStatusEntity> e) => e.fold((_) {}, seen.add));
    addTearDown(sub.cancel);
    await _settle();
    expect(seen.last.state, SyncState.offline);
    expect(seen.last.waitingCount, 0);
  });

  test('a change made here counts as waiting; a parked change makes it needs attention', () async {
    final TestDatabase t = await TestDatabase.open();
    addTearDown(t.dispose);
    final List<SyncStatusEntity> seen = <SyncStatusEntity>[];
    final StreamSubscription<Either<Failure, SyncStatusEntity>> sub = SyncRepoImpl(
      db: t.db,
    ).watchStatus().listen((Either<Failure, SyncStatusEntity> e) => e.fold((_) {}, seen.add));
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
}
