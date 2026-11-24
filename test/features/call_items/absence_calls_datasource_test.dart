import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/temporary_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/builtin_tags.dart';
import 'package:synapse/core/utils/numbering_service.dart';
import 'package:synapse/features/booking/data/datasources/local_booking_datasource.dart';
import 'package:synapse/features/call_items/data/local_call_items_datasource.dart';
import 'package:synapse/features/call_items/domain/call_grouping.dart';
import 'package:synapse/features/call_items/domain/call_item.dart';
import 'package:synapse/features/desk/data/desk_sql.dart';
import 'package:synapse/features/doctor_day/data/local_absence_datasource.dart';
import 'package:synapse/features/doctor_day/data/local_absence_decisions_datasource.dart';
import 'package:synapse/features/doctor_day/data/local_doctor_day_datasource.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_decision.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_entity.dart';
import 'package:synapse/features/doctor_day/domain/entities/affected_row.dart';
import 'package:synapse/features/doctor_day/domain/params/absence_decision_params.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_day_status_entity.dart';
import 'package:synapse/features/queue/data/datasources/local_queue_datasource.dart';

import '../../helpers/test_database.dart';

/// The call list of an absence in a real local database (specs/011 US3, quickstart Q5): each
/// choice opens the patient's call in the same write, grouped per patient; marks are kept per item
/// with their attempts; Wrong number puts "Check phone" on the patient; Change choice closes the
/// call as not needed. The Desk's "needs a decision" count reads the same tables.
void main() {
  late TestDatabase t;
  late LocalAbsenceDatasource absences;
  late LocalAbsenceDecisionsDatasource decisions;
  late LocalCallItemsDatasource calls;
  const TemporaryIdentity identity = TemporaryIdentity();
  const String hany = 'doc-hany';
  const String mona = 'doc-mona';
  const String branch = 'br-1';

  Future<void> book(String id, String starts, {String contact = 'c-1'}) async {
    await t.db.writeTransaction((DbTransaction tx) async {
      if (await tx.getOptional('SELECT id FROM contacts WHERE id = ?', <Object?>[contact]) ==
          null) {
        await tx.insert('contacts', <String, Object?>{
          'id': contact,
          'code': 'LOC-A-$contact',
          'full_name': 'Patient $contact',
          'phone_e164': '+201000000001',
        });
      }
      await tx.insert('appointments', <String, Object?>{
        'id': id,
        'branch_id': branch,
        'doctor_id': hany,
        'contact_id': contact,
        'kind': 'new',
        'source': 'desk',
        'date': '2026-11-12',
        'starts': starts,
        'ends': starts.replaceRange(3, 5, '30'),
        'status': 'booked',
        'booking_mode': 'fixed_time',
      });
    });
  }

  Future<AbsenceEntity> away() async {
    final ({String absenceId, int affected}) saved = await absences.record(
      AbsenceDraft(
        doctorId: hany,
        branchIds: const <String>[branch],
        dayBranchIds: const <String>[branch],
        from: DateTime(2026, 11, 12),
        to: DateTime(2026, 11, 12),
        reason: DayAbsenceReason.sick,
      ),
    );
    return (await absences.watchAbsence(saved.absenceId).first)!;
  }

  Future<AffectedRow> rowOf(AbsenceEntity a, String id) async =>
      (await absences.watchAffected(a.id).first).firstWhere(
        (AffectedRow r) => r.appointmentId == id,
      );

  Future<AbsenceDecision> decide(
    AbsenceEntity a,
    String id,
    RowChoice c, {
    int? old,
    int? now,
  }) async => decisions.decide(
    DecisionWrite(
      params: DecideRowParams(
        member: null,
        absence: a,
        row: await rowOf(a, id),
        choice: c,
        reasonText: 'Sick',
      ),
      oldPriceMinor: old,
      newPriceMinor: now,
    ),
  );

  Future<CallGroup> groupOf(AbsenceEntity a) async =>
      CallGrouping.group(await calls.watchAbsence(a.id).first).single;

  Future<int> undecided(String branchId) async {
    final List<DbRow> rows = await t.db.getAll(DeskSql.absenceNeeds, <Object?>[
      '2026-11-12',
      branchId,
      '2026-11-12',
    ]);
    return rows.isEmpty ? 0 : (rows.single['n'] as num).toInt();
  }

  setUp(() async {
    t = await TestDatabase.open();
    absences = LocalAbsenceDatasource(
      db: t.db,
      identity: identity,
      clock: t.clock,
      days: LocalDoctorDayDatasource(db: t.db, identity: identity, clock: t.clock),
    );
    decisions = LocalAbsenceDecisionsDatasource(
      db: t.db,
      identity: identity,
      clock: t.clock,
      booking: LocalBookingDatasource(db: t.db, identity: identity, clock: t.clock),
      queue: LocalQueueDatasource(
        db: t.db,
        identity: identity,
        clock: t.clock,
        numbering: NumberingService(db: t.db, identity: identity),
      ),
    );
    calls = LocalCallItemsDatasource(db: t.db, identity: identity, clock: t.clock);
  });
  tearDown(() => t.dispose());

  test('Q5: one call per patient; three no-answers, then told closes every booking', () async {
    await book('1', '10:00');
    await book('2', '12:00');
    final AbsenceEntity a = await away();
    expect(await undecided(branch), 2);
    expect(await undecided('br-other'), 0, reason: 'another branch sees nothing');

    await decide(a, '1', const RowChoice.substitute(mona), old: 30000, now: 35000);
    await decide(a, '2', const RowChoice.cancel());
    expect(await undecided(branch), 0);

    CallGroup g = await groupOf(a);
    expect(g.key, '${a.id}|c-1');
    expect(g.items.map((CallItem c) => c.appointment.id), <String>['1', '2']);
    expect(g.items.first.change, CallChange.substitute);
    expect(g.items.first.newDoctorId, mona);
    expect(g.items.first.newPriceMinor, 35000);
    expect(g.items.first.sourceId, isNull, reason: 'absence calls hang off the absence');
    expect(g.items.last.change, CallChange.cancelled);
    expect(g.state, CallGroupState.toCall);

    for (int i = 0; i < 3; i++) {
      await calls.markGroup(await groupOf(a), CallMark.noAnswer);
    }
    g = await groupOf(a);
    expect(g.state, CallGroupState.couldNotReach);
    expect(
      (await t.db.getAll("SELECT id FROM reminder_calls WHERE outcome = 'no_answer'")).length,
      6,
      reason: 'one attempt per booking each time',
    );

    await calls.markGroup(g, CallMark.told);
    g = await groupOf(a);
    expect(g.state, CallGroupState.told);
    expect(g.items.every((CallItem c) => c.closed && c.outcome == CallItemOutcome.told), isTrue);
    final List<DbRow> events = await t.db.getAll(
      "SELECT id FROM events WHERE event_type_key = 'absence_call_outcome'",
    );
    expect(events, hasLength(4), reason: 'one history row per mark of the patient');

    // Told: the choice can no longer be changed (specs/011 R8).
    expect((await rowOf(a, '1')).told, isTrue);
  });

  test('Wrong number closes the call and puts "Check phone" on the patient', () async {
    // The built-in flag became a tag with the same id (specs/016 T037).
    final String flag = BuiltinTags.checkPhoneIdOf(identity.orgId);
    await t.db.writeTransaction((DbTransaction tx) async {
      await tx.insert('tags', <String, Object?>{
        'id': flag,
        'key': 'flag_check_phone_abc123',
        'name_en': 'Check phone',
        'name_ar': 'مراجعة رقم التليفون',
        'color_index': 1,
        'kind': 'normal',
        'owner': 'clinic',
        'sort': 2,
      });
    });
    await book('1', '10:00');
    final AbsenceEntity a = await away();
    await decide(a, '1', const RowChoice.cancel());
    await calls.markGroup(await groupOf(a), CallMark.wrongNumber);

    final CallGroup g = await groupOf(a);
    expect(g.state, CallGroupState.wrongNumber);
    expect(g.canMark, isFalse);
    final DbRow? link = await t.db.getOptional(
      'SELECT added_by_kind FROM contact_tags WHERE contact_id = ? AND tag_id = ?',
      <Object?>['c-1', flag],
    );
    expect(link, isNotNull);
    expect(link!['added_by_kind'], 'member');
    final DbRow? attempt = await t.db.getOptional(
      "SELECT outcome FROM reminder_calls WHERE rule_key = 'doctor_absent'",
    );
    expect(attempt?['outcome'], 'wrong_number');
  });

  test('Change choice closes the call as not needed; the next choice opens a new one', () async {
    await book('1', '10:00');
    final AbsenceEntity a = await away();
    await decide(a, '1', const RowChoice.substitute(mona));
    await decisions.undo(
      UndoWrite(
        params: UndoDecisionParams(member: null, absence: a, row: await rowOf(a, '1')),
      ),
    );
    CallGroup g = await groupOf(a);
    expect(g.state, CallGroupState.notNeeded);
    expect(g.first.outcome, CallItemOutcome.notNeeded);

    await decide(a, '1', const RowChoice.cancel());
    g = await groupOf(a);
    expect(g.items, hasLength(2));
    expect(g.state, CallGroupState.toCall);
    expect(g.openItems.single.change, CallChange.cancelled);
  });
}
