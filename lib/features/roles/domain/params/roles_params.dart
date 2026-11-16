import 'package:equatable/equatable.dart';
import 'package:synapse/core/auth/domain/entities/role_limits.dart';

/// Create (`id` null) or update a role.
class SaveRoleParams extends Equatable {
  const SaveRoleParams({
    required this.name,
    required this.permissions,
    required this.limits,
    this.id,
  });

  final String? id;
  final String name;
  final Set<String> permissions;
  final RoleLimits limits;

  @override
  List<Object?> get props => <Object?>[id, name, permissions, limits.toJson().toString()];
}

class CopyRoleParams extends Equatable {
  const CopyRoleParams({required this.sourceId, required this.name});

  final String sourceId;
  final String name;

  @override
  List<Object?> get props => <Object?>[sourceId, name];
}

class DeleteRoleParams extends Equatable {
  const DeleteRoleParams({required this.roleId, this.replacementId});

  final String roleId;
  final String? replacementId;

  @override
  List<Object?> get props => <Object?>[roleId, replacementId];
}

class SetMemberRoleParams extends Equatable {
  const SetMemberRoleParams({required this.memberId, required this.roleId});

  final String memberId;
  final String roleId;

  @override
  List<Object?> get props => <Object?>[memberId, roleId];
}
