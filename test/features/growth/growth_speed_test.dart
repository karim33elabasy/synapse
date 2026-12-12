import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/temporary_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/settings/data/device_settings_datasource.dart';
import 'package:synapse/features/ad_cash/data/ad_cash_repo_impl.dart';
import 'package:synapse/features/ad_cash/data/local_ad_cash_datasource.dart';
import 'package:synapse/features/doctor_pay/data/doctor_pay_repo_impl.dart';
import 'package:synapse/features/doctor_pay/data/local_doctor_pay_datasource.dart';
import 'package:synapse/features/growth/data/dashboard_assembler.dart';
import 'package:synapse/features/growth/data/growth_remote.dart';
import 'package:synapse/features/growth/data/growth_repo_impl.dart';
import 'package:synapse/features/growth/data/local_dashboard_datasource.dart';
import 'package:synapse/features/growth/data/local_growth_datasource.dart';
import 'package:synapse/features/growth/domain/entities/dashboard_tiles.dart';
import 'package:synapse/features/growth/domain/entities/earned_summary.dart';
import 'package:synapse/features/growth/domain/entities/funnel_result.dart';
import 'package:synapse/features/growth/domain/entities/growth_period.dart';
import 'package:synapse/features/reports/data/local_reports_datasource.dart';
import 'package:synapse/features/reports/data/reports_repo_impl.dart';

import '../../helpers/test_database.dart';

/// Trial T3 (specs/019 T023, SC-009): a busy clinic on this PC — 20,000 people, 200 ads, 12 months of spend, 30
/// flows with 40,000 runs, 60,000 payments — and the dashboard, the card and the funnel for a month each in under
/// 2 s (offline; the page cache warmed once, as a PC that has the screen open).
void main() {
  late TestDatabase t;
  late GrowthRepoImpl repo;
  final GrowthPeriod october = GrowthPeriod(from: DateTime(2026, 10), to: DateTime(2026, 10, 31));

  setUpAll(() async {
    t = await TestDatabase.open();
    t.clock.current = DateTime.utc(2026, 11, 25, 10);
    await _loadBusy(t.db);
    final LocalGrowthDatasource growth = LocalGrowthDatasource(db: t.db, clock: t.clock);
    final AdCashRepoImpl adCash = AdCashRepoImpl(
      local: LocalAdCashDatasource(db: t.db, clock: t.clock),
    );
    repo = GrowthRepoImpl(
      local: growth,
      remote: const _Offline(),
      identity: const TemporaryIdentity(),
      adCash: adCash,
      dashboard: DashboardAssembler(
        local: LocalDashboardDatasource(db: t.db),
        growth: growth,
        adCash: adCash,
        reports: ReportsRepoImpl(
          local: LocalReportsDatasource(
            db: t.db,
            pay: DoctorPayRepoImpl(
              local: LocalDoctorPayDatasource(
                db: t.db,
                identity: const TemporaryIdentity(),
                clock: t.clock,
              ),
            ),
            settings: LocalDeviceSettingsDatasource(db: t.db),
          ),
        ),
        online: (GrowthPeriod p, String? b) => throw const SocketException('offline'),
      ),
    );
  });
  tearDownAll(() => t.dispose());

  // The best of three timed runs after a warm-up: the budget is about the query, not about how busy
  // the machine running the tests happens to be.
  Future<Duration> time(Future<Object?> Function() work) async {
    await work(); // warm
    Duration best = const Duration(days: 1);
    for (int i = 0; i < 3; i++) {
      final Stopwatch w = Stopwatch()..start();
      await work();
      if (w.elapsed < best) best = w.elapsed;
    }
    return best;
  }

  test('the dashboard, the card and the funnel for October each in under 2 s', () async {
    late DashboardTiles tiles;
    late FunnelResult funnel;
    final Duration d = await time(
      () async => tiles = (await repo.watchDashboard(october, money: true).first).getOrElse(
        () => throw StateError('no tiles'),
      ),
    );
    final Duration c = await time(
      () async => (await repo.watchEarned(october).first).fold(
        (Failure f) => throw StateError('$f'),
        (EarnedCard x) => x,
      ),
    );
    final Duration f = await time(
      () async => funnel = (await repo.watchFunnel(october, const FunnelFilter()).first).getOrElse(
        () => throw StateError('no funnel'),
      ),
    );
    // ignore: avoid_print
    print(
      'T3: dashboard ${d.inMilliseconds} ms, card ${c.inMilliseconds} ms, funnel ${f.inMilliseconds} ms '
      '(${tiles.leads.current} leads, ${funnel.count(FunnelStep.booked)} booked)',
    );
    expect(tiles.leads.current, greaterThan(1000));
    expect(d, lessThan(const Duration(seconds: 2)));
    expect(c, lessThan(const Duration(seconds: 2)));
    expect(f, lessThan(const Duration(seconds: 2)));
  });
}

