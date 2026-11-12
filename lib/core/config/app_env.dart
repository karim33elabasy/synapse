/// Build-time configuration, passed with `--dart-define-from-file=env/<name>.json`.
/// Holds only public values (project URL, anon key, sync URL). No secret ever goes here
/// (docs/SUPABASE.md §3).
class AppEnv {
  const AppEnv._();

  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const String supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
  static const String powerSyncUrl = String.fromEnvironment('POWERSYNC_URL');

  /// Sent to the server at registration and on each connect (`devices.app_version`).
  static const String appVersion = String.fromEnvironment('APP_VERSION', defaultValue: '0.2.0');

  /// True when the server URL and key were provided at build time. `POWERSYNC_URL` is not
  /// required yet: sign-in and PC registration work without sync; it is needed from the sync
  /// story on ([isSyncConfigured]).
  static bool get isConfigured => supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;

  static bool get isSyncConfigured => isConfigured && powerSyncUrl.isNotEmpty;
}
