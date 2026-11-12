import 'package:get_it/get_it.dart';
import 'package:synapse/core/alerts/data/alerts_repo_impl.dart';
import 'package:synapse/core/alerts/data/alerts_service.dart';
import 'package:synapse/core/alerts/domain/alerts_repo.dart';
import 'package:synapse/core/alerts/domain/alerts_usecases.dart';
import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/auth/data/device_datasource.dart';
import 'package:synapse/core/auth/data/device_remote.dart';
import 'package:synapse/core/auth/data/device_repo_impl.dart';
import 'package:synapse/core/auth/data/member_session_pool.dart';
import 'package:synapse/core/auth/data/session_datasource.dart';
import 'package:synapse/core/auth/data/session_identity.dart';
import 'package:synapse/core/auth/data/session_remote.dart';
import 'package:synapse/core/auth/data/session_repo_impl.dart';
import 'package:synapse/core/auth/domain/repo/device_repo.dart';
import 'package:synapse/core/auth/domain/repo/session_repo.dart';
import 'package:synapse/core/auth/domain/usecases/device_usecases.dart';
import 'package:synapse/core/auth/domain/usecases/session_usecases.dart';
import 'package:synapse/core/auth/manager/registration_gate.dart';
import 'package:synapse/core/auth/temporary_identity.dart';
import 'package:synapse/core/config/app_env.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/database_opener.dart';
import 'package:synapse/core/settings/data/device_settings_datasource.dart';
import 'package:synapse/core/settings/data/device_settings_repo_impl.dart';
import 'package:synapse/core/settings/domain/device_settings_repo.dart';
import 'package:synapse/core/settings/domain/theme_usecases.dart';
import 'package:synapse/core/utils/app_logger.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/utils/numbering_service.dart';
import 'package:synapse/core/utils/secure_store.dart';
import 'package:synapse/features/dev_gallery/data/datasources/sample_data_datasource.dart';
import 'package:synapse/features/dev_gallery/data/repo/sample_data_repo_impl.dart';
import 'package:synapse/features/dev_gallery/domain/repo/sample_data_repo.dart';
import 'package:synapse/features/dev_gallery/domain/usecases/sample_data_usecases.dart';
import 'package:synapse/features/patients/data/datasources/local_patients_datasource.dart';
import 'package:synapse/features/patients/data/datasources/main_patients_datasource.dart';
import 'package:synapse/features/patients/data/repo/patients_repo_impl.dart';
import 'package:synapse/features/patients/domain/repo/patients_repo.dart';
import 'package:synapse/features/patients/domain/usecases/find_patients_by_phone_usecase.dart';
import 'package:synapse/features/patients/domain/usecases/register_patient_usecase.dart';
import 'package:synapse/features/patients/domain/usecases/update_patient_usecase.dart';
import 'package:synapse/features/patients/domain/usecases/watch_patient_usecases.dart';
import 'package:synapse/features/patients/domain/usecases/watch_patients_usecase.dart';

final GetIt getIt = GetIt.instance;

/// Opens the database and registers every dependency. Called once in `main`.
/// Throws `StorageLockedException` when the database cannot be opened with its key.
Future<void> setupLocator() async {
  AppLogger.init();
  const ClockService clock = SystemClockService();
  // Until the lock screen gates the app (tasks T050) an unregistered PC still works on
  // slice 001's practice identity; a registered PC uses its real clinic, branch and device.
  final SessionIdentity identity = SessionIdentity(practiceFallback: const TemporaryIdentity());
  const SecureStore secureStore = FlutterSecureStore();
  final AppDatabase database = await DatabaseOpener.openDefault(
    secureStore: secureStore,
    identity: identity,
    clock: clock,
  );
  await identity.attachDatabase(database);
  registerDependencies(
    database: database,
    clock: clock,
    identity: identity,
    secureStore: secureStore,
  );
  if (AppEnv.isConfigured) {
    await getIt<MemberSessionPool>().restoreAll();
  }
  await getIt<RegistrationGate>().start();
  await getIt<NumberingService>().reconcile();
}

