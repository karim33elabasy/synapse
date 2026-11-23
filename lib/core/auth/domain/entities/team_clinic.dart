import 'package:equatable/equatable.dart';

/// A clinic the Synapse team may enter (specs/016 US7), as `team-enter` lists it.
class TeamClinic extends Equatable {
  const TeamClinic({required this.id, required this.name});

  final String id;
  final String name;

  @override
  List<Object?> get props => <Object?>[id, name];
}

/// The e-mail and passcode of a Synapse admin. Held by the entry dialog while it is open only.
class TeamCredentials extends Equatable {
  const TeamCredentials({required this.email, required this.passcode});

  final String email;
  final String passcode;

  /// Both are filled (the server checks the rest).
  bool get complete => email.trim().length >= 3 && passcode.length >= 4;

  @override
  List<Object?> get props => <Object?>[email];
}

/// Entering [clinicId] with [credentials].
class TeamEnterParams extends Equatable {
  const TeamEnterParams({required this.credentials, required this.clinicId});

  final TeamCredentials credentials;
  final String clinicId;

  @override
  List<Object?> get props => <Object?>[credentials, clinicId];
}
