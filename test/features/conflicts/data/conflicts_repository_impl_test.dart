import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/temporary_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/features/conflicts/data/local_conflicts_datasource.dart';
import 'package:synapse/features/conflicts/domain/booking_conflict.dart';

import '../../../helpers/test_database.dart';

BookingConflict _c(String id, ConflictKind k) => BookingConflict(
  id: id,
  kind: k,
  doctorId: 'd',
  branchId: 'b',
  date: '2026-11-17',
  appointmentIds: const <String>['a'],
  detail: const <String, Object?>{},
);

/// Conflicts data layer on a real local database (slice 010 T090).
void main() {
  late TestDatabase t;
  late LocalConflictsDatasource ds;

  setUp(() async {
    t = await TestDatabase.open();
    ds = LocalConflictsDatasource(
      db: t.db,
      identity: const TemporaryIdentity(),
      clock: t.clock,
      settings: (String _) => Stream<BookingSettings>.value(const BookingSettings()),
    );
  });
  tearDown(() => t.dispose());

  test('a synced conflict wins over the locally detected one with the same id', () {
    final List<BookingConflict> out = LocalConflictsDatasource.mergeById(
      <BookingConflict>[_c('x', ConflictKind.sameNumber)],
      <BookingConflict>[_c('x', ConflictKind.timeClash), _c('y', ConflictKind.overLimit)],
    );
    expect(out.map((BookingConflict c) => c.id), <String>['x', 'y']);
    expect(out.first.kind, ConflictKind.sameNumber);
  });

  test('next number is one past the highest in the period', () async {
    await t.db.writeTransaction((DbTransaction tx) async {
      for (final int n in <int>[1, 4]) {
        await tx.insert('appointments', <String, Object?>{
          'branch_id': 'b',
          'doctor_id': 'd',
          'contact_id': 'c$n',
          'kind': 'new',
          'source': 'desk',
          'date': '2026-11-17',
          'period_id': 'p',
          'booking_no': n,
          'status': 'booked',
          'confirm_state': 'none',
        });
      }
    });
    expect(await ds.nextNumber('d', 'b', '2026-11-17', 'p'), 5);
    expect(await ds.nextNumber('d', 'b', '2026-11-17', 'other'), 1);
  });
}
