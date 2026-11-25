import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/tags/domain/entities/engagement_settings.dart';

/// Settings › Temperature (specs/016 T042): the clinic's thresholds on this PC. Saving writes the
/// synced row, which uploads through `merge_row`; the server then recomputes the temperatures.
abstract class TemperatureSettingsRepo {
  /// The clinic's thresholds; the defaults until its row has synced.
  Stream<Either<Failure, EngagementSettings>> watch();

  /// How many people would be hot, warm and cold with [settings], worked out on this PC.
  Future<Either<Failure, TemperatureCounts>> preview({required EngagementSettings settings});

  Future<Either<Failure, Unit>> save({required EngagementSettings settings});

  /// The clinic's AI rating switch under the platform (owner's decision 2026-11-25).
  Stream<Either<Failure, AiRatingSwitch>> watchAi();

  Future<Either<Failure, Unit>> saveAi({required bool on});
}
