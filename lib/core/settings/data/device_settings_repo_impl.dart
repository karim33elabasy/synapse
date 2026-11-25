import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/core/settings/data/device_settings_datasource.dart';
import 'package:synapse/core/settings/domain/device_settings_repo.dart';
import 'package:synapse/core/settings/domain/effects_setting.dart';
import 'package:synapse/core/settings/domain/theme_mode_setting.dart';

class DeviceSettingsRepoImpl with RepoExecutor implements DeviceSettingsRepo {
  const DeviceSettingsRepoImpl({required this.datasource});

  final MainDeviceSettingsDatasource datasource;

  @override
  Stream<Either<Failure, ThemeModeSetting>> watchThemeMode() =>
      executeStream(datasource.watchThemeMode);

  @override
  Future<Either<Failure, void>> setThemeMode({required ThemeModeSetting mode}) {
    return execute(() => datasource.setThemeMode(mode: mode));
  }

  @override
  Stream<Either<Failure, int?>> watchDisplaySize() => executeStream(datasource.watchDisplaySize);

  @override
  Future<Either<Failure, void>> setDisplaySize({required int? percent}) {
    return execute(() => datasource.setDisplaySize(percent: percent));
  }

  @override
  Stream<Either<Failure, EffectsSetting>> watchEffectsSetting() =>
      executeStream(datasource.watchEffectsSetting);

  @override
  Future<Either<Failure, void>> setEffectsSetting({required EffectsSetting setting}) {
    return execute(() => datasource.setEffectsSetting(setting: setting));
  }

  @override
  Stream<Either<Failure, bool>> watchReduceMotion() => executeStream(datasource.watchReduceMotion);

  @override
  Future<Either<Failure, void>> setReduceMotion({required bool value}) {
    return execute(() => datasource.setReduceMotion(value: value));
  }

  @override
  Stream<Either<Failure, AutoEffects?>> watchAutoEffects() =>
      executeStream(datasource.watchAutoEffects);

  @override
  Future<Either<Failure, void>> saveAutoEffects({required AutoEffects auto}) {
    return execute(() => datasource.saveAutoEffects(auto: auto));
  }
}
