import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/auth_strings.dart';

/// The Synapse team's e-mail or passcode is not right (the server gives the same answer for both).
/// [left] is how many tries remain before the 15-minute lock, when the server said.
class TeamWrongPasscodeFailure extends Failure {
  const TeamWrongPasscodeFailure({this.left})
    : super(
        errorMessage: 'wrong_passcode',
        messageKey: left == null ? AuthStrings.teamWrong : AuthStrings.teamWrongLeft,
      );

  final int? left;

  @override
  List<Object?> get props => <Object?>[errorMessage, left];
}

/// Too many wrong passcodes: the admin may try again at [until] (null when the server did not say).
class TeamLockedFailure extends Failure {
  const TeamLockedFailure({this.until})
    : super(
        errorMessage: 'locked',
        messageKey: until == null ? AuthStrings.teamLockedSoon : AuthStrings.teamLocked,
      );

  final DateTime? until;

  @override
  List<Object?> get props => <Object?>[errorMessage, until];
}

/// The chosen clinic is not the one this PC belongs to: its data is not on this PC.
class TeamOtherClinicFailure extends Failure {
  const TeamOtherClinicFailure({required this.pcClinicName})
    : super(errorMessage: 'other_clinic', messageKey: AuthStrings.teamOtherClinic);

  final String pcClinicName;

  @override
  List<Object?> get props => <Object?>[errorMessage, pcClinicName];
}
