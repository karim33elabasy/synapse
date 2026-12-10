import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/member_entity.dart';
import 'package:synapse/core/auth/domain/entities/signed_in_member_entity.dart';
import 'package:synapse/core/auth/domain/params/pin_params.dart';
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

class WatchSignedInMembersUsecase extends StreamUsecase<List<SignedInMemberEntity>, NoParams> {
  const WatchSignedInMembersUsecase({required this.repo});

  final SessionRepo repo;

  @override
  Stream<Either<Failure, List<SignedInMemberEntity>>> call({required NoParams params}) =>
      repo.watchSignedInMembers();
}

class SetPinUsecase extends MainUsecase<Unit, SetPinRequest> {
  const SetPinUsecase({required this.repo});

  final SessionRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required SetPinRequest params}) async {
    final ValidationFailure? invalid = AuthValidators.pin(params.params.pin, params.params.confirm);
    if (invalid != null) {
      return Left<Failure, Unit>(invalid);
    }
    return repo.setPin(request: params);
  }

  /// The exact length this member's new PIN must have (4, or 6 for approvers).
  Future<int> requiredLength(String memberId) async {
    final Either<Failure, int> r = await repo.requiredPinLength(memberId: memberId);
    return r.fold((_) => AuthValidators.pinMin, (int n) => n);
  }
}

class UnlockUsecase extends MainUsecase<CurrentMember, UnlockParams> {
  const UnlockUsecase({required this.repo});

  final SessionRepo repo;

  @override
  Future<Either<Failure, CurrentMember>> call({required UnlockParams params}) =>
      repo.unlock(params: params);
}

class ChangeOwnPasswordUsecase extends MainUsecase<Unit, ChangePasswordRequest> {
  const ChangeOwnPasswordUsecase({required this.repo});

  final SessionRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required ChangePasswordRequest params}) =>
      repo.changeOwnPassword(request: params);
}

class SignOutOfThisPcUsecase extends MainUsecase<Unit, String> {
  const SignOutOfThisPcUsecase({required this.repo});

  final SessionRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required String params}) =>
      repo.signOutOfThisPc(memberId: params);
}
