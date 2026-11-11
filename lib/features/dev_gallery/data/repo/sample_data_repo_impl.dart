import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/features/dev_gallery/data/datasources/sample_data_datasource.dart';
import 'package:synapse/features/dev_gallery/domain/repo/sample_data_repo.dart';

class SampleDataRepoImpl with RepoExecutor implements SampleDataRepo {
  const SampleDataRepoImpl({required this.datasource});

  final MainSampleDataDatasource datasource;

  @override
  Future<Either<Failure, int>> loadSamplePatients({required int count}) {
    return execute(() => datasource.load(count: count));
  }

  @override
  Future<Either<Failure, int>> clearSamplePatients() => execute(datasource.clear);
}
