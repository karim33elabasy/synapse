import 'package:dartz/dartz.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/patients/domain/entities/patient_entity.dart';
import 'package:synapse/features/patients/domain/params/register_patient_params.dart';
import 'package:synapse/features/patients/domain/params/update_patient_params.dart';
import 'package:synapse/features/patients/domain/usecases/register_patient_usecase.dart';
import 'package:synapse/features/patients/domain/usecases/update_patient_usecase.dart';

abstract class PatientState {
  const PatientState();
}

class InitialPatientState extends PatientState {
  const InitialPatientState();
}

class LoadingPatientState extends PatientState {
  const LoadingPatientState();
}

class SuccessRegisterPatientState extends PatientState {
  const SuccessRegisterPatientState(this.patient);

  final PatientEntity patient;
}

class SuccessUpdatePatientState extends PatientState {
  const SuccessUpdatePatientState(this.patient);

  final PatientEntity patient;
}

class FailurePatientState extends PatientState {
  const FailurePatientState(this.failure);

  final Failure failure;
}

/// One-shot patient actions: register and update.
class PatientCubit extends Cubit<PatientState> {
  PatientCubit({
    required this.registerPatientUsecase,
    required this.updatePatientUsecase,
  }) : super(const InitialPatientState());

  final RegisterPatientUsecase registerPatientUsecase;
  final UpdatePatientUsecase updatePatientUsecase;

  /// A second call while one is running is ignored, so a double press on Save
  /// creates exactly one patient.
  Future<void> register(RegisterPatientParams params) async {
    if (state is LoadingPatientState) {
      return;
    }
    emit(const LoadingPatientState());
    final Either<Failure, PatientEntity> result = await registerPatientUsecase(
      params: params,
    );
    if (isClosed) {
      return;
    }
    result.fold(
      (Failure failure) => emit(FailurePatientState(failure)),
      (PatientEntity patient) => emit(SuccessRegisterPatientState(patient)),
    );
  }

  Future<void> update(UpdatePatientParams params) async {
    if (state is LoadingPatientState) {
      return;
    }
    emit(const LoadingPatientState());
    final Either<Failure, PatientEntity> result = await updatePatientUsecase(
      params: params,
    );
    if (isClosed) {
      return;
    }
    result.fold(
      (Failure failure) => emit(FailurePatientState(failure)),
      (PatientEntity patient) => emit(SuccessUpdatePatientState(patient)),
    );
  }
}
