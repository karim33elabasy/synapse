import 'package:dartz/dartz.dart' show Either, Right;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/approvals/domain/entities/approval_policy.dart';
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
import 'package:synapse/features/roles/presentation/role_editor_screen.dart';

import '../../helpers/pump_app.dart';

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

/// Roles editor flow (T033): turn on a sensitive key, see its dependency added, confirm the summary.
void main() {
  testWidgets('refund adds collect, the summary lists it, save sends both', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final _Repo repo = _Repo();
    final RoleEditorCubit cubit = RoleEditorCubit(
      original: const Role(
        id: 'r1',
        name: 'Front desk',
        permissions: <String>{'patients.view'},
        limits: RoleLimits(),
      ),
      save: SaveRoleUsecase(
        repo: repo,
        member: () => const CurrentMember(
          memberId: 'm',
          displayName: 'o',
          roleKey: RoleKey.owner,
          permissions: <Permission>{Permission.staffManage, Permission.rolesEdit},
        ),
      ),
    );
    addTearDown(cubit.close);
    final GoRouter router = GoRouter(
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (_, _) => Material(
            child: BlocProvider<RoleEditorCubit>.value(
              value: cubit,
              child: const RoleEditorScreen(branches: <Never>[], mode: DiscountLimitMode.percent),
            ),
          ),
        ),
      ],
    );
    await pumpApp(tester, router: router);

    await tester.tap(find.byKey(const ValueKey<String>('group_billing')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey<String>('perm_billing.refund')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('perm_billing.refund')));
    await tester.pumpAndSettle();
    expect(cubit.state.permissions, containsAll(<String>['billing.refund', 'billing.collect']));

    await tester.tap(find.byKey(const ValueKey<String>('role_save')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('summary_sensitive')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('summary_confirm')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(repo.saved?.permissions, containsAll(<String>['billing.refund', 'billing.collect']));
  });
}
