import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/temporary_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/database_opener.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/money_glance/data/local_money_glance_datasource.dart';
import 'package:synapse/features/money_glance/domain/money_glance.dart';
import 'package:synapse/features/reports/domain/report_source.dart';

import '../../helpers/in_memory_secure_store.dart';

class _NoReports extends Fake implements ReportSource {}

/// The SQL of "Visits not invoiced" and the leak counts, on a real local database.
void main() {
  late Directory dir;
  late AppDatabase db;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('synapse_glance_');
    db = await DatabaseOpener.openAt(
      path: '${dir.path}/synapse.db',
      secureStore: InMemorySecureStore(),
      identity: const TemporaryIdentity(),
      clock: const SystemClockService(),
    );
  });
  tearDown(() async {
    await db.close();
    await dir.delete(recursive: true);
  });

  Future<void> put(String table, Map<String, Object?> row) => db.writeTransaction(
    (DbTransaction tx) => tx.executeLocal(
      'INSERT INTO $table (${row.keys.join(', ')}) VALUES (${row.keys.map((_) => '?').join(', ')})',
      row.values.toList(),
    ),
  );

  test('lists who left with no invoice, recorded or not, and skips what was invoiced', () async {
    await put(Tables.contacts, <String, Object?>{'id': 'A', 'full_name': 'Amal'});
    await put(Tables.catalogItems, <String, Object?>{'id': 's', 'default_price_minor': 1525});
    Future<void> ticket(String id, String appt, String day) =>
        put(Tables.queueTickets, <String, Object?>{
          'id': id,
          'appointment_id': appt,
          'contact_id': 'A',
          'doctor_id': 'd',
          'branch_id': 'b',
          'date': day,
          'status': 'done',
        });
    // 1: left the room, nothing recorded.
    await ticket('t1', 'a1', '2026-12-02');
    // 2: services recorded (2 x 15.25), no invoice.
    await ticket('t2', 'a2', '2026-12-03');
    await put(Tables.visits, <String, Object?>{
      'id': 'v2',
      'appointment_id': 'a2',
      'contact_id': 'A',
      'doctor_id': 'd',
      'branch_id': 'b',
      'visited_at': '2026-12-03T10:00:00Z',
    });
    await put(Tables.visitItems, <String, Object?>{
      'id': 'vi2',
      'visit_id': 'v2',
      'item_id': 's',
      'qty': 2,
    });
    // 3: invoiced: not a leak.
    await ticket('t3', 'a3', '2026-12-04');
    await put(Tables.invoices, <String, Object?>{
      'id': 'i3',
      'appointment_id': 'a3',
      'total_minor': 100,
    });
    // 4: invoiced then voided: a leak again.
    await ticket('t4', 'a4', '2026-12-05');
    await put(Tables.invoices, <String, Object?>{
      'id': 'i4',
      'appointment_id': 'a4',
      'total_minor': 100,
    });
    await put(Tables.invoiceVoids, <String, Object?>{'id': 'x4', 'invoice_id': 'i4'});
    // 5: outside the dates.
    await ticket('t5', 'a5', '2026-11-01');

    final LocalMoneyGlanceDatasource src = LocalMoneyGlanceDatasource(
      db: db,
      reports: _NoReports(),
    );
    final List<NotInvoicedVisit> rows = await src.notInvoiced('2026-12-01', '2026-12-09');
    expect(rows.map((NotInvoicedVisit v) => v.key), <String>['a1', 'v2', 'a4']);
    expect(rows[1].state, NotInvoicedState.recordedNotBilled);
    expect(rows[1].expectedMinor, 3050);
    expect(await src.notInvoiced('2026-12-01', '2026-12-09', branchId: 'other'), isEmpty);
  });

  test(
    'a visit cancelled as recorded in error is not a leak, with or without its ticket',
    () async {
      await put(Tables.contacts, <String, Object?>{'id': 'A', 'full_name': 'Amal'});
      await put(Tables.queueTickets, <String, Object?>{
        'id': 't1',
        'appointment_id': 'a1',
        'contact_id': 'A',
        'doctor_id': 'd',
        'branch_id': 'b',
        'date': '2026-12-03',
        'status': 'done',
      });
      await put(Tables.visits, <String, Object?>{
        'id': 'v1',
        'appointment_id': 'a1',
        'contact_id': 'A',
        'doctor_id': 'd',
        'branch_id': 'b',
        'visited_at': '2026-12-03T10:00:00Z',
      });
      // A visit recorded with no ticket at all.
      await put(Tables.visits, <String, Object?>{
        'id': 'v2',
        'contact_id': 'A',
        'doctor_id': 'd',
        'branch_id': 'b',
        'visited_at': '2026-12-04T10:00:00Z',
      });
      await put(Tables.catalogItems, <String, Object?>{'id': 's', 'default_price_minor': 1000});
      for (final String v in <String>['v1', 'v2']) {
        await put(Tables.visitItems, <String, Object?>{
          'id': 'vi$v',
          'visit_id': v,
          'item_id': 's',
          'qty': 1,
        });
      }
      final LocalMoneyGlanceDatasource src = LocalMoneyGlanceDatasource(
        db: db,
        reports: _NoReports(),
      );
      expect(
        (await src.notInvoiced('2026-12-01', '2026-12-09')).map((NotInvoicedVisit v) => v.key),
        <String>['v1', 'v2'],
      );
      await db.writeTransaction(
        (DbTransaction tx) => tx.executeLocal(
          "UPDATE visits SET deleted_at = '2026-12-05T08:00:00Z' WHERE id IN ('v1', 'v2')",
        ),
      );
      expect(await src.notInvoiced('2026-12-01', '2026-12-09'), isEmpty);
    },
  );

  test('review counts open and held flags; vendors owed adds only positive balances', () async {
    await put(Tables.reviewFlags, <String, Object?>{
      'id': 'f1',
      'status': 'open',
      'details': '{"held":true}',
    });
    await put(Tables.reviewFlags, <String, Object?>{'id': 'f2', 'status': 'open', 'details': '{}'});
    await put(Tables.reviewFlags, <String, Object?>{
      'id': 'f3',
      'status': 'accepted',
      'details': '{"held":true}',
    });
    await put(Tables.vendors, <String, Object?>{'id': 'v1', 'name': 'Lab'});
    await put(Tables.vendors, <String, Object?>{'id': 'v2', 'name': 'Ahead'});
    await put(Tables.vendorBills, <String, Object?>{
      'id': 'b1',
      'vendor_id': 'v1',
      'amount_minor': 80050,
    });
    await put(Tables.expenses, <String, Object?>{
      'id': 'e1',
      'vendor_id': 'v1',
      'pays_vendor': 1,
      'amount_minor': 60000,
    });
    await put(Tables.expenses, <String, Object?>{
      'id': 'e2',
      'vendor_id': 'v2',
      'pays_vendor': 1,
      'amount_minor': 5000,
    });
    final LocalMoneyGlanceDatasource src = LocalMoneyGlanceDatasource(
      db: db,
      reports: _NoReports(),
    );
    expect(await src.review(), const ReviewCounts(open: 2, held: 1));
    expect(await src.vendorsOwed(), 20050);
  });
}
