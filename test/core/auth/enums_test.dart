import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';

void main() {
  test('RoleKey reads known values and falls back to receptionist', () {
    expect(RoleKey.fromValue('owner'), RoleKey.owner);
    expect(RoleKey.fromValue('receptionist'), RoleKey.receptionist);
    // Every preset reads as itself (review D item 21: they used to read as receptionist).
    expect(RoleKey.fromValue('doctor'), RoleKey.doctor);
    expect(RoleKey.fromValue('room_assistant'), RoleKey.roomAssistant);
    expect(RoleKey.fromValue('branch_manager'), RoleKey.branchManager);
    expect(RoleKey.fromValue('accountant'), RoleKey.accountant);
    expect(RoleKey.fromValue('cashier'), RoleKey.cashier);
    expect(RoleKey.fromValue('a_key_from_a_newer_server'), RoleKey.receptionist);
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
