import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/patients/domain/entities/patient_entity.dart';
import 'package:synapse/features/patients/domain/params/register_patient_params.dart';
import 'package:synapse/features/patients/domain/repo/patients_repo.dart';
import 'package:synapse/features/patients/domain/validators/patient_validators.dart';

/// Quick registration: name and phone only. Nothing is written when a rule fails.
class RegisterPatientUsecase
    extends MainUsecase<PatientEntity, RegisterPatientParams> {
  const RegisterPatientUsecase({required this.repo});

  final PatientsRepo repo;

  @override
  Future<Either<Failure, PatientEntity>> call({
    required RegisterPatientParams params,
  }) async {
    final ValidationFailure? problem =
        PatientValidators.name(params.fullName) ??
        PatientValidators.phone(params.phoneInput);
    if (problem != null) {
      return Left<Failure, PatientEntity>(problem);
    }
    return repo.registerPatient(params: params);
  }
}
