import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/domain/entities/member_entity.dart';
import 'package:synapse/core/auth/domain/params/sign_in_params.dart';
import 'package:synapse/core/auth/domain/repo/session_repo.dart';
import 'package:synapse/core/auth/domain/validators/auth_validators.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';

class SignInUsecase extends MainUsecase<MemberEntity, SignInParams> {
  const SignInUsecase({required this.repo});

  final SessionRepo repo;

  @override
  Future<Either<Failure, MemberEntity>> call({required SignInParams params}) async {
    final ValidationFailure? invalid =
        AuthValidators.signInName(params.signInName) ??
        (params.password.isEmpty
            ? const ValidationFailure(
                field: AuthFields.password,
                messageKey: 'auth.validation.password_required',
              )
            : null);
    if (invalid != null) {
      return Left<Failure, MemberEntity>(invalid);
    }
    return repo.signIn(params: params);
  }
}

/// Removes a sign-in that could not continue on an unregistered PC.
class DiscardSignInUsecase extends MainUsecase<Unit, String> {
  const DiscardSignInUsecase({required this.repo});

  final SessionRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required String params}) =>
      repo.discardSignIn(memberId: params);
}
