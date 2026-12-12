import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/member_entity.dart';
import 'package:synapse/core/auth/domain/entities/signed_in_member_entity.dart';
import 'package:synapse/core/auth/domain/params/pin_params.dart';
import 'package:synapse/core/auth/domain/params/sign_in_params.dart';
import 'package:synapse/core/failure/failure.dart';

abstract class SessionRepo {
  /// Members signed in on this PC, live, most recently unlocked first. A member whose account
  /// was disabled (synced `members.is_active = 0`) is removed here and their session ends.
  Stream<Either<Failure, List<SignedInMemberEntity>>> watchSignedInMembers();

  /// Online. Signs in, enrolls this PC when it is registered, stores the session and the
  /// `member_sessions` row (with the PIN hash the server holds).
  Future<Either<Failure, MemberEntity>> signIn({required SignInParams params});

  /// Online. Sets the member's own new password, then clears `must_change_password`.
  Future<Either<Failure, Unit>> changeOwnPassword({required ChangePasswordRequest request});

  /// How many digits [memberId]'s new PIN needs: 6 for whoever approves sensitive actions, else 4.
  /// Offline (reads the saved sign-in); the screen states it before the person types.
  Future<Either<Failure, int>> requiredPinLength({required String memberId});

  /// Hashes in an isolate; online (`set_my_pin`). Also resets the wrong-PIN count.
  Future<Either<Failure, Unit>> setPin({required SetPinRequest request});

  /// Offline. Checks the hash; counts failures; blocks after five.
  Future<Either<Failure, CurrentMember>> unlock({required UnlockParams params});

  /// Refused with `WaitingChangesFailure(count)` while the member has queued or parked changes;
  /// otherwise removes their session and their place on this PC's lock screen, and closes their
  /// enrolment on the server when online.
  Future<Either<Failure, Unit>> signOutOfThisPc({required String memberId});

  /// Forgets a sign-in made on an unregistered PC that cannot continue (a receptionist
  /// before the Owner has set the PC up).
  Future<Either<Failure, Unit>> discardSignIn({required String memberId});
}
