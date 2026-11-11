import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/dev_gallery/domain/repo/sample_data_repo.dart';

class LoadSamplePatientsUsecase extends MainUsecase<int, int> {
  const LoadSamplePatientsUsecase({required this.repo});

  final SampleDataRepo repo;

  @override
  Future<Either<Failure, int>> call({required int params}) =>
      repo.loadSamplePatients(count: params);
}

class ClearSamplePatientsUsecase extends MainUsecase<int, NoParams> {
  const ClearSamplePatientsUsecase({required this.repo});

  final SampleDataRepo repo;

  @override
  Future<Either<Failure, int>> call({required NoParams params}) => repo.clearSamplePatients();
}
