import 'package:flutter/foundation.dart';
import 'package:synapse/core/config/app_version.dart';

/// Build-time configuration. Every value here is PUBLIC: the project URL, the publishable key
/// (`sb_publishable_…`) and the sync URL are inside every copy of the app anyway, and the data is
/// protected by the database's rules (RLS) and permissions, not by hiding them. No secret ever goes
/// here (never the service_role key) (docs/SUPABASE.md §3).
///
/// The defaults are the clinic project, so a plain `flutter run` / `flutter build` works on every
/// platform. `--dart-define-from-file=env/<name>.json` still overrides them (another project, a
/// test server).
class AppEnv {
  const AppEnv._();

  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://cusbnavrvygblecvqlcj.supabase.co',
  );
  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'sb_publishable_EIR0Ifbi9qHL25GDS991fA_XZiUoBGE',
  );
  static const String powerSyncUrl = String.fromEnvironment(
    'POWERSYNC_URL',
    defaultValue: 'https://6af57b1cad4a50bf9ce248b6.powersync.journeyapps.com',
  );

  /// This build's version (`version:` in pubspec.yaml, read from the build at start: [AppVersion]).
  /// Sent to the server at registration and on each connect (`devices.app_version`).
  static String get appVersion => AppVersion.current;

  /// The platform the server's version gate knows: windows, android, macos, linux or ios.
  static String get platformName => kIsWeb ? 'web' : _nativePlatformName;

  static String get _nativePlatformName => switch (defaultTargetPlatform) {
    TargetPlatform.windows => 'windows',
    TargetPlatform.android => 'android',
    TargetPlatform.macOS => 'macos',
    TargetPlatform.linux => 'linux',
    TargetPlatform.iOS => 'ios',
    TargetPlatform.fuchsia => 'linux',
  };

  /// Sent with every request to the server (migration 20270512010000_app_version_gate): the server refuses
  /// writes from a version below the minimum the owner set (`app_version_unsupported`), keeping them queued here.
  static Map<String, String> get requestHeaders => <String, String>{
    'x-synapse-version': appVersion,
    'x-synapse-platform': platformName,
    'x-synapse-source': installSource,
  };

  /// Where this copy was installed from as the app itself reads it (store, direct, sideload or unknown), set once at
  /// start before any client is made (migration 20270512010100). The server prefers what the lease function recorded.
  static String installSource = 'unknown';

  /// True when the server URL and key were provided at build time. `POWERSYNC_URL` is not
  /// required yet: sign-in and PC registration work without sync; it is needed from the sync
  /// story on ([isSyncConfigured]).
  static bool get isConfigured => supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;

  static bool get isSyncConfigured => isConfigured && powerSyncUrl.isNotEmpty;
}
