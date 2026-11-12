import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/data/device_registration_model.dart';
import 'package:synapse/core/auth/data/session_identity.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/device_registration_entity.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/auth/temporary_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/failure/failure.dart';

import '../../helpers/test_database.dart';

final DeviceRegistrationEntity _reg = DeviceRegistrationEntity(
  orgId: 'org-1',
  branchId: 'branch-1',
  branchCode: 'MN',
  deviceId: 'device-1',
  deviceCode: 'B',
  deviceName: 'Reception 2',
  registeredAt: DateTime.utc(2026, 11, 12, 9),
);

const CurrentMember _mona = CurrentMember(
  memberId: 'member-1',
  displayName: 'Mona',
  roleKey: RoleKey.receptionist,
  permissions: <Permission>{Permission.patientsView},
);

void main() {
  test('throws NoActiveMemberException until a registration and a member are set', () {
    final SessionIdentity id = SessionIdentity();
    expect(() => id.memberId, throwsA(isA<NoActiveMemberException>()));
    expect(() => id.orgId, throwsA(isA<NoActiveMemberException>()));
    id.setRegistration(_reg);
    expect(id.orgId, 'org-1');
    expect(id.branchCode, 'MN');
    expect(id.deviceCode, 'B');
    expect(() => id.memberId, throwsA(isA<NoActiveMemberException>()));
    id.setMember(_mona);
    expect(id.memberId, 'member-1');
    id.setMember(null);
    expect(() => id.memberId, throwsA(isA<NoActiveMemberException>()));
  });

  test('the practice fallback applies only while the PC is unregistered', () {
    final SessionIdentity id = SessionIdentity(practiceFallback: const TemporaryIdentity());
    expect(id.branchCode, 'LOC');
    expect(id.memberId, const TemporaryIdentity().memberId);
    id.setRegistration(_reg);
    expect(id.branchCode, 'MN');
    expect(() => id.memberId, throwsA(isA<NoActiveMemberException>()));
  });

  test('attachDatabase loads the registration and follows changes', () async {
    final TestDatabase t = await TestDatabase.open();
    addTearDown(t.dispose);
    final SessionIdentity id = SessionIdentity();
    await id.attachDatabase(t.db);
    expect(id.registration, isNull);

    final DbRow row = DeviceRegistrationModel.fromEntity(_reg).toRow();
    await t.db.writeTransaction((DbTransaction tx) async {
      final List<String> cols = row.keys.toList();
      await tx.executeLocal(
        'INSERT INTO ${Tables.deviceRegistration} (${cols.join(', ')}) '
        'VALUES (${List<String>.filled(cols.length, '?').join(', ')})',
        cols.map((String c) => row[c]).toList(),
      );
    });
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(id.registration!.props, _reg.props);
    expect(row[CommonCols.id], 'device-1');
    await id.dispose();
  });

  test('registration model round-trips through a row', () {
    final DeviceRegistrationModel m = DeviceRegistrationModel.fromRow(
      DeviceRegistrationModel.fromEntity(_reg).toRow(),
    );
    expect(m.props, _reg.props);
  });
}
