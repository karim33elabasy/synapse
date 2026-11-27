import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/auth/domain/entities/role_limits.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/roles/domain/entities/role.dart';
import 'package:synapse/features/roles/domain/params/roles_params.dart';
import 'package:synapse/features/roles/domain/repo/roles_repo.dart';
import 'package:synapse/features/roles/domain/usecases/roles_usecases.dart';
import 'package:synapse/features/roles/presentation/cubit/role_editor_cubit.dart';

class _Repo implements RolesRepo {
  SaveRoleParams? saved;

  @override
  Future<Either<Failure, String>> saveRole(SaveRoleParams p) async {
    saved = p;
    return const Right<Failure, String>('id');
  }

  @override
  Stream<Either<Failure, List<Role>>> watchRoles() => const Stream.empty();
  @override
  Future<Either<Failure, String>> copyRole(CopyRoleParams p) async => const Right('x');
  @override
  Future<Either<Failure, void>> deleteRole(DeleteRoleParams p) async => const Right(null);
  @override
  Future<Either<Failure, void>> setMemberRole(SetMemberRoleParams p) async => const Right(null);
}

void main() {
  late _Repo repo;
  late RoleEditorCubit cubit;

  CurrentMember owner() => const CurrentMember(
    memberId: 'm',
    displayName: 'o',
    roleKey: RoleKey.owner,
    permissions: <Permission>{Permission.staffManage, Permission.rolesEdit},
  );

  setUp(() {
    repo = _Repo();
    cubit = RoleEditorCubit(
      original: const Role(
        id: 'r1',
        name: 'Front desk',
        isSystem: false,
        permissions: <String>{'patients.view'},
        limits: RoleLimits(),
        memberCount: 2,
      ),
      save: SaveRoleUsecase(repo: repo, member: owner),
    );
  });

  tearDown(() => cubit.close());

  test('turning on refund also turns on collect and says so', () {
    cubit.toggle('billing.refund', on: true);
    expect(cubit.state.permissions, containsAll(<String>['billing.refund', 'billing.collect']));
    expect(cubit.state.alsoOn, <String>['billing.collect']);
  });

  test('turning off collect turns off refund and void', () {
    cubit.toggle('billing.refund', on: true);
    cubit.toggle('billing.void', on: true);
    cubit.toggle('billing.collect', on: false);
    expect(cubit.state.permissions, <String>{'patients.view'});
    expect(cubit.state.alsoOff, containsAll(<String>['billing.refund', 'billing.void']));
  });

  test('summary lists sensitive keys apart', () {
    cubit.toggle('billing.refund', on: true);
    final RoleSaveSummary s = cubit.summary();
    expect(s.sensitiveAdded, <String>['billing.refund']);
    expect(s.plainAdded, <String>['billing.collect']);
    expect(s.memberCount, 2);
  });

  test('submit sends the draft', () async {
    cubit.rename(' Desk ');
    cubit.toggle('patients.create', on: true);
    await cubit.submit();
    expect(repo.saved!.id, 'r1');
    expect(repo.saved!.permissions, <String>{'patients.view', 'patients.create'});
    expect(cubit.state.saved, isTrue);
  });

  test('empty name is a problem and nothing is sent', () async {
    cubit.rename('  ');
    expect(cubit.problem, 'name');
    await cubit.submit();
    expect(repo.saved, isNull);
  });

  test('reports.growth turns on the Inbox and Automation views and says so (specs/019 R13)', () {
    cubit.toggle('reports.growth', on: true);
    expect(
      cubit.state.permissions,
      containsAll(<String>['reports.growth', 'inbox.view', 'automation.view']),
    );
    expect(cubit.state.alsoOn, containsAll(<String>['inbox.view', 'automation.view']));
  });

  test('turning off the Inbox or Automation view turns reports.growth off', () {
    cubit.toggle('reports.growth', on: true);
    cubit.toggle('automation.view', on: false);
    expect(cubit.state.permissions.contains('reports.growth'), isFalse);
    expect(cubit.state.alsoOff, contains('reports.growth'));
    cubit.toggle('reports.growth', on: true);
    cubit.toggle('inbox.view', on: false);
    expect(cubit.state.permissions.contains('reports.growth'), isFalse);
  });

  test('reports.money_ads cannot be turned on and is never sent (specs/018 R25)', () async {
    cubit.toggle('reports.money_ads', on: true);
    expect(cubit.state.permissions.contains('reports.money_ads'), isFalse);
    final RoleEditorCubit copy = RoleEditorCubit(
      original: const Role(
        id: 'r2',
        name: 'Copied owner',
        isSystem: false,
        permissions: <String>{'reports.view', 'reports.money_ads'},
        limits: RoleLimits(),
        memberCount: 0,
      ),
      save: SaveRoleUsecase(repo: repo, member: owner),
    );
    await copy.submit();
    expect(repo.saved!.permissions, <String>{'reports.view'});
    await copy.close();
  });
}
