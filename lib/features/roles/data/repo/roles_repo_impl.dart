import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/features/roles/data/datasources/local_roles_datasource.dart';
import 'package:synapse/features/roles/data/roles_remote.dart';
import 'package:synapse/features/roles/domain/entities/role.dart';
import 'package:synapse/features/roles/domain/params/roles_params.dart';
import 'package:synapse/features/roles/domain/repo/roles_repo.dart';
import 'package:uuid/uuid.dart';

class RolesRepoImpl with RepoExecutor implements RolesRepo {
  const RolesRepoImpl({required this.local, required this.remote, required this.identity});

  final LocalRolesDatasource local;
  final RolesRemote remote;
  final CurrentIdentity identity;

  static const Uuid _uuid = Uuid();

  @override
  Stream<Either<Failure, List<Role>>> watchRoles() => executeStream(local.watchRoles);

  @override
  Future<Either<Failure, String>> saveRole(SaveRoleParams params) => execute(() async {
    final String id = params.id ?? _uuid.v4();
    await remote.saveRole(
      memberId: identity.memberId,
      id: id,
      name: params.name.trim(),
      permissions: (params.permissions.toList()..sort()),
      limits: params.limits.toJson(),
    );
    return id;
  });

  @override
  Future<Either<Failure, String>> copyRole(CopyRoleParams params) => execute(() async {
    final String id = _uuid.v4();
    await remote.copyRole(
      memberId: identity.memberId,
      sourceId: params.sourceId,
      newId: id,
      name: params.name.trim(),
    );
    return id;
  });

  @override
  Future<Either<Failure, void>> deleteRole(DeleteRoleParams params) => execute(
    () => remote.deleteRole(
      memberId: identity.memberId,
      roleId: params.roleId,
      replacementId: params.replacementId,
    ),
  );

  @override
  Future<Either<Failure, void>> setMemberRole(SetMemberRoleParams params) => execute(
    () => remote.setMemberRole(
      memberId: identity.memberId,
      targetMemberId: params.memberId,
      roleId: params.roleId,
    ),
  );
}
