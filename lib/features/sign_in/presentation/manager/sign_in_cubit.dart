import 'package:dartz/dartz.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/member_entity.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/auth/domain/params/sign_in_params.dart';
import 'package:synapse/core/auth/domain/usecases/session_usecases.dart';
import 'package:synapse/core/failure/failure.dart';

sealed class SignInState {
  const SignInState();
}

/// Waiting for the form. [failure] is the reason the last attempt did not work.
class SignInIdle extends SignInState {
  const SignInIdle({this.failure});

  final Failure? failure;
}

class SignInBusy extends SignInState {
  const SignInBusy();
}

/// The Owner signed in: continue to registering this PC.
class SignInOwner extends SignInState {
  const SignInOwner(this.member);

  final MemberEntity member;
}

/// Somebody other than an Owner signed in on a PC with no clinic: they are told the Owner
/// must set it up, and their sign-in is removed again.
class SignInNotOwner extends SignInState {
  const SignInNotOwner();
}

class SignInCubit extends Cubit<SignInState> {
  SignInCubit({required this.signInUsecase, required this.discardSignInUsecase})
    : super(const SignInIdle());

  final SignInUsecase signInUsecase;
  final DiscardSignInUsecase discardSignInUsecase;

  Future<void> submit({required String signInName, required String password}) async {
    if (state is SignInBusy) {
      return;
    }
    emit(const SignInBusy());
    final Either<Failure, MemberEntity> result = await signInUsecase(
      params: SignInParams(signInName: signInName, password: password),
    );
    if (isClosed) {
      return;
    }
    await result.fold((Failure f) async => emit(SignInIdle(failure: f)), (
      MemberEntity member,
    ) async {
      if (member.roleKey == RoleKey.owner) {
        emit(SignInOwner(member));
      } else {
        await discardSignInUsecase(params: member.id);
        if (!isClosed) {
          emit(const SignInNotOwner());
        }
      }
    });
  }

  /// Back to the form after the "owner must set up this PC" message.
  void reset() => emit(const SignInIdle());
}