/// Registers everything by abstract type, in the order of docs/ARCHITECTURE.md section 5.
/// `getIt` is read only in the composition root (app providers and route builders).
/// Tests call this with a temporary database.
void registerDependencies({
  required AppDatabase database,
  required ClockService clock,
  required CurrentIdentity identity,
  SecureStore? secureStore,
}) {
  // ========================= Core =========================
  getIt.registerSingleton<ClockService>(clock);

  // ===================== Secure storage ===================
  if (secureStore != null) {
    getIt.registerSingleton<SecureStore>(secureStore);
  }

  // ================== Database and sync ===================
  getIt.registerSingleton<AppDatabase>(database);

  // ======================== Auth ==========================
  getIt.registerSingleton<MemberSessionPool>(
    MemberSessionPool(
      secureStore: secureStore ?? getIt<SecureStore>(),
      supabaseUrl: AppEnv.supabaseUrl,
      supabaseAnonKey: AppEnv.supabaseAnonKey,
    ),
  );
  getIt.registerSingleton<CurrentIdentity>(identity);
  if (identity is SessionIdentity) {
    getIt.registerSingleton<SessionIdentity>(identity);
  }
  getIt.registerLazySingleton<NumberingService>(
    () => NumberingService(db: getIt(), identity: getIt()),
  );

  getIt.registerLazySingleton<RegistrationGate>(
    () => RegistrationGate(watchRegistrationUsecase: getIt()),
  );

  // ===================== Data sources =====================
  getIt.registerLazySingleton<MainDeviceDatasource>(() => LocalDeviceDatasource(db: getIt()));
  getIt.registerLazySingleton<DeviceRemote>(() => SupabaseDeviceRemote(pool: getIt()));
  getIt.registerLazySingleton<MainSessionDatasource>(
    () => LocalSessionDatasource(db: getIt(), clock: getIt()),
  );
  getIt.registerLazySingleton<SessionRemote>(() => SupabaseSessionRemote(pool: getIt()));
  getIt.registerLazySingleton<MainDeviceSettingsDatasource>(
    () => LocalDeviceSettingsDatasource(db: getIt()),
  );
  getIt.registerLazySingleton<AlertsService>(LocalNotificationsAlertsService.new);
  getIt.registerLazySingleton<MainSampleDataDatasource>(
    () => LocalSampleDataDatasource(db: getIt()),
  );
  getIt.registerLazySingleton<MainPatientsDatasource>(
    () =>
        LocalPatientsDatasource(db: getIt(), identity: getIt(), clock: getIt(), numbering: getIt()),
  );

  // ====================== Repositories ====================
  getIt.registerLazySingleton<DeviceSettingsRepo>(
    () => DeviceSettingsRepoImpl(datasource: getIt()),
  );
  getIt.registerLazySingleton<DeviceRepo>(
    () => DeviceRepoImpl(local: getIt(), remote: getIt(), clock: getIt()),
  );
  getIt.registerLazySingleton<SessionRepo>(
    () => SessionRepoImpl(local: getIt(), remote: getIt(), identity: getIt<SessionIdentity>()),
  );
  getIt.registerLazySingleton<PatientsRepo>(() => PatientsRepoImpl(datasource: getIt()));
  getIt.registerLazySingleton<AlertsRepo>(() => AlertsRepoImpl(service: getIt()));
  getIt.registerLazySingleton<SampleDataRepo>(() => SampleDataRepoImpl(datasource: getIt()));

  // ======================= Use cases ======================
  // Auth and devices
  getIt.registerLazySingleton(() => WatchRegistrationUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => FetchBranchesUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => RegisterDeviceUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => HasPracticeDataUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SignInUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => DiscardSignInUsecase(repo: getIt()));
  // Settings
  getIt.registerLazySingleton(() => WatchThemeModeUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SetThemeModeUsecase(repo: getIt()));
  // Alerts
  getIt.registerLazySingleton(() => WatchAlertsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => RaiseAlertUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => MarkAlertsReadUsecase(repo: getIt()));
  // Sample data (development tools)
  getIt.registerLazySingleton(() => LoadSamplePatientsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => ClearSamplePatientsUsecase(repo: getIt()));
  // Patients
  getIt.registerLazySingleton(() => WatchPatientsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchPatientUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchFamilyMembersUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchPatientHistoryUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => FindPatientsByPhoneUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => RegisterPatientUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => UpdatePatientUsecase(repo: getIt(), clock: getIt()));
}
