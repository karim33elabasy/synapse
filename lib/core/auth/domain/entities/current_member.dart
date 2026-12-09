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
    this.doctorId,
    this.assistsDoctorId,
    this.isSystem = false,
  });

  final String memberId;
  final String displayName;
  final RoleKey roleKey;
  final Set<Permission> permissions;
  final RoleLimits limits;

  /// The doctor this member is, when linked (slice 010).
  final String? doctorId;

  /// The doctor this member assists (specs/031 W-06): the room of an assistant is that doctor's.
  final String? assistsDoctorId;

  /// Whose room this member works in: their own doctor, else the doctor they assist.
  String? get roomDoctorId => doctorId ?? assistsDoctorId;

  /// The hidden "Synapse team" member (specs/016 US7). Its session lives in memory only: it is
  /// never on the lock screen's list, and locking the PC ends its work on screen.
  final bool isSystem;

  bool can(Permission p) => permissions.contains(p);

  /// A Doctor sign-in: sees the room screen only.
  bool get isRoomOnly => can(Permission.roomUse) && !can(Permission.appointmentsManage);

  @override
  List<Object?> get props => <Object?>[
    memberId,
    displayName,
    roleKey,
    permissions,
    limits,
    doctorId,
    assistsDoctorId,
    isSystem,
  ];
}
