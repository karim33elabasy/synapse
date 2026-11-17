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
    this.sessionEnded = false,
  });

  final String memberId;
  final String displayName;
  final bool pinBlocked;
  final int failedPinAttempts;
  final bool needsPasswordChange;

  /// False until the member has chosen a PIN (online); the lock screen then offers that step.
  final bool hasPin;
  final RoleKey roleKey;

  /// The server ended this member's saved sign-in on this PC (their password was changed or
  /// reset). They sign in with their password once; until then their work could not be saved to
  /// the clinic, so the PIN alone does not open the app.
  final bool sessionEnded;

  @override
  List<Object?> get props => <Object?>[
    memberId,
    displayName,
    pinBlocked,
    failedPinAttempts,
    needsPasswordChange,
    hasPin,
    roleKey,
    sessionEnded,
  ];
}
