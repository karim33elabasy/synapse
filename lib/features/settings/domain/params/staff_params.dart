import 'package:equatable/equatable.dart';
import 'package:synapse/core/auth/domain/entities/effective_permissions.dart';
import 'package:synapse/core/auth/domain/entities/member_gender.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';

/// Passwords are never part of equality, printing or logs.
class CreateStaffParams extends Equatable {
  const CreateStaffParams({
    required this.displayName,
    required this.signInName,
    required this.password,
    required this.roleKey,
    this.gender,
    this.presetKey,
    this.roleId,
  });

  final String displayName;
  final String signInName;
  final String password;
  final RoleKey roleKey;
  final MemberGender? gender;

  /// A role preset by its key (`room_assistant`, `cashier`, `branch_manager`…); when set it is the
  /// role the member gets, instead of [roleKey].
  final String? presetKey;

  /// A role the owner made (it has no preset key): the member is moved to it once created.
  final String? roleId;

  /// The role key sent to the server.
  String get serverRoleKey => presetKey ?? roleKey.value;

  @override
  List<Object?> get props => <Object?>[displayName, signInName, roleKey, gender, presetKey, roleId];
}

class ResetPasswordParams extends Equatable {
  const ResetPasswordParams({required this.memberId, required this.temporaryPassword});

  final String memberId;
  final String temporaryPassword;

  @override
  List<Object?> get props => <Object?>[memberId];
}

class SetActiveParams extends Equatable {
  const SetActiveParams({required this.memberId, required this.isActive, this.reason});

  final String memberId;
  final bool isActive;

  /// Required when disabling.
  final String? reason;

  @override
  List<Object?> get props => <Object?>[memberId, isActive];
}

class SetGenderParams extends Equatable {
  const SetGenderParams({required this.memberId, required this.gender});

  final String memberId;

  /// Null clears it.
  final MemberGender? gender;

  @override
  List<Object?> get props => <Object?>[memberId, gender];
}

class SetMemberDoctorParams extends Equatable {
  const SetMemberDoctorParams({required this.memberId, required this.doctorId});

  final String memberId;

  /// Null unlinks.
  final String? doctorId;

  @override
  List<Object?> get props => <Object?>[memberId, doctorId];
}

/// A member's own permissions on top of the role (specs/031 A): the whole map; a key left out follows the role.
class SetMemberPermissionsParams extends Equatable {
  const SetMemberPermissionsParams({required this.memberId, required this.overrides});

  final String memberId;
  final Map<String, PermissionOverride> overrides;

  @override
  List<Object?> get props => <Object?>[memberId, overrides];
}

class SetRoleParams extends Equatable {
  const SetRoleParams({required this.memberId, required this.roleKey});

  final String memberId;
  final RoleKey roleKey;

  @override
  List<Object?> get props => <Object?>[memberId, roleKey];
}

class SetIdleLockParams extends Equatable {
  const SetIdleLockParams({required this.minutes});

  final int? minutes;

  @override
  List<Object?> get props => <Object?>[minutes];
}

/// Lift a sign-in lock after wrong passwords (review D item 9). [reason] is required and kept.
class UnlockSignInParams extends Equatable {
  const UnlockSignInParams({required this.memberId, required this.reason});

  final String memberId;
  final String reason;

  @override
  List<Object?> get props => <Object?>[memberId, reason];
}
