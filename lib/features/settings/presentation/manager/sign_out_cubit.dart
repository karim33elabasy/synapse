import 'package:dartz/dartz.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/usecases/session_usecases.dart';
import 'package:synapse/core/failure/failure.dart';

sealed class SignOutState {
  const SignOutState();
}

class SignOutIdle extends SignOutState {
  const SignOutIdle({this.failure});

  /// Why signing out was refused (waiting changes, with their count).
  final Failure? failure;
}

class SignOutBusy extends SignOutState {
  const SignOutBusy();
}

class SignOutDone extends SignOutState {
  const SignOutDone();
}

/// "Sign out of this PC" for the member who is working now.
class SignOutCubit extends Cubit<SignOutState> {
  SignOutCubit({required this.signOutUsecase, required this.memberId}) : super(const SignOutIdle());

  final SignOutOfThisPcUsecase signOutUsecase;
  final String memberId;

  Future<void> signOut() async {
    if (state is SignOutBusy) {
      return;
    }
    emit(const SignOutBusy());
    final Either<Failure, Unit> r = await signOutUsecase(params: memberId);
    if (isClosed) {
      return;
    }
    r.fold((Failure f) => emit(SignOutIdle(failure: f)), (_) => emit(const SignOutDone()));
  }
}
