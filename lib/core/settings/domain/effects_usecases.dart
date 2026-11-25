import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/settings/domain/device_settings_repo.dart';
import 'package:synapse/core/settings/domain/effects_setting.dart';
import 'package:synapse/core/usecases/main_usecase.dart';

/// Live "Visual effects" choice of this PC.
class WatchEffectsSettingUsecase extends StreamUsecase<EffectsSetting, NoParams> {
  const WatchEffectsSettingUsecase({required this.repo});

  final DeviceSettingsRepo repo;

  @override
  Stream<Either<Failure, EffectsSetting>> call({required NoParams params}) =>
      repo.watchEffectsSetting();
}

class SetEffectsSettingUsecase extends MainUsecase<void, EffectsSetting> {
  const SetEffectsSettingUsecase({required this.repo});

  final DeviceSettingsRepo repo;

  @override
  Future<Either<Failure, void>> call({required EffectsSetting params}) =>
      repo.setEffectsSetting(setting: params);
}

/// Live "Reduce motion" switch of this PC.
class WatchReduceMotionUsecase extends StreamUsecase<bool, NoParams> {
  const WatchReduceMotionUsecase({required this.repo});

  final DeviceSettingsRepo repo;

  @override
  Stream<Either<Failure, bool>> call({required NoParams params}) => repo.watchReduceMotion();
}

class SetReduceMotionUsecase extends MainUsecase<void, bool> {
  const SetReduceMotionUsecase({required this.repo});

  final DeviceSettingsRepo repo;

  @override
  Future<Either<Failure, void>> call({required bool params}) => repo.setReduceMotion(value: params);
}

/// What Automatic learned about this PC (null while it never stepped down).
class WatchAutoEffectsUsecase extends StreamUsecase<AutoEffects?, NoParams> {
  const WatchAutoEffectsUsecase({required this.repo});

  final DeviceSettingsRepo repo;

  @override
  Stream<Either<Failure, AutoEffects?>> call({required NoParams params}) => repo.watchAutoEffects();
}

class SaveAutoEffectsUsecase extends MainUsecase<void, AutoEffects> {
  const SaveAutoEffectsUsecase({required this.repo});

  final DeviceSettingsRepo repo;

  @override
  Future<Either<Failure, void>> call({required AutoEffects params}) =>
      repo.saveAutoEffects(auto: params);
}
