import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/data/member_model.dart';
import 'package:synapse/core/auth/data/session_datasource.dart';
import 'package:synapse/core/auth/data/session_identity.dart';
import 'package:synapse/core/auth/data/session_remote.dart';
import 'package:synapse/core/auth/domain/entities/member_entity.dart';
import 'package:synapse/core/auth/domain/params/sign_in_params.dart';
import 'package:synapse/core/auth/domain/repo/session_repo.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/core/utils/app_logger.dart';

class SessionRepoImpl with RepoExecutor implements SessionRepo {
  const SessionRepoImpl({required this.local, required this.remote, required this.identity});

  final MainSessionDatasource local;
  final SessionRemote remote;

  /// Until the lock screen exists (tasks T048) the member who just signed in is the one
  /// working. `SessionBloc` replaces this with unlock and lock.
  final SessionIdentity identity;

  @override
  Future<Either<Failure, MemberEntity>> signIn({required SignInParams params}) {
    return execute<MemberEntity>(() async {
      final MemberModel member = await remote.signIn(
        signInName: params.signInName,
        password: params.password,
      );
      await local.recordSignIn(member);
      final String? deviceId = await local.registeredDeviceId();
      if (deviceId != null) {
        try {
          await remote.enroll(memberId: member.id, deviceId: deviceId);
        } on Object {
          // Enrolling is repeated at the next sign-in; the member can still work.
          AppLogger.error('enroll after sign-in failed');
        }
      }
      identity.setMember(member.toCurrent());
      return member;
    });
  }

  @override
  Future<Either<Failure, Unit>> discardSignIn({required String memberId}) {
    return execute<Unit>(() async {
      await remote.forget(memberId: memberId);
      await local.removeSignIn(memberId);
      identity.setMember(null);
      return unit;
    });
  }
}
