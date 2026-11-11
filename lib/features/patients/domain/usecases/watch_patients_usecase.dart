import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/utils/search_normalizer.dart';
import 'package:synapse/features/patients/domain/entities/patient_summary_entity.dart';
import 'package:synapse/features/patients/domain/repo/patients_repo.dart';

class WatchPatientsParams {
  const WatchPatientsParams({this.query = '', this.limit = 50});

  /// Exactly as typed; normalised here.
  final String query;
  final int limit;
}

class WatchPatientsUsecase
    extends StreamUsecase<List<PatientSummaryEntity>, WatchPatientsParams> {
  const WatchPatientsUsecase({required this.repo});

  final PatientsRepo repo;

  @override
  Stream<Either<Failure, List<PatientSummaryEntity>>> call({
    required WatchPatientsParams params,
  }) {
    return repo.watchPatients(
      query: SearchNormalizer.normalize(params.query),
      limit: params.limit,
    );
  }
}
