import 'package:equatable/equatable.dart';
import 'package:synapse/core/auth/domain/entities/role_limits.dart';

/// One role of the clinic: a template (`key` set, `isSystem`) or a custom role (`key` null).
class Role extends Equatable {
  const Role({
    required this.id,
    required this.name,
    required this.permissions,
    required this.limits,
    this.key,
    this.isSystem = false,
    this.copiedFrom,
    this.copiedFromName,
    this.memberCount = 0,
    this.exceptionCount = 0,
  });

  final String id;
  final String? key;
  final String name;
  final bool isSystem;
  final Set<String> permissions;
  final RoleLimits limits;
  final String? copiedFrom;
  final String? copiedFromName;
  final int memberCount;

  /// Active members of this role with their own permissions on top of it (specs/031 A).
  final int exceptionCount;

  /// The Owner row cannot be edited, copied over or deleted.
  bool get isOwner => key == 'owner';

  @override
  List<Object?> get props => <Object?>[
    id,
    key,
    name,
    isSystem,
    permissions,
    limits.toJson().toString(),
    copiedFrom,
    memberCount,
    exceptionCount,
  ];
}
