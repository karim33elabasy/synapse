import 'package:equatable/equatable.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/auth/domain/entities/role_limits.dart';

/// The member who is unlocked now. Read from the session state; the screen hides what
/// [can] says no to, and the server checks the same permission again.
class CurrentMember extends Equatable {
  const CurrentMember({
    required this.memberId,
    required this.displayName,
    required this.roleKey,
    required this.permissions,
    this.limits = const RoleLimits(),
  });

  final String memberId;
  final String displayName;
  final RoleKey roleKey;
  final Set<Permission> permissions;
  final RoleLimits limits;

  bool can(Permission p) => permissions.contains(p);

  @override
  List<Object?> get props => <Object?>[memberId, displayName, roleKey, permissions, limits];
}
