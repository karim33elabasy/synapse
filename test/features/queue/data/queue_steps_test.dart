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
import 'package:synapse/features/queue/data/datasources/queue_sql.dart';
import 'package:synapse/features/queue/data/models/ticket_model.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';
import 'package:synapse/features/queue/domain/params/queue_params.dart';
import 'package:synapse/features/queue/domain/rules/queue_flow.dart';

import '../../../helpers/test_database.dart';

/// The queue flow review rules on a real local database: "Not here ✗" (back after N, misses
/// counted, the next one called in the same step).
void main() {
  late TestDatabase t;
  late LocalQueueDatasource queue;
  const TemporaryIdentity identity = TemporaryIdentity();
  const CurrentMember member = CurrentMember(
    memberId: '00000000-0000-4000-8000-000000000003',
    displayName: 'Mona',
    roleKey: RoleKey.receptionist,
    permissions: <Permission>{Permission.queueManage},
  );

  setUp(() async {
    t = await TestDatabase.open();
    queue = LocalQueueDatasource(
      db: t.db,
      identity: identity,
      clock: t.clock,
      numbering: NumberingService(db: t.db, identity: identity),
    );
  });
  tearDown(() => t.dispose());

  String today() {
    final DateTime d = ClinicTime.at(t.clock.now(), ClinicTime.clinicZone).date;
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  int minute() => ClinicTime.at(t.clock.now(), ClinicTime.clinicZone).minutes;

  /// Books and checks in a patient; arrivals a minute apart keep their order.
  Future<TicketEntity> arrived(String who) async {
    final String date = today();
    final String id = await t.db.writeTransaction(
      (DbTransaction tx) => tx.insert('appointments', <String, Object?>{
        'branch_id': 'b',
        'doctor_id': 'd',
        'contact_id': 'c$who',
        'kind': 'walk_in',
        'booking_mode': 'walk_in',
        'source': 'desk',
        'date': date,
        'status': 'booked',
        'confirm_state': 'none',
      }),
    );
    t.clock.current = t.clock.current.add(const Duration(minutes: 1));
    return queue.arrive(
      ArriveParams(
        member: member,
        appointment: AppointmentEntity(
          id: id,
          branchId: 'b',
          doctorId: 'd',
          contactId: 'c$who',
          kind: AppointmentKind.walkIn,
          source: AppointmentSource.desk,
          date: date,
          status: AppointmentStatus.booked,
          bookingMode: AppointmentBookingMode.walkIn,
        ),
        settings: const BookingSettings(),
      ),
    );
  }

  Future<List<TicketEntity>> tickets() async =>
      (await t.db.getAll(QueueSql.doctorTickets, <Object?>['d', today()]))
          .map(TicketModel.fromRow)
          .toList();

  Future<TicketEntity> ticket(String id) async =>
      (await tickets()).firstWhere((TicketEntity x) => x.id == id);

  /// "Next" for doctor d, as the Desk does it.
  Future<void> next() async {
    final List<TicketEntity> all = await tickets();
    await queue.applyRoomPlan(
      planNext(
        tickets: all,
        doctorId: 'd',
        expectedInRoomTicketId: QueueLine.inRoom(all, 'd')?.id,
        rule: QueueRule.firstDue,
        clinicMinute: minute(),
      ),
    );
  }

  Future<NextInResult> notHere(TicketEntity x, NotHereChoice choice) async {
    final List<TicketEntity> all = await tickets();
    return queue.notHere(
      NotHereParams(
        member: member,
        ticket: x,
        ordered: QueueLine.waiting(all, 'd', QueueRule.firstDue, minute()),
        choice: choice,
        clinicMinute: minute(),
        callNext: planNext(
          tickets: all,
          doctorId: 'd',
          expectedInRoomTicketId: QueueLine.inRoom(all, 'd')?.id,
          rule: QueueRule.firstDue,
          clinicMinute: minute(),
          finishRoom: false,
          skip: x.id,
        ),
      ),
    );
  }

  test('Not here: back after 2 patients, the miss is counted, the next one is called', () async {
    final TicketEntity a = await arrived('a');
    final TicketEntity b = await arrived('b');
    await arrived('c');
    final TicketEntity d = await arrived('d');
    await next();
    expect((await ticket(a.id)).status, TicketStatus.called);

    expect(await notHere(await ticket(a.id), NotHereChoice.backAfterN), isA<Done>());
    final TicketEntity back = await ticket(a.id);
    expect(back.status, TicketStatus.waiting);
    expect(back.missCount, 1);
    expect((await ticket(b.id)).status, TicketStatus.called);
    final List<String> line = QueueLine.of(
      await tickets(),
      'd',
      QueueRule.firstDue,
      minute(),
    ).map((TicketEntity x) => x.id).toList();
    // b (called), c, then a: after the next two patients, before d.
    expect(line.indexOf(a.id), 2);
    expect(line.last, d.id);
    expect(notHereNeedsChoice(back), isTrue);
  });

  test('Not here a second time: "Mark as left" ends the visit as did not come', () async {
    final TicketEntity a = await arrived('a');
    await arrived('b');
    await next();
    await notHere(await ticket(a.id), NotHereChoice.backAfterN);
    await next(); // b was called and nobody confirmed: b is done, a is called again
    expect((await ticket(a.id)).status, TicketStatus.called);
    await notHere(await ticket(a.id), NotHereChoice.left);
    final DbRow? row = await t.db.getOptional(
      'SELECT t.status, t.miss_count, a.status AS appt FROM queue_tickets t '
      'JOIN appointments a ON a.id = t.appointment_id WHERE t.id = ?',
      <Object?>[a.id],
    );
    expect(row!['status'], 'left');
    expect(row['miss_count'], 2);
    expect(row['appt'], 'no_show');
  });
}
