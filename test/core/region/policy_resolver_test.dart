import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/region/booking_policy.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/region/policy_resolver.dart';

Object? _field(BookingSettings s, PolicyKey k) => switch (k) {
  PolicyKey.policy => s.policy.wire,
  PolicyKey.slotMinutes => s.defaultMinutes,
  PolicyKey.periodMax => s.maxPerPeriod,
  PolicyKey.allowOver => s.allowOver,
  PolicyKey.overMax => s.overMax,
  PolicyKey.lateAfterMin => s.lateAfterMin,
  PolicyKey.followUpDays => s.followUpDays,
  PolicyKey.queueRule => s.queueRule.value,
  PolicyKey.walkInsBetween => s.walkInsBetween,
  PolicyKey.workMode => s.workMode,
  PolicyKey.waitLimitMin => s.waitLimitMin,
  PolicyKey.estimateTimes => s.estimateTimes,
  PolicyKey.walkInCutoffMin => s.walkInCutoffMin,
  PolicyKey.confirmBookings => s.confirmBookings.wire,
  PolicyKey.attendanceCheck => s.attendanceCheck,
  _ => s.onlineValue(k),
};

PolicyRow _row(Map<String, dynamic> m) {
  final PolicyLevel level = PolicyLevel.fromWire(m['level'])!;
  final String? scope = m['scope'] as String?;
  return PolicyRow(
    level: level,
    key: PolicyKey.fromWire(m['key'])!,
    value: m['v'],
    branchId: level == PolicyLevel.branch ? scope : null,
    departmentId: level == PolicyLevel.department ? scope : null,
    doctorId: level == PolicyLevel.doctor ? scope : null,
    deletedAt: m['deleted'] == true ? DateTime.utc(2026) : null,
  );
}

void main() {
  final Map<String, dynamic> file =
      jsonDecode(
            File(
              'specs/010-booking-policies-conflicts/contracts/policy-resolver-cases.json',
            ).readAsStringSync(),
          )
          as Map<String, dynamic>;
  const PolicyResolver resolver = PolicyResolver();

  for (final Map<String, dynamic> c
      in (file['cases'] as List<dynamic>).cast<Map<String, dynamic>>()) {
    test(c['name'] as String, () {
      final BookingSettings s = resolver.resolve(
        rows: (c['rows'] as List<dynamic>).cast<Map<String, dynamic>>().map(_row).toList(),
        branchId: c['branch'] as String?,
        doctorId: c['doctor'] as String,
        departmentId: c['department'] as String?,
      );
      (c['expect'] as Map<String, dynamic>).forEach((String key, dynamic e) {
        final PolicyKey k = PolicyKey.fromWire(key)!;
        final Map<String, dynamic> exp = e as Map<String, dynamic>;
        expect(_field(s, k), exp['v'], reason: key);
        expect(s.from[k], exp['from'] ?? 'default', reason: '$key from');
      });
    });
  }

  test('2,000 rows resolve within 5 ms (median of 20)', () {
    final List<PolicyRow> rows = <PolicyRow>[
      for (int i = 0; i < 2000; i++)
        PolicyRow(
          level: PolicyLevel.doctor,
          doctorId: 'doc$i',
          key: PolicyKey.slotMinutes,
          value: 15,
        ),
      const PolicyRow(level: PolicyLevel.institution, key: PolicyKey.policy, value: 'period'),
    ];
    final List<int> us = <int>[];
    for (int i = 0; i < 20; i++) {
      final Stopwatch w = Stopwatch()..start();
      resolver.resolve(rows: rows, branchId: 'b1', doctorId: 'doc1999', departmentId: null);
      us.add(w.elapsedMicroseconds);
    }
    us.sort();
    expect(us[10], lessThan(5000));
  });

  test('a doctor\'s or specialty\'s value for one branch wins in that branch only', () {
    const List<PolicyRow> rows = <PolicyRow>[
      PolicyRow(level: PolicyLevel.institution, key: PolicyKey.slotMinutes, value: 30),
      PolicyRow(
        level: PolicyLevel.department,
        departmentId: 'dep',
        key: PolicyKey.slotMinutes,
        value: 20,
      ),
      PolicyRow(
        level: PolicyLevel.department,
        departmentId: 'dep',
        branchId: 'b2',
        key: PolicyKey.slotMinutes,
        value: 15,
      ),
      PolicyRow(
        level: PolicyLevel.doctor,
        doctorId: 'doc',
        key: PolicyKey.policy,
        value: 'fixed_time',
      ),
      PolicyRow(
        level: PolicyLevel.doctor,
        doctorId: 'doc',
        branchId: 'b2',
        key: PolicyKey.policy,
        value: 'period',
      ),
    ];
    BookingSettings at(String branch) => const PolicyResolver().resolve(
      rows: rows,
      branchId: branch,
      doctorId: 'doc',
      departmentId: 'dep',
    );
    expect(at('b1').defaultMinutes, 20);
    expect(at('b2').defaultMinutes, 15);
    expect(at('b1').policy, BookingPolicy.fixedTime);
    expect(at('b2').policy, BookingPolicy.period);
    expect(at('b2').from[PolicyKey.policy], 'doctor');
  });

  test('the new keys have their defaults', () {
    final BookingSettings s = const PolicyResolver().resolve(
      rows: const <PolicyRow>[],
      branchId: 'b1',
      doctorId: 'doc',
      departmentId: null,
    );
    expect(s.confirmBookings, ConfirmBookings.dayBefore);
    expect(s.attendanceCheck, isFalse);
    expect(s.walkInCutoffMin, 0);
    expect(s.estimateTimes, isFalse);
  });
}
