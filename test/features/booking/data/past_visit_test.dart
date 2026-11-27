import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/temporary_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/booking/data/datasources/local_booking_datasource.dart';
import 'package:synapse/features/booking/domain/params/booking_params.dart';

import '../../../helpers/test_database.dart';

/// «تسجيل زيارة فاتت» (review B item 5), offline: the visit is an arrived walk-in of its own day, the reason
/// is its note, the owner gets a task; today, the future and more than 30 days back are refused.
void main() {
  late TestDatabase t;
  late LocalBookingDatasource ds;

  setUp(() async {
    t = await TestDatabase.open();
    ds = LocalBookingDatasource(db: t.db, identity: const TemporaryIdentity(), clock: t.clock);
    await t.db.writeTransaction((DbTransaction tx) async {
      await tx.executeLocal('INSERT INTO roles (id, key, name) VALUES (?, ?, ?)', <Object?>[
        'owner-role',
        'owner',
        'owner',
      ]);
    });
  });
  tearDown(() => t.dispose());

  PastVisitParams visit(DateTime day) => PastVisitParams(
    member: null,
    contactId: 'c1',
    patientName: 'Huda',
    doctorId: 'doc',
    branchId: 'b',
    date: day,
    reason: 'السيستم كان واقع',
    ownerTaskTitle: 'Past visit recorded: Huda',
    ownerTaskNote: 'by Sara',
  );

  test('yesterday is recorded as an arrived walk-in of that day, and the owner is told', () async {
    final DateTime today = t.clock.now();
    final String id = await ds.recordPastVisit(visit(today.subtract(const Duration(days: 1))));
    final DbRow a = (await t.db.getOptional(
      'SELECT date, kind, booking_mode, status, notes FROM appointments WHERE id = ?',
      <Object?>[id],
    ))!;
    expect(a['date'], '2026-11-10');
    expect(a['kind'], 'walk_in');
    expect(a['booking_mode'], 'walk_in');
    expect(a['status'], 'arrived');
    expect(a['notes'], 'السيستم كان واقع');
    final List<DbRow> tasks = await t.db.getAll(
      'SELECT assign_to, assignee_role_id, urgent, status FROM staff_tasks',
    );
    expect(tasks.single['assignee_role_id'], 'owner-role');
    expect(tasks.single['assign_to'], 'role');
  });

  test('today, a future day and more than 30 days back are refused', () async {
    final DateTime today = t.clock.now();
    for (final DateTime d in <DateTime>[
      today,
      today.add(const Duration(days: 1)),
      today.subtract(const Duration(days: 31)),
    ]) {
      await expectLater(ds.recordPastVisit(visit(d)), throwsA(isA<ValidationFailure>()));
    }
    expect(await t.db.getAll('SELECT id FROM appointments'), isEmpty);
  });
}
