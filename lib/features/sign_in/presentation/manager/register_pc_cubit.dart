import 'package:dartz/dartz.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/branch_entity.dart';
import 'package:synapse/core/auth/domain/entities/device_registration_entity.dart';
import 'package:synapse/core/auth/domain/params/register_device_params.dart';
import 'package:synapse/core/auth/domain/usecases/device_usecases.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';

sealed class RegisterPcState {
  const RegisterPcState();
}

class RegisterPcLoading extends RegisterPcState {
  const RegisterPcLoading();
}

/// The branch list is ready. [failure] is the reason the last registration did not work.
class RegisterPcReady extends RegisterPcState {
  const RegisterPcReady({required this.branches, this.failure});

  final List<BranchEntity> branches;
  final Failure? failure;
}

class RegisterPcLoadFailed extends RegisterPcState {
  const RegisterPcLoadFailed(this.failure);

  final Failure failure;
}

class RegisterPcBusy extends RegisterPcState {
  const RegisterPcBusy({this.branches = const <BranchEntity>[]});

  final List<BranchEntity> branches;
}

class RegisterPcDone extends RegisterPcState {
  const RegisterPcDone(this.registration);

  final DeviceRegistrationEntity registration;
}

class RegisterPcCubit extends Cubit<RegisterPcState> {
  RegisterPcCubit({
    required this.fetchBranchesUsecase,
    required this.registerDeviceUsecase,
    required this.hasPracticeDataUsecase,
  }) : super(const RegisterPcLoading());

  final FetchBranchesUsecase fetchBranchesUsecase;
  final RegisterDeviceUsecase registerDeviceUsecase;
  final HasPracticeDataUsecase hasPracticeDataUsecase;

  List<BranchEntity> _branches = const <BranchEntity>[];

  Future<void> load(String memberId) async {
    emit(const RegisterPcLoading());
    final Either<Failure, List<BranchEntity>> result = await fetchBranchesUsecase(params: memberId);
    if (isClosed) {
      return;
    }
    result.fold((Failure f) => emit(RegisterPcLoadFailed(f)), (List<BranchEntity> b) {
      _branches = b;
      emit(RegisterPcReady(branches: b));
    });
  }

  /// True when this PC holds practice data, so the Owner must confirm its removal first.
  Future<bool> needsPracticeConfirmation() async {
    final Either<Failure, bool> r = await hasPracticeDataUsecase(params: const NoParams());
    return r.getOrElse(() => false);
  }

  Future<void> register({
    required String memberId,
    required String branchId,
    required String name,
  }) async {
    if (state is RegisterPcBusy) {
      return;
    }
    emit(RegisterPcBusy(branches: _branches));
    final Either<Failure, DeviceRegistrationEntity> result = await registerDeviceUsecase(
      params: RegisterDeviceRequest(
        memberId: memberId,
        params: RegisterDeviceParams(branchId: branchId, name: name),
      ),
    );
    if (isClosed) {
      return;
    }
    result.fold(
      (Failure f) => emit(RegisterPcReady(branches: _branches, failure: f)),
      (DeviceRegistrationEntity r) => emit(RegisterPcDone(r)),
    );
  }
}
