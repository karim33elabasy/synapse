import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/effective_permissions.dart';
import 'package:synapse/core/auth/domain/entities/member_entity.dart';
import 'package:synapse/core/auth/domain/entities/member_gender.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';

/// A member as read from the server with the member's own session, plus the role's
/// permissions. Holds a PIN hash only as "has a PIN"; the hash itself is never kept here.
class MemberModel extends MemberEntity {
  const MemberModel({
    required super.id,
    required super.displayName,
    required super.signInName,
    required super.roleKey,
    required super.isActive,
    required super.hasPin,
    required super.mustChangePassword,
    required this.permissions,
    this.pinHash,
    this.pinSetAt,
    this.orgId,
    this.locale,
    super.gender,
    super.doctorId,
    super.assistsDoctorId,
    super.isSystem,
  });

  /// [member] is a `members` row, [role] the member's `roles` row. `pin_hash` is not a column the
  /// API returns (review D item 9): the sign-in adds the member's own one from `my_pin_hash`.
  factory MemberModel.fromJson(Map<String, dynamic> member, Map<String, dynamic> role) {
    // The role's permissions with the member's own allows and denies (specs/031 A), same rule as the server.
    final Set<Permission> permissions = <Permission>{
      for (final String k in EffectivePermissions.of(
        role: EffectivePermissions.keysOf(role['permissions']),
        roleKey: role['key'] as String?,
        overrides: EffectivePermissions.parse(member['permission_overrides']),
      ))
        ?Permission.fromValue(k),
    };
    return MemberModel(
      id: member['id'] as String,
      displayName: member['display_name'] as String,
      signInName: member['sign_in_name'] as String,
      roleKey: RoleKey.fromValue(role['key'] as String?),
      isActive: member['is_active'] as bool? ?? true,
      hasPin: (member['pin_hash'] as String?)?.isNotEmpty ?? false,
      mustChangePassword: member['must_change_password'] as bool? ?? false,
      permissions: permissions,
      pinHash: (member['pin_hash'] as String?)?.isNotEmpty ?? false
          ? member['pin_hash'] as String
          : null,
      pinSetAt: member['pin_set_at'] as String?,
      orgId: member['org_id'] as String?,
      locale: member['locale'] as String?,
      gender: MemberGender.fromValue(member['gender'] as String?),
      doctorId: member['doctor_id'] as String?,
      assistsDoctorId: member['assists_doctor_id'] as String?,
      isSystem: member['is_system'] as bool? ?? false,
    );
  }

  final Set<Permission> permissions;

  /// The PIN hash as stored on the server, kept only to copy into this PC's `member_sessions`.
  final String? pinHash;

  /// The server's `pin_set_at` for [pinHash].
  final String? pinSetAt;

  /// The member's clinic. Null only for rows saved before it was recorded.
  final String? orgId;

  /// The member's account language (`members.locale`); null when never chosen.
  final String? locale;

  CurrentMember toCurrent() => CurrentMember(
    memberId: id,
    displayName: displayName,
    roleKey: roleKey,
    permissions: permissions,
    doctorId: doctorId,
    assistsDoctorId: assistsDoctorId,
    isSystem: isSystem,
  );
}
