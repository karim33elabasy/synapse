import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:synapse/core/utils/app_logger.dart';

/// This build's version, read once at start from the app itself.
///
/// The one place a release changes is `version: X.Y.Z+N` in `pubspec.yaml`: Flutter writes it (or
/// `--build-name` / `--build-number`) into every build (the Windows exe's version resource, the
/// Android and Apple manifests, `version.json` on Linux and the web), and [load] reads it back.
/// Everything that sends or compares the version (the `x-synapse-version` header, the app gate,
/// device registration, the update gate, This PC, the rail) reads [current].
abstract final class AppVersion {
  static final RegExp _shape = RegExp(r'^\d{1,4}\.\d{1,4}\.\d{1,6}$');

  static String _current = '0.0.0';
  static String _build = '';

  /// `X.Y.Z` of this build. `0.0.0` until [load] ran (or if the build carries no version).
  static String get current => _current;

  /// The build number after the `+`, or empty.
  static String get build => _build;

  /// Reads the version written into this build. Called once in `main()` before anything sends it.
  static Future<void> load() async {
    try {
      final PackageInfo info = await PackageInfo.fromPlatform();
      _set(info.version, info.buildNumber);
    } on Object catch (e) {
      // Type only: the version stays 0.0.0 and the server's gate decides.
      AppLogger.error('app version unreadable: ${e.runtimeType}');
    }
  }

  static void _set(String version, String build) {
    final String v = version.trim();
    if (_shape.hasMatch(v)) {
      _current = v;
      _build = build.trim();
    }
  }

  /// Tests: use [version] (and [build]) as this build's.
  @visibleForTesting
  static void debugSet(String version, {String build = ''}) => _set(version, build);
}
