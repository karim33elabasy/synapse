import 'package:get_it/get_it.dart';
import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/auth/temporary_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/database_opener.dart';
import 'package:synapse/core/settings/data/device_settings_datasource.dart';
import 'package:synapse/core/settings/data/device_settings_repo_impl.dart';
import 'package:synapse/core/settings/domain/device_settings_repo.dart';
import 'package:synapse/core/settings/domain/theme_usecases.dart';
import 'package:synapse/core/utils/app_logger.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/utils/secure_store.dart';

final GetIt getIt = GetIt.instance;

/// Registers every dependency once, in the order set by docs/ARCHITECTURE.md section 5.
/// Registered by abstract type; `getIt` is read only in the composition root.
Future<void> setupLocator() async {
  AppLogger.init();

  // ========================= Core =========================
  getIt.registerLazySingleton<ClockService>(() => const SystemClockService());

  // ===================== Secure storage ===================
  getIt.registerLazySingleton<SecureStore>(() => const FlutterSecureStore());

  // ======================== Auth ==========================
  getIt.registerLazySingleton<CurrentIdentity>(() => const TemporaryIdentity());

  // ====================== Database ========================
  final AppDatabase database = await DatabaseOpener.openDefault(
    secureStore: getIt(),
    identity: getIt(),
    clock: getIt(),
  );
  getIt.registerSingleton<AppDatabase>(database);

  // ===================== Data sources =====================
  getIt.registerLazySingleton<MainDeviceSettingsDatasource>(
    () => LocalDeviceSettingsDatasource(db: getIt()),
  );

  // ====================== Repositories ====================
  getIt.registerLazySingleton<DeviceSettingsRepo>(
    () => DeviceSettingsRepoImpl(datasource: getIt()),
  );

  // ======================= Use cases ======================
  // Settings
  getIt.registerLazySingleton(() => WatchThemeModeUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SetThemeModeUsecase(repo: getIt()));
}
