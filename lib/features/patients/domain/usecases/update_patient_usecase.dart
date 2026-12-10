import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/country_profile.dart';
import 'package:synapse/core/region/national_id_check.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/patients/domain/entities/patient_entity.dart';
import 'package:synapse/features/patients/domain/params/update_patient_params.dart';
import 'package:synapse/features/patients/domain/repo/patients_repo.dart';
import 'package:synapse/features/patients/domain/validators/patient_validators.dart';

/// Edit a patient's basic details. Nothing is written when a rule fails.
class UpdatePatientUsecase extends MainUsecase<PatientEntity, UpdatePatientParams> {
  const UpdatePatientUsecase({required this.repo, required this.clock, this.idPolicy});

  final PatientsRepo repo;
  final ClockService clock;

  /// The clinic's national ID rule and mode. Null skips the ID check (tests).
  final ({NationalIdRule rule, NationalIdMode mode}) Function()? idPolicy;

  @override
  Future<Either<Failure, PatientEntity>> call({required UpdatePatientParams params}) async {
    final DateTime now = clock.now();
    ValidationFailure? problem =
        PatientValidators.name(params.fullName) ??
        PatientValidators.phone(params.phoneInput) ??
        PatientValidators.phone2(params.phone2Input, params.phoneInput) ??
        PatientValidators.birthDate(params.birthDate, now) ??
        PatientValidators.age(params.ageYears) ??
        PatientValidators.area(params.area) ??
        PatientValidators.notes(params.notes) ??
        PatientValidators.email(params.email) ??
        _nationalId(params.nationalId);
    if (problem == null && params.birthDate != null && params.ageYears != null) {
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

  /// Strict mode blocks a bad ID; loose and off let it through (the form warns in loose). Required also
  /// blocks an empty ID, the same as at registration: a patient without a valid ID cannot be saved.
  ValidationFailure? _nationalId(String? raw) {
    final policy = idPolicy?.call();
    if (policy == null ||
        (policy.mode != NationalIdMode.strict && policy.mode != NationalIdMode.required)) {
      return null;
    }
    final NationalIdResult r = NationalIdCheck.check(raw ?? '', policy.rule, policy.mode);
    if (r is NationalIdOk) {
      return null;
    }
    if (r is NationalIdEmpty) {
      return policy.mode == NationalIdMode.required
          ? const ValidationFailure(
              field: PatientFields.nationalId,
              messageKey: PatientsStrings.nationalIdRequired,
            )
          : null;
    }
    return const ValidationFailure(
      field: PatientFields.nationalId,
      messageKey: PatientsStrings.nationalIdBad,
    );
  }
}
