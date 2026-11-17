import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/patients/domain/usecases/family_usecases.dart';

sealed class SetGuardianState extends Equatable {
  const SetGuardianState();
  @override
  List<Object?> get props => <Object?>[];
}

class IdleSetGuardianState extends SetGuardianState {
  const IdleSetGuardianState();
}

class SavingSetGuardianState extends SetGuardianState {
  const SavingSetGuardianState();
}

class DoneSetGuardianState extends SetGuardianState {
  const DoneSetGuardianState();
}

class FailureSetGuardianState extends SetGuardianState {
  const FailureSetGuardianState(this.failure);
  final Failure failure;
  @override
  List<Object?> get props => <Object?>[failure];
}

/// Saves the guardian (a linked contact or free-text name + phone) of a patient.
class SetGuardianCubit extends Cubit<SetGuardianState> {
  SetGuardianCubit({required this.setGuardianUsecase}) : super(const IdleSetGuardianState());

  final SetGuardianUsecase setGuardianUsecase;

  Future<void> save(SetGuardianParams params) async {
    if (state is SavingSetGuardianState) {
      return;
    }
    emit(const SavingSetGuardianState());
    final Either<Failure, Unit> result = await setGuardianUsecase(params: params);
    if (isClosed) {
      return;
    }
    emit(
      result.fold((Failure f) => FailureSetGuardianState(f), (_) => const DoneSetGuardianState()),
    );
  }
}
