import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/patients/domain/entities/patient_filter.dart';

/// The filtered patient list, the filter choices and the views saved on this PC.
abstract class PatientFilterRepo {
  /// Live page of patients matching [filter] and [query] (already normalised), in [sort] order,
  /// with the number of all matches.
  Stream<Either<Failure, FilteredPatients>> watchFiltered({
    required PatientFilter filter,
    required String query,
    required PatientSort sort,
    int limit = 50,
  });

  Future<Either<Failure, PatientFilterOptions>> loadOptions();

  Stream<Either<Failure, List<SavedPatientView>>> watchSavedViews();

  /// Replaces the saved views of this PC.
  Future<Either<Failure, Unit>> saveViews(List<SavedPatientView> views);
}
