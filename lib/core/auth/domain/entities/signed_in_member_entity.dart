import 'package:equatable/equatable.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';

/// One person signed in on this PC (a `member_sessions` row joined with the synced member).
class SignedInMemberEntity extends Equatable {
  const SignedInMemberEntity({
    required this.memberId,
    required this.displayName,
    required this.pinBlocked,
    required this.failedPinAttempts,
    required this.needsPasswordChange,
    this.hasPin = true,
    this.roleKey = RoleKey.receptionist,
  });

  final String memberId;
  final String displayName;
  final bool pinBlocked;
  final int failedPinAttempts;
  final bool needsPasswordChange;

  /// False until the member has chosen a PIN (online); the lock screen then offers that step.
  final bool hasPin;
  final RoleKey roleKey;

  @override
  List<Object?> get props => <Object?>[
    memberId,
    displayName,
    pinBlocked,
    failedPinAttempts,
    needsPasswordChange,
    hasPin,
    roleKey,
  ];
}
