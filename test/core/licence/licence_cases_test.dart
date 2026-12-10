import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/licence/domain/clinic_day.dart';
import 'package:synapse/core/licence/domain/entities/licence_period.dart';
import 'package:synapse/core/licence/domain/entities/licence_result.dart';
import 'package:synapse/core/licence/domain/entities/licence_state.dart';
import 'package:synapse/core/licence/domain/licence_rule.dart';

DateTime _date(String s) {
  final List<int> p = s.split('-').map(int.parse).toList();
  return DateTime.utc(p[0], p[1], p[2]);
}

void main() {
  final Map<String, dynamic> data =
      jsonDecode(File('specs/008-licence-states/contracts/licence-cases.json').readAsStringSync())
          as Map<String, dynamic>;

  group('rule cases', () {
    for (final Map<String, dynamic> c
        in (data['cases'] as List<dynamic>).cast<Map<String, dynamic>>()) {
      test(c['id'] as String, () {
        final String tz = c['timezone'] as String;
        final int dch = c['day_change_hour'] as int;
        final DateTime at = DateTime.parse(c['at'] as String);
        final List<LicencePeriod> rows = <LicencePeriod>[];
        int n = 0;
        for (final Map<String, dynamic> r
            in (c['rows'] as List<dynamic>).cast<Map<String, dynamic>>()) {
          n++;
          rows.add(
            LicencePeriod(
              id: (r['id'] as String?) ?? 'row-${n.toString().padLeft(3, '0')}',
              plan: 'standard',
              period: 'yearly',
              status: r['status'] as String,
              startsOn: _date(r['starts_on'] as String),
              endsOn: _date(r['ends_on'] as String),
              amountMinor: null,
              currency: 'EGP',
              createdAt: DateTime.parse(r['created_at'] as String),
            ),
          );
        }
        final LicenceResult got = LicenceRule.evaluate(
          rows,
          ClinicDay.of(at, tz, dch),
          createdDay: (LicencePeriod p) => ClinicDay.of(p.createdAt, tz, dch),
        );
        final Map<String, dynamic> e = c['expect'] as Map<String, dynamic>;
        expect(got.state.value, e['state'], reason: 'state');
        expect(got.endsOn, e['ends_on'] == null ? null : _date(e['ends_on'] as String));
        expect(got.graceUntil, e['grace_until'] == null ? null : _date(e['grace_until'] as String));
        expect(got.daysLeft, e['days_left']);
        expect(got.canWrite, e['can_write']);
        expect(got.canPrint, e['can_print']);
        expect(got.canExport, e['can_export']);
        expect(got.pendingStatus?.value, e['pending_status']);
        expect(got.hasRow, e['has_row']);
      });
    }
  });

  group('judged-time cases', () {
    for (final Map<String, dynamic> c
        in (data['judged_at_cases'] as List<dynamic>).cast<Map<String, dynamic>>()) {
      test(c['id'] as String, () {
        final String? ts = c['device_ts'] as String?;
        final DateTime got = LicenceRule.judgedAt(
          ts == null ? null : DateTime.parse(ts),
          DateTime.parse(c['server_now'] as String),
        );
        expect(got, DateTime.parse(c['expect_judged'] as String));
      });
    }
  });

  test('an unknown status word never locks a clinic', () {
    expect(LicenceState.fromValue('weird'), LicenceState.active);
  });
}
