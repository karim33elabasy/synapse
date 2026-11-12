import 'package:equatable/equatable.dart';

/// What the sign-in form sends. The sign-in name is tidied by the repo; the password is
/// never logged or kept.
class SignInParams extends Equatable {
  const SignInParams({required this.signInName, required this.password});

  final String signInName;
  final String password;

  // The password is left out on purpose so it can never reach a log through equality or
  // toString.
  @override
  List<Object?> get props => <Object?>[signInName];
}
