import 'package:dartz/dartz.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/params/pin_params.dart';
import 'package:synapse/core/auth/domain/usecases/session_usecases.dart';
import 'package:synapse/core/failure/failure.dart';

sealed class ChangePinState {
  const ChangePinState();
}

class ChangePinIdle extends ChangePinState {
  const ChangePinIdle({this.failure});

  final Failure? failure;
}

class ChangePinBusy extends ChangePinState {
  const ChangePinBusy();
}

class ChangePinDone extends ChangePinState {
  const ChangePinDone();
}

/// "Change my PIN" for the member who is working now (online).
class ChangePinCubit extends Cubit<ChangePinState> {
  ChangePinCubit({required this.setPinUsecase, required this.memberId})
    : super(const ChangePinIdle());

  final SetPinUsecase setPinUsecase;
  final String memberId;

  Future<void> save({required String pin, required String confirm}) async {
    if (state is ChangePinBusy) {
      return;
    }
    emit(const ChangePinBusy());
    final Either<Failure, Unit> r = await setPinUsecase(
      params: SetPinRequest(
        memberId: memberId,
        params: SetPinParams(pin: pin, confirm: confirm),
      ),
    );
    if (isClosed) {
      return;
    }
    r.fold((Failure f) => emit(ChangePinIdle(failure: f)), (_) => emit(const ChangePinDone()));
  }
}
