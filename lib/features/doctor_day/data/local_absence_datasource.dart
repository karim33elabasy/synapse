import 'dart:convert';

import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/doctor_day_status_cols.dart';
import 'package:synapse/core/db/event_keys.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/combine_latest.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/doctor_day/data/absence_sql.dart';
import 'package:synapse/features/doctor_day/data/local_doctor_day_datasource.dart';
import 'package:synapse/features/doctor_day/data/models/absence_decision_model.dart';
import 'package:synapse/features/doctor_day/data/models/absence_model.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_entity.dart';
import 'package:synapse/features/doctor_day/domain/entities/affected_row.dart';
import 'package:synapse/features/doctor_day/domain/rules/affected_finder.dart';
import 'package:synapse/features/doctor_day/domain/rules/decision_plan.dart';
import 'package:synapse/features/doctors/data/models/doctor_day_status_model.dart';
import 'package:synapse/features/doctors/data/models/schedule_model.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_day_status_entity.dart';
import 'package:uuid/uuid.dart';

/// A saved absence and how many bookings it touches.
typedef RecordedAbsence = ({String absenceId, int affected});

/// Doctor absences on this PC (specs/011 US1): the record, its day rows and the live affected list.
class LocalAbsenceDatasource {
  const LocalAbsenceDatasource({
    required this.db,
    required this.identity,
    required this.clock,
    required this.days,
  });

  final AppDatabase db;
  final CurrentIdentity identity;
  final ClockService clock;

  /// Writes the day rows the same way "Dr X today" does (blocked_since, call items).
  final LocalDoctorDayDatasource days;

  String get _stamp => clock.now().toUtc().toIso8601String();

  String get _today =>
      ScheduleModel.formatDate(ClinicTime.at(clock.now(), ClinicTime.clinicZone).date);

  /// Saves [d]: the absence, one `absent` day row per branch and day (with the absence id and the
  /// part of a day), one audit row and one history row per affected patient, in one transaction.
  Future<RecordedAbsence> record(AbsenceDraft d) {
    final String id = const Uuid().v4();
    return db.writeTransaction((DbTransaction tx) async {
      await tx.insert(Tables.doctorAbsences, <String, Object?>{'id': id, ...AbsenceModel.toRow(d)});
      final String note = d.reasonText.trim();
      for (final DateTime day in d.daysList) {
        for (final String branch in d.dayBranchIds) {
          final DoctorDayStatus s = DoctorDayStatus(
            doctorId: d.doctorId,
            branchId: branch,
            date: ScheduleModel.formatDate(day),
            kind: DayStatusKind.absent,
            reason: d.reason,
            reasonText: note.isEmpty ? null : note,
            absenceId: id,
            fromMin: d.fromMin,
            toMin: d.toMin,
          );
          if (d.hasWindow && await wholeDayAway(tx, s)) {
            // Already away all day: a part of the day changes nothing.
            continue;
          }
          await days.writeStatus(tx, s, audit: false);
        }
      }
      final AbsenceEntity absence = AbsenceModel.fromRow(<String, Object?>{
        'id': id,
        ...AbsenceModel.toRow(d),
      });
      final List<AffectedRow> affected = await affectedIn(tx, absence);
      await tx.insert(Tables.auditLog, <String, Object?>{
        'actor_member_id': identity.memberId,
        'entity': Tables.doctorAbsences,
        'entity_id': id,
        'action': 'doctor_absence_set',
        'diff': jsonEncode(<String, Object?>{
          ...AbsenceModel.toRow(d),
          'day_branch_ids': d.dayBranchIds,
          'affected': affected.length,
        }),
        'reason': note.isEmpty ? d.reason.value : note,
        'at': _stamp,
      });
      for (final String contact in <String>{for (final AffectedRow r in affected) r.contactId}) {
        if (contact.isEmpty) {
          continue;
        }
        await tx.insertEvent(
          contactId: contact,
          typeKey: EventKeys.doctorAbsenceSet,
          data: <String, Object?>{
            'absence_id': id,
            'doctor_id': d.doctorId,
            'from_date': absence.fromDate,
            'to_date': absence.toDate,
            'reason_code': d.reason.value,
          },
        );
      }
      return (absenceId: id, affected: affected.length);
    });
  }

  /// Whether the doctor is already away all day on [s]'s day and branch (a part of a day then
  /// changes nothing).
  Future<bool> wholeDayAway(DbTransaction tx, DoctorDayStatus s) async {
    final DbRow? row = await tx.getOptional(DoctorDayStatusModel.one, <Object?>[
      s.doctorId,
      s.branchId,
      s.date,
    ]);
    return row != null &&
        row[DoctorDayStatusCols.status] == DayStatusKind.absent.value &&
        row[DoctorDayStatusCols.fromMin] == null;
  }

