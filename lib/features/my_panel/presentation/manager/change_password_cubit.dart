import 'package:dartz/dartz.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/params/pin_params.dart';
import 'package:synapse/core/auth/domain/usecases/session_usecases.dart';
import 'package:synapse/core/failure/failure.dart';

sealed class ChangePasswordState {
  const ChangePasswordState();
}

class ChangePasswordIdle extends ChangePasswordState {
  const ChangePasswordIdle({this.failure});

  final Failure? failure;
}

class ChangePasswordBusy extends ChangePasswordState {
  const ChangePasswordBusy();
}

class ChangePasswordDone extends ChangePasswordState {
  const ChangePasswordDone();
}

/// "Change my password" for the member working now (online). The same flow as the forced change
/// after an Owner reset, started by the member themselves.
class ChangePasswordCubit extends Cubit<ChangePasswordState> {
  ChangePasswordCubit({required this.changeOwnPasswordUsecase, required this.memberId})
    : super(const ChangePasswordIdle());

  final ChangeOwnPasswordUsecase changeOwnPasswordUsecase;
  final String memberId;

  Future<void> save({required String password, required String confirm}) async {
    if (state is ChangePasswordBusy) {
      return;
    }
    emit(const ChangePasswordBusy());
    final Either<Failure, Unit> r = await changeOwnPasswordUsecase(
      params: ChangePasswordRequest(
        memberId: memberId,
        params: ChangePasswordParams(newPassword: password, confirm: confirm),
      ),
    );
    if (isClosed) {
      return;
    }
    r.fold(
      (Failure f) => emit(ChangePasswordIdle(failure: f)),
      (_) => emit(const ChangePasswordDone()),
    );
  }
}
