import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/sync/domain/entities/sync_status_entity.dart';

SyncState _state({required bool connected, required int queued, required int issues}) =>
    SyncStatusEntity.resolve(connected: connected, queued: queued, openIssues: issues).state;

/// The priority order of specs/002 data-model.md "Sync status":
/// needsAttention > offline > waiting > upToDate.
void main() {
  group('the four states', () {
    test('online, nothing waiting, no issues: up to date', () {
      expect(_state(connected: true, queued: 0, issues: 0), SyncState.upToDate);
    });
    test('online with changes queued: waiting', () {
      expect(_state(connected: true, queued: 3, issues: 0), SyncState.waiting);
    });
    test('not connected: offline, with or without a queue', () {
      expect(_state(connected: false, queued: 0, issues: 0), SyncState.offline);
      expect(_state(connected: false, queued: 5, issues: 0), SyncState.offline);
    });
    test('an open issue: needs attention', () {
      expect(_state(connected: true, queued: 0, issues: 1), SyncState.needsAttention);
    });
  });

  group('priority', () {
    test('needs attention beats offline and waiting', () {
      expect(_state(connected: false, queued: 4, issues: 2), SyncState.needsAttention);
      expect(_state(connected: true, queued: 4, issues: 1), SyncState.needsAttention);
    });
    test('offline beats waiting', () {
      expect(_state(connected: false, queued: 9, issues: 0), SyncState.offline);
    });
  });

  test('the counts and the last contact travel with the state', () {
    final DateTime at = DateTime.utc(2026, 11, 12, 9);
    final SyncStatusEntity s = SyncStatusEntity.resolve(
      connected: true,
      queued: 3,
      openIssues: 0,
      lastContactAt: at,
    );
    expect(s.waitingCount, 3);
    expect(s.issueCount, 0);
    expect(s.lastContactAt, at);
  });
}