  /// The bookings [a] touches, read inside [tx].
  Future<List<AffectedRow>> affectedIn(DbTransaction tx, AbsenceEntity a) async {
    final List<DbRow> rows = await tx.getAll(AbsenceSql.candidates, <Object?>[
      a.doctorId,
      a.doctorId,
      a.fromDate,
      a.toDate,
    ]);
    final List<DbRow> periods = await tx.getAll(AbsenceSql.periods, <Object?>[a.doctorId]);
    final DbRow? doc = await tx.getOptional(AbsenceSql.doctorBranches, <Object?>[a.doctorId]);
    final List<DbRow> all = await tx.getAll(AbsenceSql.allBranches);
    return AffectedFinder.find(
      absence: a,
      candidates: rows.map(AbsenceModel.candidateOf).toList(),
      today: _today,
      periods: _periodsOf(periods),
      doctorBranches: _branchesOf(doc, all),
    );
  }

  /// One absence, live; null once it no longer exists.
  Stream<AbsenceEntity?> watchAbsence(String id) => db
      .watch(AbsenceSql.one, parameters: <Object?>[id])
      .map((List<DbRow> r) => r.isEmpty ? null : AbsenceModel.fromRow(r.first));

  /// A doctor's absences that end today or later, nearest first.
  Stream<List<AbsenceEntity>> watchOfDoctor(String doctorId) => db
      .watch(AbsenceSql.ofDoctor, parameters: <Object?>[doctorId, _today])
      .map((List<DbRow> r) => r.map(AbsenceModel.fromRow).toList(growable: false));

  /// The affected bookings of an absence, live on every PC: the absence row, the doctor's bookings
  /// of its days (and any day it may be extended to) and his periods, through [AffectedFinder],
  /// with each one's live choice (specs/011 US2) and whether the patient was told.
  Stream<List<AffectedRow>> watchAffected(String absenceId) => combineLatest4(
    _watchFound(absenceId),
    db.watch(AbsenceSql.decided, parameters: <Object?>[absenceId]),
    db.watch(AbsenceSql.decisions, parameters: <Object?>[absenceId]),
    db.watch(AbsenceSql.toldOfAbsence, parameters: <Object?>[absenceId]),
    (List<AffectedRow> found, List<DbRow> decided, List<DbRow> decisions, List<DbRow> told) =>
        (DecisionPlan.attach(
          found: found,
          decided: decided.map(AbsenceModel.candidateOf).toList(),
          decisions: decisions.map(AbsenceDecisionModel.fromRow).toList(),
          told: <String>{
            for (final DbRow t in told)
              if (t['id'] is String) t['id']! as String,
          },
        )..sort(AffectedFinder.compare)),
  );

  Stream<List<AffectedRow>> _watchFound(String absenceId) async* {
    final DbRow? row = await db.getOptional(AbsenceSql.one, <Object?>[absenceId]);
    if (row == null) {
      throw const NotFoundFailure();
    }
    final AbsenceEntity first = AbsenceModel.fromRow(row);
    final DbRow? doc = await db.getOptional(AbsenceSql.doctorBranches, <Object?>[first.doctorId]);
    final List<String> branches = _branchesOf(doc, await db.getAll(AbsenceSql.allBranches));
    final DateTime from = DateTime.parse(first.fromDate);
    // Wide enough for the longest absence, so a changed end needs no new query.
    final String until = ScheduleModel.formatDate(DateTime(from.year, from.month, from.day + 120));
    yield* combineLatest3(
      watchAbsence(absenceId),
      db.watch(
        AbsenceSql.candidates,
        parameters: <Object?>[first.doctorId, first.doctorId, first.fromDate, until],
      ),
      db.watch(AbsenceSql.periods, parameters: <Object?>[first.doctorId]),
      // An ended absence keeps only the bookings already decided ([DecisionPlan.attach]): the
      // others went back to normal.
      (AbsenceEntity? a, List<DbRow> rows, List<DbRow> periods) => a == null || a.isEnded
          ? const <AffectedRow>[]
          : AffectedFinder.find(
              absence: a,
              candidates: rows.map(AbsenceModel.candidateOf).toList(),
              today: _today,
              periods: _periodsOf(periods),
              doctorBranches: branches,
            ),
    );
  }

  static Map<String, (int, int)> _periodsOf(List<DbRow> rows) => <String, (int, int)>{
    for (final DbRow p in rows)
      if (p['id'] is String)
        p['id']! as String: (
          PeriodModel.parseClock((p['starts'] as String?) ?? '00:00'),
          PeriodModel.parseClock((p['ends'] as String?) ?? '00:00'),
        ),
  };

  /// The doctor's branches: his list, or every active branch when he has none.
  static List<String> _branchesOf(DbRow? doctor, List<DbRow> all) =>
      AbsenceModel.branchIdsOf(doctor?['branch_ids']) ??
      <String>[
        for (final DbRow b in all)
          if (b['id'] is String) b['id']! as String,
      ];
}
