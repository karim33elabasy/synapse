import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/temporary_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/settings/data/device_settings_datasource.dart';
import 'package:synapse/features/doctor_pay/data/doctor_pay_repo_impl.dart';
import 'package:synapse/features/doctor_pay/data/local_doctor_pay_datasource.dart';
import 'package:synapse/features/reports/data/local_reports_datasource.dart';
import 'package:synapse/features/reports/domain/report_catalogue.dart';
import 'package:synapse/features/reports/domain/report_spec.dart';

import '../../helpers/test_database.dart';

/// A busy clinic's year on a real local database (specs/015 T046, SC-005): 50,000 payments on
/// 50,000 invoices (100,000 lines), 50,000 doctor earnings, 30,000 visits and appointments, two
/// branches with a drawer each every day. Every report over the whole year is worked out in under
/// 5 seconds, and the grouped income reports agree to the unit.
void main() {
  late TestDatabase t;
  late LocalReportsDatasource ds;
  const int n = 50000;

  String series(int count, String insert) =>
      'WITH RECURSIVE n(i) AS (SELECT 0 UNION ALL SELECT i + 1 FROM n WHERE i < ${count - 1}) $insert';
  const String dayOf = "date('2026-01-01', '+' || (i % 365) || ' days')";
  const String branchOf = "CASE WHEN i % 2 = 0 THEN 'b1' ELSE 'b2' END";

  setUpAll(() async {
    t = await TestDatabase.open();
    ds = LocalReportsDatasource(
      db: t.db,
      pay: DoctorPayRepoImpl(
        local: LocalDoctorPayDatasource(
          db: t.db,
          identity: const TemporaryIdentity(),
          clock: t.clock,
        ),
      ),
      settings: LocalDeviceSettingsDatasource(db: t.db),
    );
    final Stopwatch seed = Stopwatch()..start();
    await t.db.writeTransaction((DbTransaction tx) async {
      Future<void> run(String sql) => tx.executeLocal(sql);
      await run("INSERT INTO organizations (id, name, currency) VALUES ('org', 'Clinic', 'EGP')");
      await run(
        "INSERT INTO branches (id, name, is_active) VALUES ('b1', 'Main', 1), ('b2', 'East', 1)",
      );
      await run(
        "INSERT INTO payment_methods (id, code, kind, name_i18n) VALUES ('m1', 'cash', 'cash', '{}'), "
        "('m2', 'card', 'card', '{}')",
      );
      await run(
        series(
          10,
          "INSERT INTO doctors (id, name, is_active) SELECT 'd' || i, 'Doctor ' || i, 1 FROM n",
        ),
      );
      await run(
        series(
          10,
          "INSERT INTO doctor_pay_plans (id, doctor_id, valid_from, preset, share_kind, share_value, fixed_kind, "
          "guarantee_kind) SELECT 'plan' || i, 'd' || i, '2025-01-01', 'percent', 'percent', 4000, 'none', 'none' FROM n",
        ),
      );
      await run(
        series(
          20,
          "INSERT INTO catalog_items (id, name, department_id, is_active) SELECT 'item' || i, 'Service ' || i, "
          "'dep' || (i % 4), 1 FROM n",
        ),
      );
      await run(
        series(
          730,
          "INSERT INTO cash_days (id, branch_id, business_date, opening_minor, device_id) "
          "SELECT 'cd' || i, $branchOf, date('2026-01-01', '+' || (i / 2) || ' days'), 0, 'pc' || (i % 2) FROM n",
        ),
      );
      await run(
        series(
          728,
          "INSERT INTO cash_day_closings (id, cash_day_id, counted_minor, expected_minor, difference_minor, closed_at) "
          "SELECT 'cl' || i, 'cd' || i, 100, 100, 0, '2026-01-01T20:00:00Z' FROM n",
        ),
      );
      await run(
        series(
          n,
          "INSERT INTO invoices (id, number, contact_id, branch_id, doctor_id, currency, total_minor, issued_at) "
          "SELECT 'inv' || i, 'N' || i, 'c' || (i % 8000), $branchOf, 'd' || (i % 10), 'EGP', 50000, "
          "$dayOf || 'T09:00:00Z' FROM n",
        ),
      );
      await run(
        series(
          n * 2,
          "INSERT INTO invoice_lines (id, invoice_id, item_id, doctor_id, qty, total_minor) "
          "SELECT 'l' || i, 'inv' || (i / 2), 'item' || (i % 20), 'd' || ((i / 2) % 10), 1, "
          'CASE WHEN i % 2 = 0 THEN 30000 ELSE 20000 END FROM n',
        ),
      );
      await run(
        series(
          n,
          "INSERT INTO payments (id, receipt_no, kind, contact_id, branch_id, invoice_id, payment_method_id, "
          "amount_minor, currency, paid_at, cash_day_id) SELECT 'p' || i, 'R' || i, 'payment', 'c' || (i % 8000), "
          "$branchOf, 'inv' || i, CASE WHEN i % 3 = 0 THEN 'm2' ELSE 'm1' END, 40000, 'EGP', $dayOf || 'T10:00:00Z', "
          "'cd' || ((i % 365) * 2 + (i % 2)) FROM n",
        ),
      );
      await run(
        series(
          n,
          "INSERT INTO doctor_earnings (id, doctor_id, branch_id, earned_on, source, source_id, role, base_minor, "
          "rule_source, rate_kind, rate_value, plan_id, share_minor) SELECT 'e' || i, 'd' || (i % 10), $branchOf, "
          "$dayOf, 'payment', 'p' || i, 'doctor', 40000, 'plan', 'percent', 4000, 'plan' || (i % 10), 16000 FROM n",
        ),
      );
      await run(
        series(
          30000,
          "INSERT INTO visits (id, contact_id, branch_id, doctor_id, visited_at) SELECT 'v' || i, 'c' || (i % 8000), "
          "$branchOf, 'd' || (i % 10), $dayOf || 'T11:00:00Z' FROM n",
        ),
      );
      await run(
        series(
          30000,
          "INSERT INTO appointments (id, branch_id, doctor_id, contact_id, date, starts, status, kind) "
          "SELECT 'a' || i, $branchOf, 'd' || (i % 10), 'c' || (i % 8000), $dayOf, "
          "printf('%02d:00', 9 + (i % 12)), CASE i % 5 WHEN 0 THEN 'no_show' WHEN 1 THEN 'cancelled' ELSE 'done' END, "
          "'new' FROM n",
        ),
      );
      await run(
        series(
          n,
          "INSERT INTO expenses (id, branch_id, category_id, amount_minor, spent_at, cash_day_id) "
          "SELECT 'x' || i, $branchOf, 'cat' || (i % 6), 5000, $dayOf, 'cd' || ((i % 365) * 2 + (i % 2)) FROM n",
        ),
      );
    });
    // ignore: avoid_print
    print('seeded a year in ${seed.elapsedMilliseconds} ms');
  });

  tearDownAll(() => t.dispose());

  const ReportFilter year = ReportFilter(
    period: ReportPeriod(
      preset: ReportPeriodPreset.custom,
      fromDay: '2026-01-01',
      toDay: '2026-12-31',
    ),
  );

  test('every report over the whole year opens in under 5 seconds', () async {
    for (final ReportSpec<Object?> spec in ReportCatalogue.all) {
      final ReportFilter f = spec.id == 'daily_summary'
          ? const ReportFilter(
              period: ReportPeriod(
                preset: ReportPeriodPreset.custom,
                fromDay: '2026-06-15',
                toDay: '2026-06-15',
              ),
            )
          : year;
      final Stopwatch w = Stopwatch()..start();
      final ReportTable table = await spec.run(ds, f);
      w.stop();
      // ignore: avoid_print
      print('${spec.id}: ${table.rows.length} rows in ${w.elapsedMilliseconds} ms');
      expect(w.elapsed, lessThan(const Duration(seconds: 5)), reason: spec.id);
    }
  });

  test('a year of income by doctor, service and branch: the same total, 50,000 payments', () async {
    final ReportSpec<Object?> income = ReportCatalogue.byId('income')!;
    final List<int> totals = <int>[];
    for (final ReportGroupBy g in <ReportGroupBy>[
      ReportGroupBy.doctor,
      ReportGroupBy.service,
      ReportGroupBy.branch,
    ]) {
      final ReportTable table = await income.run(ds, year.copyWith(groupBy: () => g));
      totals.add(table.intAt(table.totals!, 'income'));
      expect(table.intAt(table.totals!, 'payments'), n);
    }
    expect(totals.toSet(), <int>{n * 40000});
    final ReportTable doctors = await ReportCatalogue.byId('doctors')!.run(ds, year);
    expect(doctors.intAt(doctors.totals!, 'earned'), n * 16000);
  });
}
