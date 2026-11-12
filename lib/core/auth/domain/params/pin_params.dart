import 'package:equatable/equatable.dart';

/// A PIN typed twice. Never printed or compared by content in logs.
class SetPinParams extends Equatable {
  const SetPinParams({required this.pin, required this.confirm});

  final String pin;
  final String confirm;

  @override
  List<Object?> get props => const <Object?>[];
}

class UnlockParams extends Equatable {
  const UnlockParams({required this.memberId, required this.pin});

  final String memberId;
  final String pin;

  @override
  List<Object?> get props => <Object?>[memberId];
}

class ChangePasswordParams extends Equatable {
  const ChangePasswordParams({required this.newPassword, required this.confirm});

  final String newPassword;
  final String confirm;

  @override
  List<Object?> get props => const <Object?>[];
}

class SetPinRequest extends Equatable {
  const SetPinRequest({required this.memberId, required this.params});

  final String memberId;
  final SetPinParams params;

  @override
  List<Object?> get props => <Object?>[memberId];
}

class ChangePasswordRequest extends Equatable {
  const ChangePasswordRequest({required this.memberId, required this.params});

  final String memberId;
  final ChangePasswordParams params;

  @override
  List<Object?> get props => <Object?>[memberId];
}
