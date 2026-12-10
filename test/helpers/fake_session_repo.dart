import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:provider/single_child_widget.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/member_entity.dart';
import 'package:synapse/core/auth/domain/entities/signed_in_member_entity.dart';
import 'package:synapse/core/auth/domain/params/pin_params.dart';
import 'package:synapse/core/auth/domain/params/sign_in_params.dart';
import 'package:synapse/core/auth/domain/repo/session_repo.dart';
import 'package:synapse/core/auth/domain/usecases/session_usecases.dart';
import 'package:synapse/core/auth/manager/session_bloc.dart';
import 'package:synapse/core/failure/failure.dart';

/// A [SessionRepo] whose member list is pushed by the test; the other calls are scripted.
class FakeSessionRepo implements SessionRepo {
  final StreamController<Either<Failure, List<SignedInMemberEntity>>> _list =
      StreamController<Either<Failure, List<SignedInMemberEntity>>>.broadcast();

  Either<Failure, MemberEntity>? signInResult;
  Either<Failure, CurrentMember>? unlockResult;

  /// Overrides [unlockResult] when set (for scripted PIN checks).
  Either<Failure, CurrentMember> Function(UnlockParams params)? unlockHandler;
  Either<Failure, Unit> setPinResult = const Right<Failure, Unit>(unit);
  Either<Failure, Unit> changePasswordResult = const Right<Failure, Unit>(unit);
  final List<String> calls = <String>[];

  void emit(List<SignedInMemberEntity> members) =>
      _list.add(Right<Failure, List<SignedInMemberEntity>>(members));

  void emitFailure(Failure f) => _list.add(Left<Failure, List<SignedInMemberEntity>>(f));

  @override
  Stream<Either<Failure, List<SignedInMemberEntity>>> watchSignedInMembers() => _list.stream;

  @override
  Future<Either<Failure, MemberEntity>> signIn({required SignInParams params}) async {
    calls.add('signIn:${params.signInName}');
    return signInResult ?? const Left<Failure, MemberEntity>(NotAllowedFailure());
  }

  @override
  Future<Either<Failure, Unit>> changeOwnPassword({required ChangePasswordRequest request}) async {
    calls.add('changePassword');
    return changePasswordResult;
  }

  /// The PIN length the fake demands (6 = a manager who approves sensitive actions).
  int pinLength = 4;

  @override
  Future<Either<Failure, int>> requiredPinLength({required String memberId}) async =>
      Right<Failure, int>(pinLength);

  @override
  Future<Either<Failure, Unit>> setPin({required SetPinRequest request}) async {
    calls.add('setPin');
    return setPinResult;
  }

  @override
  Future<Either<Failure, CurrentMember>> unlock({required UnlockParams params}) async {
    calls.add('unlock:${params.memberId}:${params.pin}');
    if (unlockHandler != null) {
      return unlockHandler!(params);
    }
    return unlockResult ?? const Left<Failure, CurrentMember>(NotAllowedFailure());
  }

  Either<Failure, Unit> signOutResult = const Right<Failure, Unit>(unit);

  @override
  Future<Either<Failure, Unit>> signOutOfThisPc({required String memberId}) async {
    calls.add('signOut:$memberId');
    return signOutResult;
  }

  @override
  Future<Either<Failure, Unit>> discardSignIn({required String memberId}) async {
    calls.add('discard:$memberId');
    return const Right<Failure, Unit>(unit);
  }
}

/// A locked [SessionBloc], for tests of routes that read the session to gate buttons.
SingleChildWidget lockedSessionProvider() => BlocProvider<SessionBloc>(
  create: (_) => SessionBloc(
    watchSignedInMembersUsecase: WatchSignedInMembersUsecase(repo: FakeSessionRepo()),
  ),
);
