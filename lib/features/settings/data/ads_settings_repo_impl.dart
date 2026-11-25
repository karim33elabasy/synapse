import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/features/settings/data/ads_settings_datasource.dart';
import 'package:synapse/features/settings/domain/entities/ads_settings.dart';
import 'package:synapse/features/settings/domain/repo/ads_settings_repo.dart';

class AdsSettingsRepoImpl with RepoExecutor implements AdsSettingsRepo {
  const AdsSettingsRepoImpl({required this.local});

  final LocalAdsSettingsDatasource local;

  @override
  Stream<Either<Failure, AdsSettings?>> watch() => executeStream(local.watch);

  @override
  Future<Either<Failure, Unit>> setSendOutcomes({required String id, required bool on}) =>
      execute(() async {
        await local.setSendOutcomes(id, on: on);
        return unit;
      });
}
