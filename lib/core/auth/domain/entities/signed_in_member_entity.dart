import 'package:equatable/equatable.dart';

/// One person signed in on this PC (a `member_sessions` row joined with the synced member).
class SignedInMemberEntity extends Equatable {
  const SignedInMemberEntity({
    required this.memberId,
    required this.displayName,
    required this.pinBlocked,
    required this.failedPinAttempts,
    required this.needsPasswordChange,
  });

  final String memberId;
  final String displayName;
  final bool pinBlocked;
  final int failedPinAttempts;
  final bool needsPasswordChange;

  @override
  List<Object?> get props => <Object?>[
    memberId,
    displayName,
    pinBlocked,
    failedPinAttempts,
    needsPasswordChange,
  ];
}
