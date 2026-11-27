import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/approvals/data/approvals_local.dart';
import 'package:synapse/core/approvals/domain/entities/approver.dart';
import 'package:synapse/core/db/app_database.dart';

import '../../helpers/test_database.dart';

// Review D item 9: an approver's PIN hash comes from this PC's own sign-in copy (member_sessions),
// never from the synced staff list, and a reset on the server drops it.
void main() {
  late TestDatabase t;
  late ApprovalsLocal local;

  setUp(() async {
    t = await TestDatabase.open();
    local = ApprovalsLocal(db: t.db, clock: t.clock);
    await t.db.writeTransaction((DbTransaction tx) async {
      await tx.executeLocal(
        'INSERT INTO roles (id, org_id, key, name, permissions, limits) VALUES (?, ?, ?, ?, ?, ?)',
        <Object?>['r1', 'o', 'owner', 'Owner', '{"admin.approve_requests":true}', '{}'],
      );
      for (final String id in <String>['own', 'far']) {
        await tx.executeLocal(
          'INSERT INTO members (id, org_id, role_id, display_name, sign_in_name, is_active, '
          'pin_set_at) VALUES (?, ?, ?, ?, ?, 1, ?)',
          <Object?>[id, 'o', 'r1', id, id, '2026-11-01 10:00:00Z'],
        );
      }
      await tx.executeLocal(
        'INSERT INTO member_sessions (id, member_id, display_name, pin_hash, pin_set_at) '
        'VALUES (?, ?, ?, ?, ?)',
        <Object?>['own', 'own', 'own', 'hash-own', '2026-11-01T10:00:00+00:00'],
      );
    });
  });
  tearDown(() => t.dispose());

  test('the hash is the copy of someone who signed in on this PC', () async {
    final Approver? a = await local.approver('own');
    expect(a?.pinHash, 'hash-own');
  });

  test('someone who never signed in here has no hash on this PC', () async {
    final Approver? a = await local.approver('far');
    expect(a, isNotNull);
    expect(a!.pinHash, isNull);
  });

  test('a PIN reset on the server drops the local copy', () async {
    await t.db.writeTransaction((DbTransaction tx) async {
      await tx.executeLocal('UPDATE members SET pin_set_at = NULL WHERE id = ?', <Object?>['own']);
    });
    expect((await local.approver('own'))?.pinHash, isNull);
  });
}
