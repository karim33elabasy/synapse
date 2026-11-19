import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/temporary_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/features/desk/data/desk_sql.dart';
import 'package:synapse/features/doctor_day/data/absence_change_writer.dart';
import 'package:synapse/features/doctor_day/data/local_absence_datasource.dart';
import 'package:synapse/features/doctor_day/data/local_doctor_day_datasource.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_entity.dart';
import 'package:synapse/features/doctor_day/domain/entities/affected_row.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_day_status_entity.dart';

import '../../helpers/test_database.dart';

/// specs/011 US6 (quickstart Q6, Q9): no patient is forgotten offline, and an absence changes or
/// ends in one step. Two local databases stand for two PCs; "sync" copies the rows each one
/// wrote into the other, as PowerSync would after both reconnect.
void main() {
  const TemporaryIdentity identity = TemporaryIdentity();
  const String doctor = 'doc-hany';
  const String branch = 'br-1';
  late TestDatabase pc1;
  late TestDatabase pc2;

  LocalAbsenceDatasource absencesOf(TestDatabase t) => LocalAbsenceDatasource(
    db: t.db,
    identity: identity,
    clock: t.clock,
    days: LocalDoctorDayDatasource(db: t.db, identity: identity, clock: t.clock),
  );

  AbsenceChangeWriter writerOf(TestDatabase t) => AbsenceChangeWriter(
    db: t.db,
    identity: identity,
    clock: t.clock,
    absences: absencesOf(t),
    days: LocalDoctorDayDatasource(db: t.db, identity: identity, clock: t.clock),
  );

  Future<void> book(TestDatabase t, String id, String date, String starts) =>
      t.db.writeTransaction((DbTransaction tx) async {
        await tx.insert('contacts', <String, Object?>{
          'id': 'c-$id',
          'code': 'LOC-B-$id',
          'full_name': 'Patient $id',
          'phone_e164': '+20100000000$id',
        });
        await tx.insert('appointments', <String, Object?>{
          'id': id,
          'branch_id': branch,
          'doctor_id': doctor,
          'contact_id': 'c-$id',
          'kind': 'new',
          'source': 'desk',
          'date': date,
          'starts': starts,
          'ends': starts.replaceRange(3, 5, '30'),
          'status': 'booked',
          'booking_mode': 'fixed_time',
        });
      });

  /// Copies the rows of [tables] that [from] has and [to] lacks.
  Future<void> sync(TestDatabase from, TestDatabase to, List<String> tables) async {
    for (final String table in tables) {
      final List<DbRow> rows = await from.db.getAll('SELECT * FROM $table');
      await to.db.writeTransaction((DbTransaction tx) async {
        for (final DbRow r in rows) {
          if (await tx.getOptional('SELECT id FROM $table WHERE id = ?', <Object?>[r['id']]) ==
              null) {
            await tx.insert(table, <String, Object?>{...r});
          }
        }
      });
    }
  }

  Future<int> undecidedOnDesk(TestDatabase t) async {
    const String today = '2026-11-11';
    final List<DbRow> rows = await t.db.getAll(DeskSql.absenceNeeds, <Object?>[
      today,
      branch,
      today,
    ]);
    return rows.isEmpty ? 0 : (rows.single['n'] as num).toInt();
  }

  setUp(() async {
    pc1 = await TestDatabase.open();
    pc2 = await TestDatabase.open();
  });
  tearDown(() async {
    await pc1.dispose();
    await pc2.dispose();
  });

  test('Q6: PC 1 records Wednesday away, PC 2 books Wednesday offline; after sync both list it '
      'as needing a decision and "Do now" counts it', () async {
    final ({String absenceId, int affected}) saved = await absencesOf(pc1).record(
      AbsenceDraft(
        doctorId: doctor,
        branchIds: const <String>[branch],
        dayBranchIds: const <String>[branch],
        from: DateTime(2026, 11, 18),
        to: DateTime(2026, 11, 18),
        reason: DayAbsenceReason.sick,
      ),
    );
    expect(saved.affected, 0);
    await book(pc2, 'w1', '2026-11-18', '11:00');

    await sync(pc1, pc2, <String>['doctor_absences', 'doctor_day_status']);
    await sync(pc2, pc1, <String>['contacts', 'appointments']);

    for (final TestDatabase pc in <TestDatabase>[pc1, pc2]) {
      final List<AffectedRow> rows = await absencesOf(pc).watchAffected(saved.absenceId).first;
      expect(rows.map((AffectedRow r) => r.appointmentId), <String>['w1']);
      expect(rows.single.decision, isNull);
      expect(await undecidedOnDesk(pc), 1);
    }
  });

  test('Q9: shorten, then end several days at two branches in one step', () async {
    final LocalAbsenceDatasource ds = absencesOf(pc1);
    await book(pc1, '1', '2026-11-12', '10:00');
    await book(pc1, '2', '2026-11-14', '10:00');
    final ({String absenceId, int affected}) saved = await ds.record(
      AbsenceDraft(
        doctorId: doctor,
        branchIds: const <String>[branch, 'br-2'],
        dayBranchIds: const <String>[branch, 'br-2'],
        from: DateTime(2026, 11, 12),
        to: DateTime(2026, 11, 15),
        reason: DayAbsenceReason.travel,
      ),
    );
    expect(saved.affected, 2);
    // An open call on the 14th (as a choice would open it).
    await pc1.db.writeTransaction(
      (DbTransaction tx) => tx.insert('call_items', <String, Object?>{
        'id': 'ci-2',
        'branch_id': branch,
        'appointment_id': '2',
        'contact_id': 'c-2',
        'absence_id': saved.absenceId,
        'date': '2026-11-14',
        'change': 'substitute',
        'status': 'open',
      }),
    );

    final int now = await writerOf(
      pc1,
    ).change(saved.absenceId, DateTime(2026, 11, 12), DateTime(2026, 11, 13));
    expect(now, 1);
    final List<DbRow> days = await pc1.db.getAll(
      'SELECT date, status FROM doctor_day_status WHERE absence_id = ? ORDER BY date, branch_id',
      <Object?>[saved.absenceId],
    );
    expect(
      days.where((DbRow r) => r['status'] == 'absent').map((DbRow r) => r['date']).toSet(),
      <String>{'2026-11-12', '2026-11-13'},
    );
    expect(days.where((DbRow r) => r['status'] == 'available'), hasLength(4));
    final DbRow? call = await pc1.db.getOptional(
      "SELECT status, outcome FROM call_items WHERE id = 'ci-2'",
    );
    expect(call?['status'], 'closed');
    expect(call?['outcome'], 'not_needed');
    expect(
      (await pc1.db.getAll(
        "SELECT id FROM audit_log WHERE action = 'doctor_absence_changed'",
      )).length,
      1,
    );

    await writerOf(pc1).end(saved.absenceId, 'The doctor is back');
    final AbsenceEntity? a = await ds.watchAbsence(saved.absenceId).first;
    expect(a?.isEnded, isTrue);
    expect(a?.endedReason, 'The doctor is back');
    final List<DbRow> stillAway = await pc1.db.getAll(
      "SELECT id FROM doctor_day_status WHERE absence_id = ? AND status = 'absent'",
      <Object?>[saved.absenceId],
    );
    expect(stillAway, isEmpty);
    // Undecided rows go back to normal: the ended absence lists nothing.
    expect(await ds.watchAffected(saved.absenceId).first, isEmpty);
    expect(await undecidedOnDesk(pc1), 0);
    final List<DbRow> events = await pc1.db.getAll(
      "SELECT contact_id FROM events WHERE event_type_key = 'doctor_absence_ended'",
    );
    expect(events.map((DbRow r) => r['contact_id']), <String>['c-1']);
  });
}
