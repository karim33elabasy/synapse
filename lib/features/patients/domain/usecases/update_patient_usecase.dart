import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/patients/domain/entities/patient_entity.dart';
import 'package:synapse/features/patients/domain/params/update_patient_params.dart';
import 'package:synapse/features/patients/domain/repo/patients_repo.dart';
import 'package:synapse/features/patients/domain/validators/patient_validators.dart';

/// Edit a patient's basic details. Nothing is written when a rule fails.
class UpdatePatientUsecase
    extends MainUsecase<PatientEntity, UpdatePatientParams> {
  const UpdatePatientUsecase({required this.repo, required this.clock});

  final PatientsRepo repo;
  final ClockService clock;

  @override
  Future<Either<Failure, PatientEntity>> call({
    required UpdatePatientParams params,
  }) async {
    final DateTime now = clock.now();
    ValidationFailure? problem =
        PatientValidators.name(params.fullName) ??
        PatientValidators.phone(params.phoneInput) ??
        PatientValidators.phone2(params.phone2Input, params.phoneInput) ??
        PatientValidators.birthDate(params.birthDate, now) ??
        PatientValidators.age(params.ageYears) ??
        PatientValidators.area(params.area) ??
        PatientValidators.notes(params.notes);
    if (problem == null &&
        params.birthDate != null &&
        params.ageYears != null) {
      problem = const ValidationFailure(
        field: PatientFields.age,
        messageKey: 'patients.validation.age_or_birth_date',
      );
    }
    if (problem != null) {
      return Left<Failure, PatientEntity>(problem);
    }
    return repo.updatePatient(params: params);
  }
}
