import 'package:equatable/equatable.dart';
import 'package:synapse/core/auth/domain/entities/effective_permissions.dart';
import 'package:synapse/core/auth/domain/entities/member_gender.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';

/// A staff member of the clinic, as the app needs to know them. Never holds a PIN or hash.
class MemberEntity extends Equatable {
  const MemberEntity({
    required this.id,
    required this.displayName,
    required this.signInName,
    required this.roleKey,
    required this.isActive,
    required this.hasPin,
    required this.mustChangePassword,
    this.gender,
    this.roleId,
    this.roleName,
    this.doctorId,
    this.assistsDoctorId,
    this.isSystem = false,
    this.permissionOverrides = const <String, PermissionOverride>{},
  });

  final String id;
  final String displayName;
  final String signInName;
  final RoleKey roleKey;
  final bool isActive;
  final bool hasPin;
  final bool mustChangePassword;

  /// Null when not set. Chooses the Egyptian Arabic forms only.
  final MemberGender? gender;

  /// The member's role row (slice 007). Null where the source does not read it.
  final String? roleId;

  /// The role's name, set only for a role other than Owner and Receptionist (custom roles).
  final String? roleName;

  /// The doctor this member is (slice 010): a Doctor sign-in sees only that doctor's room.
  final String? doctorId;

  /// The doctor this member assists (specs/031 W-06); null = no one in particular.
  final String? assistsDoctorId;

  /// The hidden "Synapse team" member (specs/016 US7): kept in memory only, never listed.
  final bool isSystem;

  /// The member's own permissions on top of the role (specs/031 A); empty = exactly the role.
  final Map<String, PermissionOverride> permissionOverrides;

  @override
  List<Object?> get props => <Object?>[
    id,
    displayName,
    signInName,
    roleKey,
    isActive,
    hasPin,
    mustChangePassword,
    gender,
    roleId,
    roleName,
    doctorId,
    assistsDoctorId,
    isSystem,
    permissionOverrides,
  ];
}
