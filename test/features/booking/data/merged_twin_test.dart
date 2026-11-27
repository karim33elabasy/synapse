import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/temporary_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/features/booking/data/datasources/local_booking_datasource.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/booking/domain/rules/follow_up_policy.dart';

import '../../../helpers/test_database.dart';

/// Review A item 15: after a merge the twin's history stays on its own id; the follow-up advice and
/// the same-day check (same query shape) read the whole merged chain (ContactRoot.ids), so a follow-up is not charged as
/// a new visit and a same-day booking of the twin is seen.
void main() {
  late TestDatabase t;
  late LocalBookingDatasource ds;

  setUp(() async {
    t = await TestDatabase.open();
    ds = LocalBookingDatasource(db: t.db, identity: const TemporaryIdentity(), clock: t.clock);
    await t.db.writeTransaction((DbTransaction tx) async {
      await tx.insert('contacts', <String, Object?>{
        'id': 'root',
        'code': 'R-1',
        'full_name': 'Huda',
      });
      await tx.insert('contacts', <String, Object?>{
        'id': 'twin',
        'code': 'R-2',
        'full_name': 'Huda again',
        'merged_into_id': 'root',
        'lifecycle': 'merged',
      });
      await tx.insert('doctors', <String, Object?>{'id': 'doc', 'name': 'Dr A'});
      // The twin saw the doctor 3 days ago (a new visit).
      await tx.insert('visits', <String, Object?>{
        'id': 'v1',
        'contact_id': 'twin',
        'doctor_id': 'doc',
        'branch_id': 'b',
        'visited_at': t.clock.now().subtract(const Duration(days: 3)).toUtc().toIso8601String(),
      });
      await tx.insert('appointments', <String, Object?>{
        'id': 'a-today',
        'branch_id': 'b',
        'doctor_id': 'doc',
        'contact_id': 'twin',
        'kind': 'new',
        'source': 'desk',
        'date': '2026-11-11',
        'status': 'booked',
      });
    });
  });
  tearDown(() => t.dispose());

  test('the follow-up advice counts the merged twin\'s last visit', () async {
    final VisitAdvice advice = await ds.advise('root', 'doc', DateTime(2026, 11, 11));
    expect(advice.kind, AppointmentKind.followUp);
  });
}
