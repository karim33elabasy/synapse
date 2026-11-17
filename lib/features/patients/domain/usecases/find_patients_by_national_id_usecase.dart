import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/national_id_check.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/patients/domain/entities/patient_summary_entity.dart';
import 'package:synapse/features/patients/domain/repo/patients_repo.dart';

class FindByNationalIdParams {
  const FindByNationalIdParams({required this.nationalId, this.exceptPatientId});

  /// As typed.
  final String nationalId;
  final String? exceptPatientId;
}

/// People already registered with this national ID. Empty input gives an empty list.
class FindPatientsByNationalIdUsecase
    extends MainUsecase<List<PatientSummaryEntity>, FindByNationalIdParams> {
  const FindPatientsByNationalIdUsecase({required this.repo});

  final PatientsRepo repo;

  @override
  Future<Either<Failure, List<PatientSummaryEntity>>> call({
    required FindByNationalIdParams params,
  }) async {
    final String key = NationalIdCheck.normalise(params.nationalId);
    if (key.isEmpty) {
      return const Right<Failure, List<PatientSummaryEntity>>(<PatientSummaryEntity>[]);
    }
    return repo.findByNationalId(nationalId: key, exceptPatientId: params.exceptPatientId);
  }
}
