import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/auth/temporary_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/failure/failure.dart';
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
import 'package:synapse/features/queue/domain/rules/step_history.dart';

import '../../../helpers/test_database.dart';

/// The queue flow review rules on a real local database: "Not here ✗" (back after N, misses
/// counted, the next one called in the same step) and "Undo last step" any time today.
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

  /// Books and checks in a patient; arrivals a minute apart keep their order. [walkIn] false: a
  /// booked visit.
  Future<TicketEntity> arrived(String who, {bool walkIn = true}) async {
    final String date = today();
    final String id = await t.db.writeTransaction(
      (DbTransaction tx) => tx.insert('appointments', <String, Object?>{
        'branch_id': 'b',
        'doctor_id': 'd',
        'contact_id': 'c$who',
        'kind': walkIn ? 'walk_in' : 'new',
        'booking_mode': walkIn ? 'walk_in' : null,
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
          kind: walkIn ? AppointmentKind.walkIn : AppointmentKind.newVisit,
          source: AppointmentSource.desk,
          date: date,
          status: AppointmentStatus.booked,
          bookingMode: walkIn ? AppointmentBookingMode.walkIn : AppointmentBookingMode.fixedTime,
        ),
        settings: const BookingSettings(),
      ),
    );
  }

  Future<List<TicketEntity>> tickets() async => (await t.db.getAll(
    QueueSql.doctorTickets,
    <Object?>['d', today()],
  )).map(TicketModel.fromRow).toList();

  Future<TicketEntity> ticket(String id) async =>
      (await tickets()).firstWhere((TicketEntity x) => x.id == id);

  /// "Next" for doctor d, as the Desk does it (a few seconds after the last step).
  Future<void> next() async {
    t.clock.current = t.clock.current.add(const Duration(seconds: 30));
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
    t.clock.current = t.clock.current.add(const Duration(seconds: 30));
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

  /// "Undo last step" on [id], as the screens do it: read the last step, then revert that one.
  Future<LastStep> undoLast(String id) async {
    final LastStep step = (await queue.lastStepOf(id))!;
    return queue.undoLastStep(UndoStepParams(member: member, ticketId: id, expectedKey: step.key));
  }

  Future<String?> apptStatus(TicketEntity x) async =>
      (await t.db.getOptional('SELECT status FROM appointments WHERE id = ?', <Object?>[
            x.appointmentId,
          ]))?['status']
          as String?;

  Future<void> undoArrival(TicketEntity x) => queue.undoArrival(
    TicketActionParams(
      member: member,
      ticket: x,
      reasonCode: 'mistake',
      reasonText: 'wrong patient',
    ),
  );

  Future<String?> ticketStatus(TicketEntity x) async =>
      (await t.db.getOptional('SELECT status FROM queue_tickets WHERE id = ?', <Object?>[
            x.id,
          ]))?['status']
          as String?;

  test('"Undo last step" never undoes an arrival (review E, B2)', () async {
    final TicketEntity a = await arrived('a', walkIn: false);
    expect(await queue.lastStepOf(a.id), isNull);
    await expectLater(
      queue.undoLastStep(UndoStepParams(member: member, ticketId: a.id, expectedKey: 'x')),
      throwsA(isA<StepChangedFailure>()),
    );
    expect(await ticketStatus(a), 'waiting');
    expect(await apptStatus(a), 'arrived');
  });

  test(
    'wrong patient marked arrived: "Undo arrival" with a reason makes the booking "booked" again',
    () async {
      final TicketEntity wrong = await arrived('a', walkIn: false);
      await undoArrival(wrong);
      expect(await ticketStatus(wrong), 'undone');
      expect(await apptStatus(wrong), 'booked');
    },
  );

  test('undoing a walk-in arrival cancels the walk-in appointment it made (no orphan)', () async {
    final TicketEntity k = await arrived('k');
    await undoArrival(k);
    final DbRow? appt = await t.db.getOptional(
      'SELECT status, cancel_reason_code, cancel_reason_text FROM appointments WHERE id = ?',
      <Object?>[k.appointmentId],
    );
    expect(appt!['status'], 'cancelled');
    expect(appt['cancel_reason_code'], LocalQueueDatasource.arrivalUndoneReason);
    expect(appt['cancel_reason_text'], 'wrong patient');
  });

  test(
    'K-1/K-2 replay: repeated undo on the called patient stops at waiting; nobody is un-arrived',
    () async {
      final TicketEntity k1 = await arrived('k1');
      final TicketEntity k2 = await arrived('k2');
      await next(); // k1 called
      await next(); // k1 done (assumed), k2 called
      await notHere(await ticket(k2.id), NotHereChoice.backAfterN);
      expect((await undoLast(k2.id)).kind, StepKind.notHere);
      expect((await undoLast(k2.id)).kind, StepKind.called);
      expect(await queue.lastStepOf(k2.id), isNull);
      expect(await ticketStatus(k2), 'waiting');
      expect(await apptStatus(k2), 'arrived');
      // "Next" (k1 out + k2 called) is undone as one action (review E item 11): k1 is called again.
      expect(await ticketStatus(k1), 'called');
    },
  );

  test('the 5-second room Undo writes one audit row for the whole action', () async {
    await arrived('a');
    await arrived('b');
    t.clock.current = t.clock.current.add(const Duration(seconds: 30));
    final List<TicketEntity> all = await tickets();
    final NextInResult r = await queue.applyRoomPlan(
      planNext(
        tickets: all,
        doctorId: 'd',
        expectedInRoomTicketId: QueueLine.inRoom(all, 'd')?.id,
        rule: QueueRule.firstDue,
        clinicMinute: minute(),
      ),
    );
    expect(r, isA<Done>());
    expect(await queue.undoRoom((r as Done).undo), isTrue);
    final DbRow? audit = await t.db.getOptional(
      "SELECT COUNT(*) AS n FROM audit_log WHERE action = 'queue_step_undone' "
      "AND diff LIKE '%room_action%'",
    );
    expect(audit!['n'], 1);
  });

  test('a patient still waiting after midnight is not closed before the clinic day ends', () async {
    // 21:46 Cairo arrival, then the Desk opens again at 00:16 Cairo (review E side finding).
    t.clock.current = DateTime.utc(2026, 11, 26, 19, 46);
    final TicketEntity k = await arrived('k');
    t.clock.current = DateTime.utc(2026, 11, 26, 22, 16);
    expect(await queue.closePastDays(), 0);
    expect(await ticketStatus(k), 'waiting');
    t.clock.current = DateTime.utc(2026, 11, 27, 4, 30); // 06:30 Cairo
    expect(await queue.closePastDays(), 1);
    expect(await ticketStatus(k), 'left');
  });

  test(
    'called by mistake, then not here by mistake: each undo goes one step back, same place',
    () async {
      final TicketEntity a = await arrived('a');
      await arrived('b');
      await arrived('c');
      await next();
      await notHere(await ticket(a.id), NotHereChoice.backAfterN);
      // "Not here" was a mistake: a is called again, in its original place, the miss forgotten.
      expect((await undoLast(a.id)).kind, StepKind.notHere);
      TicketEntity back = await ticket(a.id);
      expect(back.status, TicketStatus.called);
      expect(back.missCount, 0);
      expect(back.dueKey, a.dueKey);
      // The call was a mistake too: waiting again, still first in its own place.
      expect((await undoLast(a.id)).kind, StepKind.called);
      back = await ticket(a.id);
      expect(back.status, TicketStatus.waiting);
      expect(back.pinned, isFalse);
      final DbRow? audit = await t.db.getOptional(
        "SELECT COUNT(*) AS n FROM audit_log WHERE action = 'queue_step_undone' AND entity_id = ?",
        <Object?>[a.id],
      );
      expect(audit!['n'], 2);
    },
  );

  test(
    'marked done by mistake: back in the room; refused while another patient is inside',
    () async {
      final TicketEntity a = await arrived('a');
      final TicketEntity b = await arrived('b');
      Future<void> wentIn(TicketEntity x) async {
        final List<TicketEntity> all = await tickets();
        await queue.applyRoomPlan(
          planRoom(
            tickets: all,
            doctorId: 'd',
            expectedInRoomTicketId: QueueLine.inRoom(all, 'd')?.id,
            rule: QueueRule.firstDue,
            clinicMinute: minute(),
            sendIn: x.id,
          ),
        );
      }

      await next(); // a called
      await wentIn(a);
      await next(); // a done (out), b called
      await wentIn(b);
      expect((await ticket(a.id)).status, TicketStatus.done);
      await expectLater(undoLast(a.id), throwsA(isA<RoomTakenFailure>()));
      expect((await undoLast(b.id)).kind, StepKind.wentIn); // b went in by mistake: called again
      expect((await undoLast(a.id)).kind, StepKind.done);
      expect((await ticket(a.id)).status, TicketStatus.inRoom);
      expect(await apptStatus(a), 'in_room');
    },
  );

  test('an arrival with money paid is not undone until the money is refunded', () async {
    final TicketEntity a = await arrived('a');
    await t.db.writeTransaction((DbTransaction tx) async {
      final String inv = await tx.insert('invoices', <String, Object?>{
        'appointment_id': a.appointmentId,
        'contact_id': a.contactId,
      });
      await tx.insert('payments', <String, Object?>{
        'invoice_id': inv,
        'amount_minor': 30000,
        'kind': 'payment',
      });
    });
    await expectLater(undoArrival(a), throwsA(isA<MoneyOnVisitFailure>()));
    expect(await apptStatus(a), 'arrived');
  });
}
