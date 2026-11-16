import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/roles/domain/entities/role.dart';
import 'package:synapse/features/roles/domain/params/roles_params.dart';

abstract class RolesRepo {
  /// Roles of the clinic with the number of active members in each. System roles first, then custom A–Z.
  Stream<Either<Failure, List<Role>>> watchRoles();

  /// Online only. Returns the id of the saved role.
  Future<Either<Failure, String>> saveRole(SaveRoleParams params);

  Future<Either<Failure, String>> copyRole(CopyRoleParams params);

  Future<Either<Failure, void>> deleteRole(DeleteRoleParams params);

  Future<Either<Failure, void>> setMemberRole(SetMemberRoleParams params);
}
