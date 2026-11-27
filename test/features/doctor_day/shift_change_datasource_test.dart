import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/temporary_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/features/booking/data/datasources/local_booking_datasource.dart';
import 'package:synapse/features/doctor_day/data/local_absence_datasource.dart';
import 'package:synapse/features/doctor_day/data/local_doctor_day_datasource.dart';
import 'package:synapse/features/doctor_day/data/local_shift_change_datasource.dart';
import 'package:synapse/features/doctor_day/domain/entities/affected_row.dart';
import 'package:synapse/features/doctor_day/domain/entities/shift_change.dart';

import '../../helpers/test_database.dart';

/// specs/011 US4 (quickstart Q7): late or leaving early on a coming day, in a real local database.
void main() {
  const TemporaryIdentity identity = TemporaryIdentity();
  const String doctor = 'doc-hany';
  const String branch = 'br-1';
  const String day = '2026-11-12'; // a Thursday
  late TestDatabase t;
  late LocalShiftChangeDatasource ds;
  late LocalAbsenceDatasource absences;

  Future<void> book(String id, {String? starts, String? period, int? no}) =>
      t.db.writeTransaction((DbTransaction tx) async {
        await tx.insert('contacts', <String, Object?>{
          'id': 'c-$id',
          'code': 'LOC-S-$id',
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
          'date': day,
          'starts': starts,
          'ends': starts?.replaceRange(3, 5, '30'),
          'period_id': period,
          'booking_no': no,
          'status': 'booked',
          'booking_mode': period == null ? 'fixed_time' : 'period',
        });
      });

  setUp(() async {
    t = await TestDatabase.open();
    final LocalDoctorDayDatasource days = LocalDoctorDayDatasource(
      db: t.db,
      identity: identity,
      clock: t.clock,
    );
    ds = LocalShiftChangeDatasource(
      db: t.db,
      identity: identity,
      clock: t.clock,
      days: days,
      booking: LocalBookingDatasource(db: t.db, identity: identity, clock: t.clock),
    );
    absences = LocalAbsenceDatasource(db: t.db, identity: identity, clock: t.clock, days: days);
    await t.db.writeTransaction((DbTransaction tx) async {
      await tx.insert('doctor_schedules', <String, Object?>{
        'id': 'sch-1',
        'doctor_id': doctor,
        'kind': 'regular',
      });
      await tx.insert('doctor_periods', <String, Object?>{
        'id': 'p-eve',
        'schedule_id': 'sch-1',
        'doctor_id': doctor,
        'branch_id': branch,
        'weekday': 4,
        'starts': '18:00',
        'ends': '22:00',
      });
    });
  });
  tearDown(() => t.dispose());

  ShiftChange change({int? startMin, int? endsMin, int? savedStart, int? savedEnd}) => ShiftChange(
    doctorId: doctor,
    branchId: branch,
    date: day,
    shiftStarts: 18 * 60,
    shiftEnds: 22 * 60,
    startMin: startMin,
    endsMin: endsMin,
    savedStart: savedStart,
    savedEnd: savedEnd,
    note: 'traffic',
  );

  test('fixed time, 1 hour late: nothing moves by itself (FR-011); the patients before the new '
      'start and past the end are listed for a decision, and shown before saving', () async {
    await book('1', starts: '18:00');
    await book('2', starts: '18:30');
    await book('3', starts: '21:00');
    await book('4', starts: '20:00');
    final ShiftPreview preview = await ds.preview(change(startMin: 19 * 60));
    expect(preview.listed.map((AffectedRow r) => r.appointmentId).toSet(), <String>{
      '1',
      '2',
      '3',
      '4',
    });
    expect(await t.db.getAll('SELECT id FROM doctor_day_status'), isEmpty);
    final ShiftSaved saved = await ds.save(change(startMin: 19 * 60), const BookingSettings());
    expect(saved.moved, 0);
    final List<DbRow> rows = await t.db.getAll('SELECT id, starts FROM appointments ORDER BY id');
    expect(rows.map((DbRow r) => r['starts']), <String>['18:00', '18:30', '21:00', '20:00']);
    final DbRow? dayRow = await t.db.getOptional(
      'SELECT start_min FROM doctor_day_status WHERE doctor_id = ?',
      <Object?>[doctor],
    );
    expect(dayRow?['start_min'], 19 * 60);
    final List<AffectedRow> listed = await absences.watchAffected(saved.shiftId).first;
    expect(listed.map((AffectedRow r) => r.appointmentId).toSet(), <String>{'1', '2', '3', '4'});
    expect(
      (await t.db.getAll("SELECT id FROM audit_log WHERE action = 'doctor_shift_changed'")).length,
      1,
    );
  });

  test('a second save keeps the first: "leaves early" after "late" keeps the late start', () async {
    await ds.save(change(startMin: 19 * 60), const BookingSettings());
    await ds.save(
      change(startMin: 19 * 60, endsMin: 21 * 60, savedStart: 19 * 60),
      const BookingSettings(),
    );
    final DbRow? dayRow = await t.db.getOptional(
      'SELECT start_min, ends_min FROM doctor_day_status WHERE doctor_id = ?',
      <Object?>[doctor],
    );
    expect(dayRow?['start_min'], 19 * 60);
    expect(dayRow?['ends_min'], 21 * 60);
  });

  test('back to the scheduled hours clears the day change', () async {
    await ds.save(change(endsMin: 21 * 60), const BookingSettings());
    await ds.save(change(savedEnd: 21 * 60), const BookingSettings());
    final DbRow? dayRow = await t.db.getOptional(
      'SELECT start_min, ends_min FROM doctor_day_status WHERE doctor_id = ?',
      <Object?>[doctor],
    );
    expect(dayRow?['start_min'], isNull);
    expect(dayRow?['ends_min'], isNull);
  });

  test('period doctor late: numbers kept, one "starts later" call each', () async {
    await book('1', period: 'p-eve', no: 1);
    await book('2', period: 'p-eve', no: 2);
    final ShiftSaved saved = await ds.save(change(startMin: 18 * 60 + 30), const BookingSettings());
    expect(saved.startsLater, 2);
    expect(saved.listed, 0);
    final List<DbRow> calls = await t.db.getAll(
      'SELECT change, new_starts_min FROM call_items WHERE absence_id = ?',
      <Object?>[saved.shiftId],
    );
    expect(calls.map((DbRow r) => r['change']).toSet(), <String>{'starts_later'});
    expect(calls.first['new_starts_min'], 18 * 60 + 30);
  });

  test('period doctor leaves early: the last numbers are listed', () async {
    for (int n = 1; n <= 4; n++) {
      await book('$n', period: 'p-eve', no: n);
    }
    final ShiftSaved saved = await ds.save(change(endsMin: 21 * 60), const BookingSettings());
    final List<AffectedRow> listed = await absences.watchAffected(saved.shiftId).first;
    expect(listed.map((AffectedRow r) => r.appointmentId).toSet(), <String>{'4'});
  });
}
