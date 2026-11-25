import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/settings/domain/effects_setting.dart';
import 'package:synapse/core/settings/domain/theme_mode_setting.dart';

/// Preferences kept on this device only.
abstract class DeviceSettingsRepo {
  /// Live appearance choice. Dark when nothing is stored (specs/020, decision 1).
  Stream<Either<Failure, ThemeModeSetting>> watchThemeMode();

  /// Remember the appearance choice.
  Future<Either<Failure, void>> setThemeMode({required ThemeModeSetting mode});

  /// Live display size of this PC in percent; null while none was chosen.
  Stream<Either<Failure, int?>> watchDisplaySize();

  /// Remember the display size; null goes back to this PC's default size.
  Future<Either<Failure, void>> setDisplaySize({required int? percent});

  /// Live "Visual effects" choice of this PC; Automatic when nothing is stored.
  Stream<Either<Failure, EffectsSetting>> watchEffectsSetting();

  Future<Either<Failure, void>> setEffectsSetting({required EffectsSetting setting});

  /// Live "Reduce motion" switch of this PC; off when nothing is stored.
  Stream<Either<Failure, bool>> watchReduceMotion();

  Future<Either<Failure, void>> setReduceMotion({required bool value});

  /// What Automatic learned about this PC; null while it never stepped down.
  Stream<Either<Failure, AutoEffects?>> watchAutoEffects();

  /// Written by the governor only; never touches the hand choice.
  Future<Either<Failure, void>> saveAutoEffects({required AutoEffects auto});
}
