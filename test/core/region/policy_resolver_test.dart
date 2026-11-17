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
}
