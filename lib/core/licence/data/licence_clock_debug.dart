import 'package:flutter/foundation.dart';

/// Test hook for the offline walk (quickstart Q8): `--dart-define=LICENCE_CLOCK_SHIFT_DAYS=<n>`
/// moves the PC clock by n days. It works in debug builds only; a release build always shifts by 0.
class LicenceClockDebug {
  const LicenceClockDebug._();

  static const int _defined = int.fromEnvironment('LICENCE_CLOCK_SHIFT_DAYS');

  /// The shift in days that applies to this build.
  static int get shiftDays => shiftFor(debug: kDebugMode, defined: _defined);

  /// The rule on its own, so a test can try the release path.
  @visibleForTesting
  static int shiftFor({required bool debug, required int defined}) => debug ? defined : 0;

  /// [now] moved by [shiftDays].
  static DateTime apply(DateTime now) => shiftDays == 0 ? now : now.add(Duration(days: shiftDays));
}
