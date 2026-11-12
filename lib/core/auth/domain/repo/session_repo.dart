import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/domain/entities/member_entity.dart';
import 'package:synapse/core/auth/domain/params/sign_in_params.dart';
import 'package:synapse/core/failure/failure.dart';

abstract class SessionRepo {
  /// Online. Signs in, enrolls this PC when it is registered, stores the session and the
  /// `member_sessions` row.
  Future<Either<Failure, MemberEntity>> signIn({required SignInParams params});

  /// Forgets a sign-in made on an unregistered PC that cannot continue (a receptionist
  /// before the Owner has set the PC up).
  Future<Either<Failure, Unit>> discardSignIn({required String memberId});
}
