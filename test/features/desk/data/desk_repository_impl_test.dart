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

  test('Next in moves the room: outgoing done, incoming in room', () async {
    final String out = await ticketOf('1', 'in_room', 1);
    final String next = await ticketOf('2', 'waiting', 2);
    final DeskSnapshot s = await snap();
    final NextInResult r = await repo.applyNextIn(planNextIn(s, 'd', out));
    expect(r, isA<Done>());
    expect(await statusOf(out), 'done');
    expect(await statusOf(next), 'in_room');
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

  test('snapshot lists a doctor with tickets today', () async {
    await ticketOf('1', 'waiting', 1);
    final DeskSnapshot s = await snap();
    expect(s.tickets, hasLength(1));
  });
}
