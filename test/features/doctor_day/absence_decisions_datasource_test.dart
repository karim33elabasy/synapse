import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/temporary_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/utils/numbering_service.dart';
import 'package:synapse/features/booking/data/datasources/local_booking_datasource.dart';
import 'package:synapse/features/doctor_day/data/local_absence_datasource.dart';
import 'package:synapse/features/doctor_day/data/local_absence_decisions_datasource.dart';
import 'package:synapse/features/doctor_day/data/local_doctor_day_datasource.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_decision.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_entity.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_failures.dart';
import 'package:synapse/features/doctor_day/domain/entities/affected_row.dart';
import 'package:synapse/features/doctor_day/domain/params/absence_decision_params.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_day_status_entity.dart';
import 'package:synapse/features/queue/data/datasources/local_queue_datasource.dart';

import '../../helpers/test_database.dart';

/// Deciding for each patient (specs/011 US2, quickstart Q3–Q4) in a real local database: a
/// substitute covers in place and the row reads decided on the list; "Change choice" puts the
/// booking back; a cancel is undone; a second choice on a decided row is refused.
void main() {
  late TestDatabase t;
  late LocalAbsenceDatasource absences;
  late LocalAbsenceDecisionsDatasource decisions;
  const TemporaryIdentity identity = TemporaryIdentity();
  const String hany = 'doc-hany';
  const String mona = 'doc-mona';
  const String branch = 'br-1';

  Future<void> book(String id, String starts) async {
    await t.db.writeTransaction((DbTransaction tx) async {
      await tx.insert('contacts', <String, Object?>{
        'id': 'c-$id',
        'code': 'LOC-A-$id',
        'full_name': 'Patient $id',
        'phone_e164': '+20100000000$id',
      });
      await tx.insert('appointments', <String, Object?>{
        'id': id,
        'branch_id': branch,
        'doctor_id': hany,
        'contact_id': 'c-$id',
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

  DecisionWrite write(AbsenceEntity a, AffectedRow r, RowChoice c) => DecisionWrite(
    params: DecideRowParams(member: null, absence: a, row: r, choice: c, reasonText: 'Sick'),
  );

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
  });
  tearDown(() => t.dispose());

  test('Q3: a substitute covers in place; Change choice gives the booking back', () async {
    await book('1', '10:00');
    final AbsenceEntity a = await away();
    final AbsenceDecision d = await decisions.decide(
      write(a, await rowOf(a, '1'), const RowChoice.substitute(mona)),
    );
    expect(d.round, 0);
    final DbRow? appt = await t.db.getOptional(
      'SELECT doctor_id, covered_for_doctor_id, starts FROM appointments WHERE id = ?',
      <Object?>['1'],
    );
    expect(appt?['doctor_id'], mona);
    expect(appt?['covered_for_doctor_id'], hany);
    expect(appt?['starts'], '10:00');

    final AffectedRow decided = await rowOf(a, '1');
    expect(decided.state, AffectedState.decided);
    expect(decided.decision?.substituteDoctorId, mona);

    await expectLater(
      decisions.decide(write(a, decided, const RowChoice.cancel())),
      throwsA(isA<AlreadyDecidedFailure>()),
    );

    final AbsenceDecision keep = await decisions.undo(
      UndoWrite(
        params: UndoDecisionParams(member: null, absence: a, row: decided),
      ),
    );
    expect(keep.kind, AbsenceChoiceKind.keep);
    expect(keep.reversesId, d.id);
    final DbRow? back = await t.db.getOptional(
      'SELECT doctor_id, covered_for_doctor_id FROM appointments WHERE id = ?',
      <Object?>['1'],
    );
    expect(back?['doctor_id'], hany);
    expect(back?['covered_for_doctor_id'], isNull);
    expect((await rowOf(a, '1')).state, AffectedState.needsDecision);
    final List<DbRow> audit = await t.db.getAll(
      "SELECT entity_id FROM audit_log WHERE action = 'absence_decision_reversed'",
    );
    expect(audit.single['entity_id'], '1');
  });

  test('Q4: a cancel stays listed as decided and Change choice books the patient again', () async {
    await book('2', '11:00');
    final AbsenceEntity a = await away();
    await decisions.decide(write(a, await rowOf(a, '2'), const RowChoice.cancel()));
    final DbRow? cancelled = await t.db.getOptional(
      'SELECT status, cancel_reason_code FROM appointments WHERE id = ?',
      <Object?>['2'],
    );
    expect(cancelled?['status'], 'cancelled');
    expect(cancelled?['cancel_reason_code'], 'doctor_absent');

    final AffectedRow row = await rowOf(a, '2');
    expect(row.liveDecision, 'cancel');

    final AbsenceDecision keep = await decisions.undo(
      UndoWrite(
        params: UndoDecisionParams(member: null, absence: a, row: row),
      ),
    );
    expect(keep.round, 1);
    final DbRow? again = await t.db.getOptional(
      'SELECT status FROM appointments WHERE id = ?',
      <Object?>['2'],
    );
    expect(again?['status'], 'booked');

    // A new choice after "Change choice" takes the next round.
    final AbsenceDecision next = await decisions.decide(
      write(a, await rowOf(a, '2'), const RowChoice.substitute(mona)),
    );
    expect(next.round, 2);
    expect(next.reversesId, keep.id);
  });
}
