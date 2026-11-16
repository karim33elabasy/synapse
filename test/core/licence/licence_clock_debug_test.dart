import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/licence/data/licence_clock_debug.dart';

void main() {
  test('a release build ignores the shift', () {
    expect(LicenceClockDebug.shiftFor(debug: false, defined: 12), 0);
  });

  test('a debug build applies the shift', () {
    expect(LicenceClockDebug.shiftFor(debug: true, defined: 12), 12);
    expect(LicenceClockDebug.shiftFor(debug: true, defined: 0), 0);
  });

  test('with no define the time is unchanged', () {
    final DateTime t = DateTime.utc(2026, 11, 16);
    expect(LicenceClockDebug.apply(t), t);
  });
}
