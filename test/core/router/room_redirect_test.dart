import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/router/app_router.dart';
import 'package:synapse/core/router/app_routes.dart';

CurrentMember _m(Set<Permission> p) => CurrentMember(
  memberId: 'm1',
  displayName: 'Dr Hany',
  roleKey: RoleKey.receptionist,
  permissions: p,
  doctorId: 'd1',
);

void main() {
  final CurrentMember doctor = _m(<Permission>{Permission.roomUse});
  final CurrentMember desk = _m(<Permission>{Permission.roomUse, Permission.appointmentsManage});

  test('a room-only member is sent to /room from any other page', () {
    for (final String path in <String>['/', AppRoutes.desk, '/patients', '/settings/staff']) {
      expect(AppRouter.roomOnlyRedirect(doctor, path), AppRoutes.room, reason: path);
    }
  });

  test('a room-only doctor may open one patient file and their own panel, not the list', () {
    final CurrentMember withFiles = _m(<Permission>{Permission.roomUse, Permission.patientsView});
    expect(AppRouter.roomOnlyRedirect(withFiles, AppRoutes.patient('p1')), isNull);
    expect(AppRouter.roomOnlyRedirect(withFiles, AppRoutes.myPanel), isNull);
    expect(AppRouter.roomOnlyRedirect(withFiles, AppRoutes.patients), AppRoutes.room);
    expect(AppRouter.roomOnlyRedirect(withFiles, AppRoutes.patientsNew), AppRoutes.room);
    expect(AppRouter.roomOnlyRedirect(doctor, AppRoutes.patient('p1')), AppRoutes.room);
  });

  test('a room-only member already on /room stays', () {
    expect(AppRouter.roomOnlyRedirect(doctor, AppRoutes.room), isNull);
  });

  test('a member who can manage appointments is not redirected', () {
    expect(AppRouter.roomOnlyRedirect(desk, '/'), isNull);
  });

  test('nobody signed in is not redirected', () {
    expect(AppRouter.roomOnlyRedirect(null, '/'), isNull);
  });
}
