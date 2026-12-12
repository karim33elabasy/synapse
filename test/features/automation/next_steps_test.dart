import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/features/automation/data/local_next_steps_datasource.dart';
import 'package:synapse/features/automation/domain/entities/next_step.dart';

import '../../helpers/test_database.dart';

/// T038 (specs/017 US5, research R19, FR-037): the report "Services and diagnoses with no next step" and the
/// backfill dialog's count, on a real local database. A small clinic checks the rules of the report (a later booking
/// or a live run is a next step; a test run is not; the period; a switched-on rule), and a busy one (50,000 visits)
/// checks it is worked out in under a second (plan "Performance": under 1 s for 50,000 visits).
void main() {
  String series(int count, String insert) =>
      'WITH RECURSIVE n(i) AS (SELECT 0 UNION ALL SELECT i + 1 FROM n WHERE i < ${count - 1}) $insert';

  group('the rules of the report', () {
    late TestDatabase t;
    late LocalNextStepsDatasource ds;

    // The clock is 2026-11-11 09:00 UTC.
    setUp(() async {
      t = await TestDatabase.open();
      ds = LocalNextStepsDatasource(db: t.db, clock: t.clock);
      await t.db.writeTransaction((DbTransaction tx) async {
        Future<void> run(String sql) => tx.executeLocal(sql);
        await run(
          "INSERT INTO departments (id, name, name_i18n) VALUES ('dep1', 'Department one', "
          '\'{"ar":"القسم الأول"}\')',
        );
        await run(
          "INSERT INTO catalog_items (id, name, name_i18n, kind, department_id, is_active) VALUES "
          "('svcA', 'Procedure A', '{}', 'service', 'dep1', 1), ('dxB', 'Finding B', '{}', 'diagnosis', 'dep1', 1)",
        );
        // p1 booked again later; p2 is inside a flow; p3 had it twice and nothing after; p4 has the diagnosis and
        // only a test run; p5 had it 100 days ago.
        await run(
          'INSERT INTO visits (id, contact_id, visited_at) VALUES '
          "('v1', 'p1', '2026-11-01 10:00:00Z'), ('v2', 'p2', '2026-11-01 10:00:00Z'), "
          "('v3a', 'p3', '2026-10-20 10:00:00Z'), ('v3b', 'p3', '2026-11-01T10:00:00.000Z'), "
          "('v4', 'p4', '2026-11-01 10:00:00Z'), ('v5', 'p5', '2026-08-03 10:00:00Z')",
        );
        await run(
          'INSERT INTO visit_items (id, visit_id, item_id, kind) VALUES '
          "('i1', 'v1', 'svcA', 'service'), ('i2', 'v2', 'svcA', 'service'), ('i3a', 'v3a', 'svcA', 'service'), "
          "('i3b', 'v3b', 'svcA', 'service'), ('i4', 'v4', 'dxB', 'diagnosis'), ('i5', 'v5', 'svcA', 'service')",
        );
        await run(
          'INSERT INTO appointments (id, contact_id, date, status, created_at) VALUES '
          "('a1', 'p1', '2026-11-20', 'booked', '2026-11-01T10:30:00Z'), "
          "('a3', 'p3', '2026-11-25', 'cancelled', '2026-11-01T11:00:00Z')",
        );
        await run(
          'INSERT INTO flow_runs (id, contact_id, status, is_test) VALUES '
          "('r2', 'p2', 'waiting', 0), ('r4', 'p4', 'active', 1)",
        );
        await run(
          'INSERT INTO rules (id, state, event_key, event_item_id) VALUES '
          "('ru1', 'active', 'diagnosis_recorded', 'dxB'), ('ru2', 'paused', 'service_recorded', 'svcA')",
        );
      });
    });
    tearDown(() => t.dispose());

    test('90 days: counts, patients with no next step, rules, highest first', () async {
      final List<NextStepRow> rows = await ds.watch(90).first;
      expect(rows.map((NextStepRow r) => r.itemId), <String>['svcA', 'dxB']);
      final NextStepRow a = rows.first;
      expect(<int>[a.recorded, a.patients, a.noNextStep], <int>[4, 3, 1]);
      expect(a.hasRule, isFalse, reason: 'a paused rule does not count');
      expect(a.nameIn('en'), 'Procedure A');
      expect(a.departmentIn('ar'), 'القسم الأول');
      final NextStepRow b = rows.last;
      expect(
        <Object>[b.isDiagnosis, b.noNextStep, b.hasRule, b.eventKey],
        <Object>[true, 1, true, 'diagnosis_recorded'],
      );
    });

    test('180 days takes in the older visit', () async {
      final NextStepRow a = (await ds.watch(180).first).first;
      expect(<int>[a.recorded, a.patients, a.noNextStep], <int>[5, 4, 2]);
    });

    test('the backfill count is patients, by period', () async {
      Future<int> count(int days) => ds.backfillCount(
        BackfillCountParams(eventKey: 'service_recorded', itemId: 'svcA', days: days),
      );
      expect(await count(30), 3);
      expect(await count(90), 3);
      expect(
        await ds.backfillCount(
          const BackfillCountParams(eventKey: 'diagnosis_recorded', itemId: 'dxB', days: 30),
        ),
        1,
      );
    });
  });

  group('a busy clinic', () {
    late TestDatabase t;
    late LocalNextStepsDatasource ds;
    const int visits = 50000;

    setUpAll(() async {
      t = await TestDatabase.open();
      ds = LocalNextStepsDatasource(db: t.db, clock: t.clock);
      await t.db.writeTransaction((DbTransaction tx) async {
        Future<void> run(String sql) => tx.executeLocal(sql);
        await run(
          series(
            6,
            "INSERT INTO departments (id, name, name_i18n) SELECT 'dep' || i, 'Department ' || i, '{}' FROM n",
          ),
        );
        await run(
          series(
            60,
            "INSERT INTO catalog_items (id, name, name_i18n, kind, department_id, is_active) SELECT 'item' || i, "
            "'Item ' || i, '{}', CASE WHEN i % 4 = 0 THEN 'diagnosis' ELSE 'service' END, 'dep' || (i % 6), 1 "
            'FROM n',
          ),
        );
        // 50,000 visits of 12,000 patients over the last 170 days, one or two items each.
        await run(
          series(
            visits,
            "INSERT INTO visits (id, contact_id, visited_at) SELECT 'v' || i, 'c' || (i % 12000), "
            "datetime('2026-11-11 09:00:00', '-' || (i % 170) || ' days') || 'Z' FROM n",
          ),
        );
        await run(
          series(
            visits + visits ~/ 2,
            "INSERT INTO visit_items (id, visit_id, item_id, kind) SELECT 'vi' || i, 'v' || (i % $visits), "
            "'item' || (i % 60), CASE WHEN (i % 60) % 4 = 0 THEN 'diagnosis' ELSE 'service' END FROM n",
          ),
        );
        await run(
          series(
            30000,
            "INSERT INTO appointments (id, contact_id, date, status, created_at) SELECT 'a' || i, 'c' || (i % 12000), "
            "date('2026-11-11', '-' || (i % 200) || ' days', '+30 days'), "
            "CASE i % 5 WHEN 0 THEN 'cancelled' ELSE 'booked' END, '2026-06-01T09:00:00Z' FROM n",
          ),
        );
        await run(
          series(
            2000,
            "INSERT INTO flow_runs (id, contact_id, status, is_test) SELECT 'r' || i, 'c' || (i * 6), "
            "CASE i % 3 WHEN 0 THEN 'ended' ELSE 'waiting' END, 0 FROM n",
          ),
        );
        await run(
          series(
            10,
            "INSERT INTO rules (id, state, event_key, event_item_id) SELECT 'ru' || i, 'active', 'service_recorded', "
            "'item' || (i * 2 + 1) FROM n",
          ),
        );
      });
    });
    tearDownAll(() => t.dispose());

    test('50,000 visits: the report in under a second for every period', () async {
      await ds.watch(30).first; // warm the statement cache once, like a screen that is already open
      for (final int days in NextStepsPeriod.days) {
        final Stopwatch w = Stopwatch()..start();
        final List<NextStepRow> rows = await ds.watch(days).first;
        w.stop();
        // ignore: avoid_print
        print('next steps, $days days: ${rows.length} items in ${w.elapsedMilliseconds} ms');
        expect(rows, hasLength(60));
        expect(w.elapsed, lessThan(const Duration(seconds: 1)), reason: '$days days');
      }
      final List<NextStepRow> all = await ds.watch(180).first;
      expect(all.fold<int>(0, (int s, NextStepRow r) => s + r.recorded), visits + visits ~/ 2);
      expect(all.where((NextStepRow r) => r.hasRule), hasLength(10));
    });
  });

  group('refreshing', () {
    test('a burst of bookings is worked out once, the first load at once', () async {
      final TestDatabase t = await TestDatabase.open();
      addTearDown(t.dispose);
      const Duration window = Duration(milliseconds: 600);
      int runs = 0;
      final StreamSubscription<List<DbRow>> sub = t.db
          .watch('SELECT COUNT(*) AS n FROM appointments', throttle: window)
          .listen((_) => runs++);
      addTearDown(sub.cancel);
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(runs, 1, reason: 'the first load is immediate');
      for (int i = 0; i < 8; i++) {
        await t.db.writeTransaction(
          (DbTransaction tx) => tx.executeLocal(
            "INSERT INTO appointments (id, contact_id, status) VALUES ('b$i', 'c$i', 'booked')",
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      expect(
        runs,
        lessThanOrEqualTo(2),
        reason: 'eight bookings in a burst, at most one run so far',
      );
      await Future<void>.delayed(window + const Duration(milliseconds: 400));
      expect(runs, lessThanOrEqualTo(3), reason: 'the burst ends in one trailing run');
      expect(runs, greaterThanOrEqualTo(2));
    });
  });
}
