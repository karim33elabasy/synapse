import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/features/desk/data/desk_repository_impl.dart';
import 'package:synapse/features/desk/data/local_desk_datasource.dart';
import 'package:synapse/features/desk/domain/desk_snapshot.dart';
import 'package:synapse/features/desk/domain/next_in.dart';
import 'package:synapse/features/doctors/data/models/schedule_model.dart';

import '../../../helpers/test_database.dart';

/// Desk data layer on a real local database (slice 010 T069).
void main() {
  late TestDatabase t;
  late DeskRepositoryImpl repo;
  late String day;

  setUp(() async {
    t = await TestDatabase.open();
    repo = DeskRepositoryImpl(LocalDeskDatasource(db: t.db, clock: t.clock));
    day = ScheduleModel.formatDate(ClinicTime.at(t.clock.now(), ClinicTime.clinicZone).date);
  });
  tearDown(() => t.dispose());

  /// Inserts an appointment + ticket and returns the ticket id.
  Future<String> ticketOf(String n, String status, double key) async {
    return t.db.writeTransaction((DbTransaction tx) async {
      final String a = await tx.insert('appointments', <String, Object?>{
        'branch_id': 'b',
        'doctor_id': 'd',
        'contact_id': 'c$n',
        'kind': 'new',
        'source': 'desk',
        'date': day,
        'starts': '10:00',
        'ends': '10:30',
        'status': status == 'in_room' ? 'in_room' : 'arrived',
        'confirm_state': 'none',
      });
      return tx.insert('queue_tickets', <String, Object?>{
        'appointment_id': a,
        'branch_id': 'b',
        'doctor_id': 'd',
        'contact_id': 'c$n',
        'date': day,
        'ticket_no': 'A-$n',
        'due_key': key,
        'status': status,
        'arrived_at': t.clock.now().toIso8601String(),
      });
    });
  }

  Future<DeskSnapshot> snap() => repo.watch('b', t.clock.now()).first;

  Future<String> statusOf(String id) async =>
      (await t.db.getOptional('SELECT status FROM queue_tickets WHERE id = ?', <Object?>[
            id,
          ]))!['status']!
          as String;

  Future<String?> col(String id, String c) async =>
      (await t.db.getOptional('SELECT $c FROM queue_tickets WHERE id = ?', <Object?>[id]))![c]
          as String?;

  test('Next calls the head: the one inside is done, the called one is not in the room', () async {
    final String out = await ticketOf('1', 'in_room', 1);
    final String next = await ticketOf('2', 'waiting', 2);
    final DeskSnapshot s = await snap();
    final NextInResult r = await repo.applyNextIn(planNextIn(s, 'd', out));
    expect(r, isA<Done>());
    expect(await statusOf(out), 'done');
    expect(await statusOf(next), 'called');
    expect(await col(next, 'in_room_at'), isNull);
  });

  test(
    'Next again with nobody confirming: the called one went in at the call and is done',
    () async {
      final String a = await ticketOf('1', 'waiting', 1);
      final String b = await ticketOf('2', 'waiting', 2);
      await repo.applyNextIn(planNextIn(await snap(), 'd', null));
      expect(await statusOf(a), 'called');
      final String? calledAt = await col(a, 'called_at');
      t.clock.current = t.clock.current.add(const Duration(minutes: 10));
      await repo.applyNextIn(planNextIn(await snap(), 'd', null));
      expect(await statusOf(a), 'done');
      expect(await col(a, 'in_room_at'), calledAt);
      expect(await statusOf(b), 'called');
    },
  );

  test('Went in ✓ puts the called patient in the room', () async {
    final String a = await ticketOf('1', 'waiting', 1);
    await repo.applyNextIn(planNextIn(await snap(), 'd', null));
    expect(await repo.applyNextIn(planWentIn(await snap(), a)), isA<Done>());
    expect(await statusOf(a), 'in_room');
  });

  test('another PC moved the room first: Changed and nothing written', () async {
    final String out = await ticketOf('1', 'in_room', 1);
    final String next = await ticketOf('2', 'waiting', 2);
    final DeskSnapshot s = await snap();
    final NextInPlan plan = planNextIn(s, 'd', out);
    await repo.out('d', out); // the other PC
    expect(await repo.applyNextIn(plan), isA<Changed>());
    expect(await statusOf(next), 'waiting');
  });

  test('an empty queue with nobody in the room is QueueEmpty', () async {
    final DeskSnapshot s = await snap();
    expect(await repo.applyNextIn(planNextIn(s, 'd', null)), isA<QueueEmpty>());
  });

  test('Undo within 5 s restores both tickets; after 5 s it is refused', () async {
    final String out = await ticketOf('1', 'in_room', 1);
    final String next = await ticketOf('2', 'waiting', 2);
    final NextInResult r = await repo.applyNextIn(planNextIn(await snap(), 'd', out));
    final String token = (r as Done).undo;
    t.clock.current = t.clock.current.add(const Duration(seconds: 4));
    expect(await repo.undo(token), isTrue);
    expect(await statusOf(out), 'in_room');
    expect(await statusOf(next), 'waiting');

    final NextInResult r2 = await repo.applyNextIn(planNextIn(await snap(), 'd', out));
    t.clock.current = t.clock.current.add(const Duration(seconds: 6));
    expect(await repo.undo((r2 as Done).undo), isFalse);
    expect(await statusOf(out), 'done');
  });

  test('a patient who is out with nothing recorded is listed to pay at once', () async {
    final String out = await ticketOf('1', 'in_room', 1);
    expect((await snap()).unpaidVisits, isEmpty);
    await repo.out('d', out);
    final List<UnpaidVisit> rows = (await snap()).unpaidVisits;
    expect(rows, hasLength(1));
    expect(rows.single.recorded, isFalse);
    expect(rows.single.contactId, 'c1');
    expect(rows.single.appointmentId, isNotNull);
    expect(rows.single.key, rows.single.appointmentId);
  });

  test('a recorded visit shows its balance and leaves the list once paid', () async {
    final String out = await ticketOf('1', 'in_room', 1);
    await repo.out('d', out);
    final String appt = (await snap()).unpaidVisits.single.appointmentId!;
    late String invoice;
    await t.db.writeTransaction((DbTransaction tx) async {
      final String visit = await tx.insert('visits', <String, Object?>{
        'contact_id': 'c1',
        'branch_id': 'b',
        'doctor_id': 'd',
        'appointment_id': appt,
        'visited_at': t.clock.now().toIso8601String(),
      });
      invoice = await tx.insert('invoices', <String, Object?>{
        'contact_id': 'c1',
        'branch_id': 'b',
        'visit_id': visit,
        'appointment_id': appt,
        'number': 'INV-1',
        'total_minor': 30000,
        'issued_at': t.clock.now().toIso8601String(),
      });
      await tx.insert('payments', <String, Object?>{
        'contact_id': 'c1',
        'invoice_id': invoice,
        'amount_minor': 10000,
        'receipt_no': 'R-1',
        'paid_at': t.clock.now().toIso8601String(),
      });
    });
    final UnpaidVisit row = (await snap()).unpaidVisits.single;
    expect(row.recorded, isTrue);
    expect(row.hasInvoice, isTrue);
    expect(row.balance, 20000);

    await t.db.writeTransaction((DbTransaction tx) async {
      await tx.insert('payments', <String, Object?>{
        'contact_id': 'c1',
        'invoice_id': invoice,
        'amount_minor': 20000,
        'receipt_no': 'R-2',
        'paid_at': t.clock.now().toIso8601String(),
      });
    });
    expect((await snap()).unpaidVisits, isEmpty);
  });

  test('snapshot lists a doctor with tickets today', () async {
    await ticketOf('1', 'waiting', 1);
    final DeskSnapshot s = await snap();
    expect(s.tickets, hasLength(1));
  });
}
