import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/auth/temporary_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/core/utils/numbering_service.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/queue/data/datasources/local_queue_datasource.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';
import 'package:synapse/features/queue/domain/params/queue_params.dart';

import '../../../helpers/test_database.dart';

/// The offline test for tickets (specs/004 T041): a real local database, no network.
void main() {
  late TestDatabase t;
  late LocalQueueDatasource queue;
  late NumberingService numbering;
  const TemporaryIdentity identity = TemporaryIdentity();
  const CurrentMember member = CurrentMember(
    memberId: '00000000-0000-4000-8000-000000000003',
    displayName: 'Mona',
    roleKey: RoleKey.receptionist,
    permissions: <Permission>{Permission.queueManage},
  );

  setUp(() async {
    t = await TestDatabase.open();
    numbering = NumberingService(db: t.db, identity: identity);
    queue = LocalQueueDatasource(
      db: t.db,
      identity: identity,
      clock: t.clock,
      numbering: numbering,
    );
  });
  tearDown(() => t.dispose());

  String today() {
    final DateTime d = ClinicTime.at(t.clock.now(), ClinicTime.clinicZone).date;
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  Future<AppointmentEntity> booked(int startsMin) async {
    final String date = today();
    final String id = await t.db.writeTransaction(
      (DbTransaction tx) => tx.insert('appointments', <String, Object?>{
        'branch_id': 'b',
        'doctor_id': 'd',
        'contact_id': 'c$startsMin',
        'kind': 'new',
        'source': 'desk',
        'date': date,
        'starts':
            '${(startsMin ~/ 60).toString().padLeft(2, '0')}:${(startsMin % 60).toString().padLeft(2, '0')}',
        'ends': '23:55',
        'status': 'booked',
        'confirm_state': 'none',
      }),
    );
    return AppointmentEntity(
      id: id,
      branchId: 'b',
      doctorId: 'd',
      contactId: 'c$startsMin',
      kind: AppointmentKind.newVisit,
      source: AppointmentSource.desk,
      date: date,
      status: AppointmentStatus.booked,
      startsMin: startsMin,
      endsMin: startsMin + 30,
    );
  }

  Future<TicketEntity> arrive(AppointmentEntity a) =>
      queue.arrive(ArriveParams(member: member, appointment: a, settings: const BookingSettings()));

  test('two arrivals get A-1 and A-2; after a lost counter the next is A-3', () async {
    expect((await arrive(await booked(600))).ticketNo, 'A-1');
    expect((await arrive(await booked(630))).ticketNo, 'A-2');
    await t.db.writeTransaction(
      (DbTransaction tx) => tx.executeLocal('DELETE FROM local_counters'),
    );
    await numbering.reconcileTickets(today());
    expect((await arrive(await booked(660))).ticketNo, 'A-3');
  });

  test('an undone ticket keeps its number and it is never given again', () async {
    final TicketEntity first = await arrive(await booked(600));
    await queue.undoArrival(
      TicketActionParams(member: member, ticket: first, reasonCode: 'booked_by_mistake'),
    );
    final DbRow? row = await t.db.getOptional(
      'SELECT ticket_no, status FROM queue_tickets WHERE id = ?',
      <Object?>[first.id],
    );
    expect(row?['status'], 'undone');
    expect(row?['ticket_no'], 'A-1');
    expect((await arrive(await booked(630))).ticketNo, 'A-2');
  });

  test('the arrival is queued for upload with its event and the appointment change', () async {
    await arrive(await booked(600));
    Future<int> count(String like) async =>
        (await t.db.getAll('SELECT 1 FROM ps_crud WHERE data LIKE ?', <Object?>[like])).length;
    expect(await count('%queue_tickets%'), 1);
    expect(await count('%patient_arrived%'), 1);
    expect(await count('%"status":"arrived"%'), 1);
  });

  group('a walk-in opens with the fee service, so it pays when added', () {
    Future<void> seed() => t.db.writeTransaction((DbTransaction tx) async {
      await tx.insert('doctors', <String, Object?>{'id': 'd', 'department_id': 'dep'});
      for (final (String id, String type) in <(String, String)>[
        ('svc_consult', 'consultation'),
        ('svc_follow', 'follow_up'),
      ]) {
        await tx.insert('catalog_items', <String, Object?>{
          'id': id,
          'kind': 'service',
          'service_type': type,
          'department_id': 'dep',
          'is_active': 1,
          'name': id,
        });
      }
    });

    Future<String?> itemOf(TicketEntity ticket) async =>
        (await t.db.getOptional(
              'SELECT a.item_id AS item_id FROM queue_tickets q JOIN appointments a '
              'ON a.id = q.appointment_id WHERE q.id = ?',
              <Object?>[ticket.id],
            ))?['item_id']
            as String?;

    WalkInParams walkIn({bool followUp = false, bool free = false}) => WalkInParams(
      member: member,
      contactId: 'c1',
      doctorId: 'd',
      branchId: 'b',
      settings: const BookingSettings(),
      isFollowUp: followUp,
      freeFollowUp: free,
    );

    test('a new visit gets the consultation of the doctor specialty', () async {
      await seed();
      expect(await itemOf(await queue.addWalkIn(walkIn())), 'svc_consult');
    });

    test('a paid follow-up gets the follow-up service; a free one gets none', () async {
      await seed();
      expect(await itemOf(await queue.addWalkIn(walkIn(followUp: true))), 'svc_follow');
      expect(await itemOf(await queue.addWalkIn(walkIn(followUp: true, free: true))), isNull);
    });

    test('a clinic with no consultation service still adds the walk-in', () async {
      expect(await itemOf(await queue.addWalkIn(walkIn())), isNull);
    });
  });
}
