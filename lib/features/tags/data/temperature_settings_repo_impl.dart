import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/features/tags/data/local_temperature_settings_datasource.dart';
import 'package:synapse/features/tags/domain/entities/engagement_settings.dart';
import 'package:synapse/features/tags/domain/repo/temperature_settings_repo.dart';

class TemperatureSettingsRepoImpl with RepoExecutor implements TemperatureSettingsRepo {
  const TemperatureSettingsRepoImpl({required this.local});

  final LocalTemperatureSettingsDatasource local;

  @override
  Stream<Either<Failure, EngagementSettings>> watch() => executeStream(local.watch);

  @override
  Future<Either<Failure, TemperatureCounts>> preview({required EngagementSettings settings}) =>
      execute(() => local.preview(settings));

  @override
  Future<Either<Failure, Unit>> save({required EngagementSettings settings}) => execute(() async {
    await local.save(settings);
    return unit;
  });

  @override
  Stream<Either<Failure, AiRatingSwitch>> watchAi() => executeStream(local.watchAi);

  @override
  Future<Either<Failure, Unit>> saveAi({required bool on}) => execute(() async {
    await local.saveAi(on: on);
    return unit;
  });
}
