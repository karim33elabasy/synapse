import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/patients/domain/usecases/family_usecases.dart';

sealed class JoinFamilyState extends Equatable {
  const JoinFamilyState();
  @override
  List<Object?> get props => <Object?>[];
}

class IdleJoinFamilyState extends JoinFamilyState {
  const IdleJoinFamilyState();
}

class SavingJoinFamilyState extends JoinFamilyState {
  const SavingJoinFamilyState();
}

class DoneJoinFamilyState extends JoinFamilyState {
  const DoneJoinFamilyState();
}

class FailureJoinFamilyState extends JoinFamilyState {
  const FailureJoinFamilyState(this.failure);
  final Failure failure;
  @override
  List<Object?> get props => <Object?>[failure];
}

/// Links a patient to a relative's family.
class JoinFamilyCubit extends Cubit<JoinFamilyState> {
  JoinFamilyCubit({required this.joinFamilyUsecase}) : super(const IdleJoinFamilyState());

  final JoinFamilyUsecase joinFamilyUsecase;

  Future<void> join({required String patientId, required String relativeId, String? role}) async {
    if (state is SavingJoinFamilyState) {
      return;
    }
    emit(const SavingJoinFamilyState());
    final Either<Failure, Unit> result = await joinFamilyUsecase(
      params: JoinFamilyParams(patientId: patientId, relativeId: relativeId, role: role),
    );
    if (isClosed) {
      return;
    }
    emit(result.fold((Failure f) => FailureJoinFamilyState(f), (_) => const DoneJoinFamilyState()));
  }
}
