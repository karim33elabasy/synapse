import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/catalog/domain/entities/department_entity.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';
import 'package:synapse/features/catalog/domain/params/apply_preset_params.dart';

abstract class CatalogRepo {
  /// The clinic's active specialties, live.
  Stream<Either<Failure, List<DepartmentEntity>>> watchDepartments();

  /// The services that match the filters, live (the query is already normalised).
  Stream<Either<Failure, List<ServiceEntity>>> watchServices({
    String query = '',
    String? departmentId,
    bool onlyNeedingPrice = false,
    bool includeInactive = false,
  });

  /// How many active services still need a price, live.
  Stream<Either<Failure, int>> watchNeedingPriceCount();

  /// Adds the chosen specialties and services (one transaction, nothing twice).
  Future<Either<Failure, Unit>> applyPreset({required ApplyPresetParams params});
}
