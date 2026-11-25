import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';

/// Logging for developers. Ids and exception types only: never names, phones,
/// diagnoses or amounts (docs/ARCHITECTURE.md section 12).
abstract class AppLogger {
  static final Logger _log = Logger('synapse');
  static bool _ready = false;

  /// The lowest level a library's logger (supabase, powersync, ...) may print in a debug build.
  /// supabase-dart logs whole sessions (access and refresh tokens, email) at FINEST, so nothing
  /// below INFO from a library reaches the console; our own `synapse` logger keeps every level.
  static const Level libraryLevel = Level.INFO;

  static void init() {
    if (_ready) {
      return;
    }
    _ready = true;
    hierarchicalLoggingEnabled = true;
    Logger.root.level = kDebugMode ? libraryLevel : Level.OFF;
    _log.level = kDebugMode ? Level.ALL : Level.OFF;
    Logger.root.onRecord.listen((LogRecord r) {
      debugPrint('${r.level.name} ${r.loggerName}: ${r.message}');
    });
  }

  static void warn(String message) => _log.warning(message);

  static void error(String message, [Object? error, StackTrace? trace]) {
    _log.severe(message, error, trace);
  }
}
