import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Tells the desktop window which theme the app wears, so the title bar follows it instead of the
/// operating system's own light/dark choice (specs/020 FR-028, research R12). The runners of
/// Windows (`DWMWA_USE_IMMERSIVE_DARK_MODE`) and Linux (`gtk-application-prefer-dark-theme`)
/// answer the channel `synapse/window`; every other platform, a test and a runner that does not
/// know the call are a silent no-op: the title bar is cosmetic and must never break the app.
abstract class WindowChrome {
  static const MethodChannel _channel = MethodChannel('synapse/window');

  static bool? _last;

  /// Reports the app theme: [dark] true for the Obsidian dark theme. Repeats are not sent twice.
  static Future<void> setDark(bool dark) async {
    if (_last == dark || !_supported) {
      return;
    }
    _last = dark;
    try {
      await _channel.invokeMethod<void>('setDark', dark);
    } on MissingPluginException {
      // The runner has no handler (older build, other shell): nothing to do.
    } on PlatformException {
      // The window refused: the title bar keeps the system's look.
    }
  }

  /// Windows and Linux only. Under `flutter test` the platform is Android, and a test that
  /// overrides it gets a [MissingPluginException] (no runner), which [setDark] swallows.
  static bool get _supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.windows ||
          defaultTargetPlatform == TargetPlatform.linux);

  @visibleForTesting
  static void debugReset() => _last = null;
}