class _Offline implements GrowthRemote {
  const _Offline();

  @override
  dynamic noSuchMethod(Invocation i) => throw const SocketException('offline');
}

/// 20,000 people over 12 months on 200 ads, a booking and an arrival for half, 60,000 payments, 73,000 spend days
/// (as 018's trial T5), 30 flows and 40,000 runs (half of them bring back / next treatment), talked and Ready
/// milestones for some, lost journeys for others. "Since the start" begins this month (the server's prepared months
/// hold the earlier ones on a real PC).
Future<void> _loadBusy(AppDatabase db) async {
  String series(int count, String insert) =>
      'WITH RECURSIVE n(i) AS (SELECT 0 UNION ALL SELECT i + 1 FROM n WHERE i < ${count - 1}) $insert';
  await db.writeTransaction((DbTransaction tx) async {
    Future<void> run(String sql) => tx.executeLocal(sql);
    await run(
      "INSERT INTO organizations (id, name, currency, timezone) VALUES ('org', 'Busy', 'EGP', 'Africa/Cairo')",
    );
    await run(
      "INSERT INTO growth_settings (id, start_date, week_start) VALUES ('gs', '2026-11-01', 6)",
    );
    await run(
      "INSERT INTO ad_settings (id, mode, state, spend_updated_at) VALUES ('s', 'live', 'connected', '2026-11-25 01:00:00Z')",
    );
    await run(
      "INSERT INTO ad_accounts (id, meta_account_id, name, currency, timezone_name, state) VALUES "
      "('acc', '1', 'Busy ads', 'EGP', 'Africa/Cairo', 'connected')",
    );
    await run(
      series(
        10,
        "INSERT INTO ad_objects (id, level, meta_id, name) SELECT 'c' || i, 'campaign', 'c' || i, 'C' || i FROM n",
      ),
    );
    await run(
      series(
        20,
        "INSERT INTO ad_objects (id, level, meta_id, parent_meta_id, name) SELECT 's' || i, 'adset', 's' || i, "
        "'c' || (i / 2), 'S' || i FROM n",
      ),
    );
    await run(
      series(
        200,
        "INSERT INTO ad_objects (id, level, meta_id, parent_meta_id, name) SELECT 'a' || i, 'ad', 'a' || i, "
        "'s' || (i / 10), 'A' || i FROM n",
      ),
    );
    await run(
      series(
        365 * 200,
        "INSERT INTO ad_spend_days (id, account_id, ad_meta_id, adset_meta_id, campaign_meta_id, day, spend_minor) "
        "SELECT 'd' || i, 'acc', 'a' || (i % 200), 's' || ((i % 200) / 10), 'c' || ((i % 200) / 20), "
        "date('2025-11-01', '+' || (i / 200) || ' days'), 1000 FROM n",
      ),
    );
    await run(
      series(
        20000,
        "INSERT INTO ad_touches (id, contact_id, ad_id, source_type, touched_at) SELECT 't' || i, 'p' || i, "
        "CASE WHEN i % 5 = 0 THEN NULL ELSE 'a' || (i % 200) END, 'ad', "
        "datetime('2025-11-01 10:00:00', '+' || (i % 360) || ' days') || 'Z' FROM n",
      ),
    );
    await run(
      series(
        20000,
        "INSERT INTO contacts (id, code, full_name, source, lifecycle, created_at, first_touch_id, talked_at, ready_at) "
        "SELECT 'p' || i, 'C' || i, 'Person ' || i, 'whatsapp', 'lead', "
        "datetime('2025-11-01 10:00:00', '+' || (i % 360) || ' days') || 'Z', 't' || i, "
        "CASE WHEN i % 3 = 0 THEN datetime('2025-11-01 10:30:00', '+' || (i % 360) || ' days') || 'Z' END, "
        "CASE WHEN i % 6 = 0 THEN datetime('2025-11-01 10:45:00', '+' || (i % 360) || ' days') || 'Z' END FROM n",
      ),
    );
    await run(
      series(
        10000,
        "INSERT INTO appointments (id, contact_id, status, created_at) SELECT 'ap' || i, 'p' || (i * 2), 'done', "
        "datetime('2025-11-02 10:00:00', '+' || ((i * 2) % 360) || ' days') || 'Z' FROM n",
      ),
    );
    await run(
      series(
        10000,
        "INSERT INTO queue_tickets (id, contact_id, status, created_at, arrived_at) SELECT 'qt' || i, 'p' || (i * 2), "
        "'done', datetime('2025-11-03 10:00:00', '+' || ((i * 2) % 360) || ' days') || 'Z', "
        "datetime('2025-11-03 10:00:00', '+' || ((i * 2) % 360) || ' days') || 'Z' FROM n",
      ),
    );
    await run(
      series(
        60000,
        "INSERT INTO payments (id, contact_id, kind, amount_minor, currency, paid_at) SELECT 'pm' || i, "
        "'p' || (i % 20000), 'payment', 10000, 'EGP', "
        "datetime('2025-11-05 10:00:00', '+' || ((i % 20000) % 360 + i / 20000 * 20) || ' days') || 'Z' FROM n",
      ),
    );
    await run(
      series(
        30,
        "INSERT INTO flows (id, key, name_en, name_ar, kind, report_group) SELECT 'f' || i, 'f' || i, 'Flow ' || i, "
        "'Flow ' || i, 'sales', CASE i % 4 WHEN 0 THEN 'new_leads' WHEN 1 THEN 'bring_back' "
        "WHEN 2 THEN 'next_treatment' ELSE 'care' END FROM n",
      ),
    );
    await run(
      series(
        40000,
        "INSERT INTO flow_runs (id, flow_id, contact_id, status, is_test, entered_at, reached_at, report_group, "
        "in_reports) SELECT 'r' || i, 'f' || (i % 30), 'p' || (i % 20000), CASE WHEN i % 7 = 0 THEN 'waiting' "
        "ELSE 'ended' END, 0, datetime('2025-11-01 11:00:00', '+' || (i % 360) || ' days') || 'Z', "
        "datetime('2025-11-01 11:01:00', '+' || (i % 360) || ' days') || 'Z', CASE (i % 30) % 4 "
        "WHEN 0 THEN 'new_leads' WHEN 1 THEN 'bring_back' WHEN 2 THEN 'next_treatment' ELSE 'care' END, 1 FROM n",
      ),
    );
    await run(
      series(
        2000,
        "INSERT INTO opportunities (id, contact_id, subject_kind, stage, lost_reason_code, stage_at) SELECT "
        "'o' || i, 'p' || (i * 10 + 1), 'free', 'lost', 'price', "
        "datetime('2025-11-02 10:00:00', '+' || ((i * 10 + 1) % 360) || ' days') || 'Z' FROM n",
      ),
    );
  });
}
