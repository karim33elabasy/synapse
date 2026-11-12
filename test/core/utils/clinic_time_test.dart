import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/utils/clinic_time.dart';

void main() {
  test('22:30 UTC on 12 Nov is 00:30 on 13 Nov in Cairo (UTC+2 in November)', () {
    final ClinicNow now = ClinicTime.at(DateTime.utc(2026, 11, 12, 22, 30), 'Africa/Cairo');
    expect(now.date, DateTime(2026, 11, 13));
    expect(now.minutes, 30);
  });

  test('an unknown zone falls back to Cairo instead of failing', () {
    final ClinicNow now = ClinicTime.at(DateTime.utc(2026, 11, 12, 22, 30), 'Not/AZone');
    expect(now.minutes, 30);
  });
}
