import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/settings/domain/device_settings_repo.dart';
import 'package:synapse/core/settings/domain/theme_mode_setting.dart';
import 'package:synapse/core/usecases/main_usecase.dart';

class WatchThemeModeUsecase extends StreamUsecase<ThemeModeSetting, NoParams> {
  const WatchThemeModeUsecase({required this.repo});

  final DeviceSettingsRepo repo;

  @override
  Stream<Either<Failure, ThemeModeSetting>> call({required NoParams params}) =>
      repo.watchThemeMode();
}

class SetThemeModeUsecase extends MainUsecase<void, ThemeModeSetting> {
  const SetThemeModeUsecase({required this.repo});

  final DeviceSettingsRepo repo;

  @override
  Future<Either<Failure, void>> call({required ThemeModeSetting params}) =>
      repo.setThemeMode(mode: params);
}
