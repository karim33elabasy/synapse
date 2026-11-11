import 'package:flutter/foundation.dart';

/// Gallery and sample-data tools: debug builds, or builds compiled with
/// `--dart-define=SYNAPSE_DEV_TOOLS=true` (the "review" build). Never in a clinic build.
abstract class DevTools {
  static const bool _flag = bool.fromEnvironment('SYNAPSE_DEV_TOOLS');

  /// Tests can force a value.
  @visibleForTesting
  static bool? debugOverride;

  static bool get enabled => debugOverride ?? (kDebugMode || _flag);
}
