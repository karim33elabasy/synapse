import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/catalog/domain/entities/preset.dart';
import 'package:synapse/features/catalog/domain/entities/preset_plan.dart';
import 'package:synapse/features/catalog/domain/entities/specialty_change.dart';

/// The catalog as the setup guide edits it (specs/012 US4, US5). Every write is local and synced.
abstract class CatalogSetupRepo {
  /// The clinic's departments (with working doctors) and its services and diagnoses, live.
  Stream<Either<Failure, PresetExisting>> watchSetup();

  /// Adds the specialty's department, services and diagnoses that are not there yet, and turns on
  /// its turned-off preset items (one transaction).
  Future<Either<Failure, SpecialtyChange>> tickSpecialty({
    required PresetCatalog preset,
    required String specialtyKey,
  });

  /// Turns the department's items off (used ones are kept, counted) and the department too when
  /// no doctor works in it.
  Future<Either<Failure, SpecialtyChange>> untickSpecialty({
    required PresetCatalog preset,
    required String departmentId,
  });

  /// Ticks a department the clinic named itself again: it and its items work again.
  Future<Either<Failure, SpecialtyChange>> turnOnDepartment(String departmentId);

  Future<Either<Failure, Unit>> renameItem({
    required String id,
    required String languageCode,
    required String name,
  });

  Future<Either<Failure, Unit>> setItemActive({required String id, required bool active});

  /// Returns the new diagnosis's id.
  Future<Either<Failure, String>> addDiagnosis({
    required String departmentId,
    required String languageCode,
    required String name,
  });

  /// Service id → how many branch and doctor prices it has, live.
  Stream<Either<Failure, Map<String, int>>> watchExceptionCounts();
}
