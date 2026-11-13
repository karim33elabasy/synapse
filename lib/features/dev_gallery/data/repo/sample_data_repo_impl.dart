import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/features/dev_gallery/data/datasources/sample_data_datasource.dart';
import 'package:synapse/features/dev_gallery/data/datasources/test_clinic_datasource.dart';
import 'package:synapse/features/dev_gallery/domain/repo/sample_data_repo.dart';
import 'package:synapse/features/dev_gallery/domain/test_clinic_result.dart';

class SampleDataRepoImpl with RepoExecutor implements SampleDataRepo {
  const SampleDataRepoImpl({required this.datasource, this.testClinic});

  final MainSampleDataDatasource datasource;

  /// Null where the app's data sources are not available (tests of the gallery alone).
  final TestClinicDatasource? testClinic;

  @override
  Future<Either<Failure, TestClinicResult>> fillTestClinic() =>
      execute(() => testClinic == null ? throw const NotFoundFailure() : testClinic!.fill());

  @override
  Future<Either<Failure, int>> loadSamplePatients({required int count}) {
    return execute(() => datasource.load(count: count));
  }

  @override
  Future<Either<Failure, int>> clearSamplePatients() => execute(datasource.clear);
}
