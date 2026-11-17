import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/features/booking/domain/rules/booking_numbers.dart';
import 'package:synapse/features/conflicts/domain/booking_conflict.dart';
import 'package:synapse/features/conflicts/domain/conflict_detector.dart';

const _date = '2026-12-01';

DateTime _at(String hhmm) {
  final p = hhmm.split(':');
  return DateTime.utc(2026, 12, 1, int.parse(p[0]), int.parse(p[1]));
}

ApptLite _appt(Map<String, dynamic> m) => ApptLite(
  id: m['id'] as String,
  doctorId: 'd1',
  branchId: 'b1',
  date: _date,
  status: (m['status'] as String?) ?? 'booked',
  bookingMode: (m['mode'] as String?) ?? 'fixed_time',
  periodId: m['period'] as String?,
  bookingNo: m['no'] as int?,
  contactId: m['contact'] as String?,
  startAt: m['starts'] == null ? null : _at(m['starts'] as String),
  endAt: m['ends'] == null ? null : _at(m['ends'] as String),
  isExtra: (m['extra'] as bool?) ?? false,
);

void main() {
  final json =
      jsonDecode(
            File(
              'specs/010-booking-policies-conflicts/contracts/conflict-cases.json',
            ).readAsStringSync(),
          )
          as Map<String, dynamic>;
  final periods = [
    for (final p in json['periods'] as List)
      PeriodLite(
        id: (p as Map<String, dynamic>)['id'] as String,
        doctorId: 'd1',
        branchId: 'b1',
        max: p['max'] as int?,
      ),
  ];

  for (final c in json['cases'] as List) {
    final cs = c as Map<String, dynamic>;
    test(cs['name'] as String, () {
      final got = detect(
        orgId: 'org',
        appts: [for (final a in cs['appts'] as List) _appt(a as Map<String, dynamic>)],
        periods: periods,
        settings: const BookingSettings(),
      );
      final want = cs['expect'] as List;
      expect(got.length, want.length);
      for (var i = 0; i < want.length; i++) {
        final w = want[i] as Map<String, dynamic>;
        final k = got.firstWhere((g) => g.kind.wire == w['kind']);
        expect(k.appointmentIds, (w['ids'] as List).cast<String>());
        final d = w['detail'] as Map<String, dynamic>?;
        if (d != null) expect(k.detail, d);
      }
    });
  }

  test('conflict id is stable and ignores id order', () {
    final a = conflictId('o', ConflictKind.timeClash, 'd', 'b', _date, ['2', '1']);
    final b = conflictId('o', ConflictKind.timeClash, 'd', 'b', _date, ['1', '2']);
    expect(a, b);
    expect(conflictId('o', ConflictKind.timeClash, 'd', 'b', _date, ['1', '2', '3']), isNot(a));
  });

  test('500 bookings in 20 ms', () {
    final appts = [
      for (var i = 0; i < 500; i++)
        ApptLite(
          id: 'a$i',
          doctorId: 'd1',
          branchId: 'b1',
          date: _date,
          status: 'booked',
          contactId: 'c$i',
          startAt: DateTime.utc(2026, 12, 1).add(Duration(minutes: i * 2)),
          endAt: DateTime.utc(2026, 12, 1).add(Duration(minutes: i * 2 + 2)),
        ),
    ];
    final sw = Stopwatch()..start();
    final got = detect(
      orgId: 'o',
      appts: appts,
      periods: const [],
      settings: const BookingSettings(),
    );
    sw.stop();
    expect(got, isEmpty);
    expect(sw.elapsedMilliseconds, lessThanOrEqualTo(20));
  });
}
