import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/data/session_identity.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/device_registration_entity.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/power_sync_app_database.dart';
import 'package:synapse/core/db/schema.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/utils/numbering_service.dart';

import '../../helpers/fake_clock.dart';
import '../../helpers/test_database.dart';

CurrentMember _member(String id) => CurrentMember(
  memberId: id,
  displayName: id,
  roleKey: RoleKey.receptionist,
  permissions: const <Permission>{Permission.patientsCreate},
);

SessionIdentity _identity() => SessionIdentity()
  ..setRegistration(
    DeviceRegistrationEntity(
      orgId: 'org-1',
      branchId: 'branch-1',
      branchCode: 'MN',
      deviceId: 'device-1',
      deviceCode: 'B',
      deviceName: 'Reception 2',
      registeredAt: DateTime.utc(2026, 11, 12),
    ),
  );

Future<List<Map<String, Object?>>> _queue(AppDatabase db) async {
  final List<DbRow> rows = await db.getAll('SELECT data FROM ps_crud ORDER BY id');
  return rows.map((DbRow r) => jsonDecode(r['data']! as String) as Map<String, Object?>).toList();
}

void main() {
  late TestDatabase base;
  late SessionIdentity identity;
  late AppDatabase db;
  final FakeClockService clock = FakeClockService(DateTime.utc(2026, 11, 12, 9));

  setUp(() async {
    base = await TestDatabase.open();
    identity = _identity();
    db = await PowerSyncAppDatabase.open(
      path: '${base.dir.path}/meta.db',
      schema: appSchema,
      identity: identity,
      clock: clock,
    );
  });

  tearDown(() async {
    await db.close();
    await base.dispose();
  });

  test('every upload entry names the member who wrote it and the device time', () async {
    identity.setMember(_member('mona'));
    await db.writeTransaction((DbTransaction tx) async {
      await tx.insert(Tables.contacts, <String, Object?>{'id': 'c1', 'full_name': 'Test One'});
    });
    clock.current = clock.current.add(const Duration(minutes: 5));
    identity.setMember(_member('hala'));
    await db.writeTransaction((DbTransaction tx) async {
      await tx.update(Tables.contacts, 'c1', <String, Object?>{'area': 'Maadi'});
      await tx.insertEvent(contactId: 'c1', typeKey: 'contact_updated');
    });

    final List<Map<String, Object?>> q = await _queue(db);
    expect(q, hasLength(3));
    expect(
      (q[0]['metadata'] as String?) == null ? null : jsonDecode(q[0]['metadata']! as String),
      <String, Object?>{'m': 'mona', 't': '2026-11-12T09:00:00.000Z'},
    );
    for (final int i in <int>[1, 2]) {
      expect(jsonDecode(q[i]['metadata']! as String), <String, Object?>{
        'm': 'hala',
        't': '2026-11-12T09:05:00.000Z',
      });
    }
  });

  test('local-only tables get no metadata and no upload entry', () async {
    identity.setMember(_member('mona'));
    await db.writeTransaction((DbTransaction tx) async {
      await tx.executeLocal(
        'INSERT INTO ${Tables.deviceSettings} (id, value) VALUES (?, ?)',
        <Object?>['k', 'v'],
      );
    });
    expect(await _queue(db), isEmpty);
  });

  test('numbering uses the PC real branch and device codes', () async {
    identity.setMember(_member('mona'));
    final NumberingService n = NumberingService(db: db, identity: identity);
    final String first = await db.writeTransaction(n.nextPatientCode);
    final String second = await db.writeTransaction(n.nextPatientCode);
    expect(first, 'MN-B-000001');
    expect(second, 'MN-B-000002');
    final DbRow? counter = await db.getOptional(
      'SELECT value FROM ${Tables.localCounters} WHERE id = ?',
      <Object?>['contact:MN-B'],
    );
    expect(counter?['value'], 2);
  });
}
