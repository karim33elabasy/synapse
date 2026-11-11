import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/settings/domain/theme_mode_setting.dart';

/// Preferences kept on this device only.
abstract class DeviceSettingsRepo {
  /// Live appearance choice. Light when nothing is stored.
  Stream<Either<Failure, ThemeModeSetting>> watchThemeMode();

  /// Remember the appearance choice.
  Future<Either<Failure, void>> setThemeMode({required ThemeModeSetting mode});
}
