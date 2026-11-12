import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';

void main() {
  test('RoleKey reads known values and falls back to receptionist', () {
    expect(RoleKey.fromValue('owner'), RoleKey.owner);
    expect(RoleKey.fromValue('receptionist'), RoleKey.receptionist);
    expect(RoleKey.fromValue('doctor'), RoleKey.receptionist);
    expect(RoleKey.fromValue(null), RoleKey.receptionist);
    expect(RoleKey.owner.value, 'owner');
  });

  test('Permission reads known keys and unknown keys give no permission', () {
    for (final Permission p in Permission.values) {
      expect(Permission.fromValue(p.value), p);
    }
    expect(Permission.fromValue('money.refund'), isNull);
    expect(Permission.fromValue(null), isNull);
  });

  test('CurrentMember.can reflects its permission set', () {
    const CurrentMember m = CurrentMember(
      memberId: 'm1',
      displayName: 'Mona',
      roleKey: RoleKey.receptionist,
      permissions: <Permission>{Permission.patientsView, Permission.patientsCreate},
    );
    expect(m.can(Permission.patientsCreate), isTrue);
    expect(m.can(Permission.staffManage), isFalse);
  });
}
