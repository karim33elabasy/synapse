import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/temporary_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/features/doctor_day/data/local_absence_datasource.dart';
import 'package:synapse/features/doctor_day/data/local_doctor_day_datasource.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_entity.dart';
import 'package:synapse/features/doctor_day/domain/entities/affected_row.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_day_status_entity.dart';

import '../../helpers/test_database.dart';

/// Recording an absence (specs/011 US1, quickstart Q1–Q2): the record, its day rows, the audit and
/// history rows, and the live affected list, in a real local database.
void main() {
  late TestDatabase t;
  late LocalAbsenceDatasource ds;
  const TemporaryIdentity identity = TemporaryIdentity();
  const String doctor = 'doc-hany';
  const String branch = 'br-1';

  Future<void> book(String id, String date, String starts, {String status = 'booked'}) async {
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
        'doctor_id': doctor,
        'contact_id': 'c-$id',
        'kind': 'new',
        'source': 'desk',
        'date': date,
        'starts': starts,
        'ends': starts.replaceRange(3, 5, '30'),
        'status': status,
        'booking_mode': 'fixed_time',
      });
    });
  }

  setUp(() async {
    t = await TestDatabase.open();
    final LocalDoctorDayDatasource days = LocalDoctorDayDatasource(
      db: t.db,
      identity: identity,
      clock: t.clock,
    );
    ds = LocalAbsenceDatasource(db: t.db, identity: identity, clock: t.clock, days: days);
  });
  tearDown(() => t.dispose());

  test(
    'Q1: one day away writes the absence, its day row, an audit row and lists the bookings',
    () async {
      await book('1', '2026-11-12', '10:00');
      await book('2', '2026-11-12', '19:00');
      await book('3', '2026-11-12', '11:00', status: 'cancelled');
      final ({String absenceId, int affected}) saved = await ds.record(
        AbsenceDraft(
          doctorId: doctor,
          branchIds: const <String>[branch],
          dayBranchIds: const <String>[branch],
          from: DateTime(2026, 11, 12),
          to: DateTime(2026, 11, 12),
          reason: DayAbsenceReason.sick,
        ),
      );
      expect(saved.affected, 2);

      final List<DbRow> dayRows = await t.db.getAll(
        'SELECT status, absence_id, reason_code, from_min FROM doctor_day_status WHERE doctor_id = ?',
        <Object?>[doctor],
      );
      expect(dayRows, hasLength(1));
      expect(dayRows.single['status'], 'absent');
      expect(dayRows.single['absence_id'], saved.absenceId);
      expect(dayRows.single['from_min'], isNull);

      final List<DbRow> audit = await t.db.getAll(
        "SELECT entity_id FROM audit_log WHERE action = 'doctor_absence_set'",
      );
      expect(audit.single['entity_id'], saved.absenceId);
      final List<DbRow> events = await t.db.getAll(
        "SELECT contact_id FROM events WHERE event_type_key = 'doctor_absence_set' ORDER BY contact_id",
      );
      expect(events.map((DbRow r) => r['contact_id']), <String>['c-1', 'c-2']);

      final List<AffectedRow> rows = await ds.watchAffected(saved.absenceId).first;
      expect(rows.map((AffectedRow r) => r.appointmentId), <String>['1', '2']);
      expect(rows.first.patientName, 'Patient 1');
      expect(rows.first.phones, <String>['+201000000001']);
    },
  );

  test('Q2: part of a day lists only the evening and keeps the window on the day row', () async {
    await book('1', '2026-11-12', '10:00');
    await book('2', '2026-11-12', '19:00');
    final ({String absenceId, int affected}) saved = await ds.record(
      AbsenceDraft(
        doctorId: doctor,
        branchIds: const <String>[branch],
        dayBranchIds: const <String>[branch],
        from: DateTime(2026, 11, 12),
        to: DateTime(2026, 11, 12),
        fromMin: 18 * 60,
        toMin: 22 * 60,
        reason: DayAbsenceReason.personal,
      ),
    );
    expect(saved.affected, 1);
    final DbRow? day = await t.db.getOptional(
      'SELECT from_min, to_min FROM doctor_day_status WHERE absence_id = ?',
      <Object?>[saved.absenceId],
    );
    expect(day?['from_min'], 18 * 60);
    expect(day?['to_min'], 22 * 60);
    final List<AffectedRow> rows = await ds.watchAffected(saved.absenceId).first;
    expect(rows.map((AffectedRow r) => r.appointmentId), <String>['2']);
  });

  test(
    'several days at two branches: one day row per branch and day; all branches stays null',
    () async {
      final ({String absenceId, int affected}) saved = await ds.record(
        AbsenceDraft(
          doctorId: doctor,
          dayBranchIds: const <String>[branch, 'br-2'],
          from: DateTime(2026, 11, 12),
          to: DateTime(2026, 11, 14),
          reason: DayAbsenceReason.travel,
        ),
      );
      final List<DbRow> dayRows = await t.db.getAll(
        'SELECT id FROM doctor_day_status WHERE absence_id = ?',
        <Object?>[saved.absenceId],
      );
      expect(dayRows, hasLength(6));
      final AbsenceEntity? a = await ds.watchAbsence(saved.absenceId).first;
      expect(a?.allBranches, isTrue);
      expect(a?.days, 3);
    },
  );
}
