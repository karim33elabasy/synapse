import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/automation/domain/entities/preset.dart';
import 'package:synapse/features/automation/domain/params/preset_params.dart';

/// The Synapse presets library, online only (specs/017 US7), for this clinic.
abstract class PresetsRepo {
  Future<Either<Failure, List<Preset>>> list();

  Future<Either<Failure, PresetPreview>> preview({required String presetId});

  Future<Either<Failure, PresetApplied>> apply({required String presetId});

  /// Returns the stored preset's version.
  Future<Either<Failure, int>> saveFromFlow({required SavePresetParams params});
}
