import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/country_profile.dart';
import 'package:synapse/core/region/national_id_check.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/patients/domain/entities/patient_entity.dart';
import 'package:synapse/features/patients/domain/params/register_patient_params.dart';
import 'package:synapse/features/patients/domain/repo/patients_repo.dart';
import 'package:synapse/features/patients/domain/validators/patient_validators.dart';

/// Quick registration: name and phone only. Nothing is written when a rule fails.
class RegisterPatientUsecase extends MainUsecase<PatientEntity, RegisterPatientParams> {
  const RegisterPatientUsecase({required this.repo, this.idPolicy});

  final PatientsRepo repo;

  /// The clinic's ID rule and policy, read at the time of the call; null checks nothing.
  final ({NationalIdRule rule, NationalIdMode mode}) Function()? idPolicy;

  @override
  Future<Either<Failure, PatientEntity>> call({required RegisterPatientParams params}) async {
    ValidationFailure? problem =
        PatientValidators.name(params.fullName) ?? PatientValidators.phone(params.phoneInput);
    problem ??= _nationalId(params.nationalId);
    if (problem != null) {
      return Left<Failure, PatientEntity>(problem);
    }
    return repo.registerPatient(params: params);
  }

  /// Required: a valid number must be typed. Optional (strict): a typed number must be valid. Warn only and off let
  /// it through.
  ValidationFailure? _nationalId(String? raw) {
    final policy = idPolicy?.call();
    if (policy == null) {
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
    return policy.mode == NationalIdMode.strict || policy.mode == NationalIdMode.required
        ? const ValidationFailure(
            field: PatientFields.nationalId,
            messageKey: PatientsStrings.nationalIdBad,
          )
        : null;
  }
}
