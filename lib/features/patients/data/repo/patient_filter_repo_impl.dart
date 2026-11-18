import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/features/patients/data/datasources/local_patient_filter_datasource.dart';
import 'package:synapse/features/patients/domain/entities/patient_filter.dart';
import 'package:synapse/features/patients/domain/repo/patient_filter_repo.dart';

class PatientFilterRepoImpl with RepoExecutor implements PatientFilterRepo {
  const PatientFilterRepoImpl({required this.datasource});

  final MainPatientFilterDatasource datasource;

  @override
  Stream<Either<Failure, FilteredPatients>> watchFiltered({
    required PatientFilter filter,
    required String query,
    required PatientSort sort,
    int limit = 50,
  }) {
    return executeStream(
      () => datasource.watchFiltered(filter: filter, query: query, sort: sort, limit: limit),
    );
  }

  @override
  Future<Either<Failure, PatientFilterOptions>> loadOptions() => execute(datasource.loadOptions);

  @override
  Stream<Either<Failure, List<SavedPatientView>>> watchSavedViews() {
    return executeStream(datasource.watchSavedViews);
  }

  @override
  Future<Either<Failure, Unit>> saveViews(List<SavedPatientView> views) {
    return execute(() async {
      await datasource.saveViews(views);
      return unit;
    });
  }
}
