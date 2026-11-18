import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/utils/search_normalizer.dart';
import 'package:synapse/features/patients/domain/entities/patient_filter.dart';
import 'package:synapse/features/patients/domain/repo/patient_filter_repo.dart';

class WatchFilteredPatientsParams {
  const WatchFilteredPatientsParams({
    required this.filter,
    this.query = '',
    this.sort = PatientSort.recent,
    this.limit = 50,
  });

  final PatientFilter filter;

  /// Exactly as typed; normalised here.
  final String query;
  final PatientSort sort;
  final int limit;
}

class WatchFilteredPatientsUsecase
    extends StreamUsecase<FilteredPatients, WatchFilteredPatientsParams> {
  const WatchFilteredPatientsUsecase({required this.repo});

  final PatientFilterRepo repo;

  @override
  Stream<Either<Failure, FilteredPatients>> call({required WatchFilteredPatientsParams params}) {
    return repo.watchFiltered(
      filter: params.filter,
      query: SearchNormalizer.normalize(params.query),
      sort: params.sort,
      limit: params.limit,
    );
  }
}

class LoadPatientFilterOptionsUsecase extends MainUsecase<PatientFilterOptions, NoParams> {
  const LoadPatientFilterOptionsUsecase({required this.repo});

  final PatientFilterRepo repo;

  @override
  Future<Either<Failure, PatientFilterOptions>> call({required NoParams params}) {
    return repo.loadOptions();
  }
}

class WatchSavedPatientViewsUsecase extends StreamUsecase<List<SavedPatientView>, NoParams> {
  const WatchSavedPatientViewsUsecase({required this.repo});

  final PatientFilterRepo repo;

  @override
  Stream<Either<Failure, List<SavedPatientView>>> call({required NoParams params}) {
    return repo.watchSavedViews();
  }
}

/// Replaces this PC's saved views (the save dialog checks the name first).
class SavePatientViewsUsecase extends MainUsecase<Unit, List<SavedPatientView>> {
  const SavePatientViewsUsecase({required this.repo});

  final PatientFilterRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required List<SavedPatientView> params}) {
    return repo.saveViews(params);
  }
}
