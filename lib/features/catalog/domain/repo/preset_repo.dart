import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/catalog/domain/entities/preset.dart';

abstract class PresetRepo {
  /// The bundled preset, read once.
  Future<Either<Failure, PresetCatalog>> loadPreset();
}
