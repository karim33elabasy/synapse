import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/strings/audit_strings.dart';
import 'package:synapse/features/audit/domain/audit_entry.dart';
import 'package:synapse/features/reports/domain/report_facts.dart';
import 'package:synapse/features/reports/domain/report_source.dart';
import 'package:synapse/features/reports/domain/report_spec.dart';
import 'package:synapse/features/reports/domain/specs/activity_spec.dart';
import 'package:synapse/features/reports/presentation/report_text.dart';

import '../../helpers/pump_app.dart';

/// F45: the Activity log reads "Cash day closed", not `cash_day_closed`.
void main() {
  ReportFilter filter() =>
      ReportFilter(period: ReportPeriod.of(ReportPeriodPreset.today, DateTime(2026, 12, 10)));

  test('every id with a label key has words in all five files', () {
    final List<String> ids = <String>[
      ...AuditActions.roles,
      ...AuditActions.approvals,
      ...AuditActions.money,
      'cash_day_closed',
      'booking_policy.set',
    ];
    for (final String l in <String>['en', 'ar', 'ar-EG', 'ar-EG-male', 'ar-SA']) {
      final Map<String, dynamic> audit =
          (jsonDecode(File('assets/translations/$l.json').readAsStringSync())
                  as Map<String, dynamic>)['audit']
              as Map<String, dynamic>;
      final Map<String, dynamic> actions =
          (audit['label'] as Map<String, dynamic>)['action'] as Map<String, dynamic>;
      for (final String id in ids) {
        final String? key = AuditStrings.actionLabelKey(id);
        if (key != null) {
          expect(actions[key.split('.').last], isA<String>(), reason: '$l $id');
        }
      }
    }
  });

  testWidgets('the activity rows carry plain labels, the raw id only as a fallback', (
    WidgetTester tester,
  ) async {
    const AuditPage page = AuditPage(
      rows: <AuditFact>[
        AuditFact(
          at: '2026-12-10T10:00:00Z',
          entity: 'cash_day_closings',
          action: 'cash_day_closed',
        ),
        AuditFact(
          at: '2026-12-10T09:00:00Z',
          entity: 'brand_new_table',
          action: 'brand_new_action',
        ),
      ],
    );
    final ReportTable t = const ActivitySpec().toRows(page, filter());
    await pumpTranslatedComponent(tester, const SizedBox());
    final ReportText text = ReportText(languageCode: 'en', currency: 'EGP');
    final int what = t.columns.indexWhere((ReportColumn c) => c.key == 'what');
    final int action = t.columns.indexWhere((ReportColumn c) => c.key == 'action');
    expect(text.cell(t.rows[0].cells[what], t.columns[what]), 'Cash day closings');
    expect(text.cell(t.rows[0].cells[action], t.columns[action]), 'Cash day closed');
    expect(text.cell(t.rows[1].cells[action], t.columns[action]), 'brand_new_action');
  });
}
