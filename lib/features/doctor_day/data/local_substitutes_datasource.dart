import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/appointment_states.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/features/booking/domain/entities/doctor_hours.dart';
import 'package:synapse/features/doctor_day/data/models/absence_model.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_decision.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_entity.dart';
import 'package:synapse/features/doctor_day/domain/entities/affected_row.dart';
import 'package:synapse/features/doctor_day/domain/rules/substitute_fit.dart';
import 'package:synapse/features/doctors/data/models/doctor_day_status_model.dart';
import 'package:synapse/features/doctors/data/models/schedule_model.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_day_status_entity.dart';
import 'package:synapse/features/doctors/domain/entities/period_entity.dart';
import 'package:synapse/features/doctors/domain/entities/schedule_entity.dart';

/// Reads what [SubstituteFit] needs for the rows of an absence (specs/011 R6): the doctors, the
/// services they offer, their hours, who is away that day and how busy each one is.
class LocalSubstitutesDatasource {
  const LocalSubstitutesDatasource({required this.db});

  final AppDatabase db;

  static const String _doctors =
      'SELECT id, name, title, department_id, branch_ids, offers_all_of_specialty '
      'FROM ${Tables.doctors} WHERE is_active = 1 AND deleted_at IS NULL';
  static const String _rules =
      'SELECT doctor_id, item_id, rule FROM ${Tables.doctorServices} WHERE deleted_at IS NULL';
  static const String _items =
      'SELECT id, department_id FROM ${Tables.catalogItems} WHERE deleted_at IS NULL';
  static const String _schedules =
      'SELECT id, doctor_id, kind, valid_from, valid_to, label FROM ${Tables.doctorSchedules} '
      'WHERE deleted_at IS NULL';
  static const String _periods =
      'SELECT id, schedule_id, doctor_id, branch_id, weekday, starts, ends, room, label '
      'FROM ${Tables.doctorPeriods} WHERE deleted_at IS NULL';
  static const String _statuses =
      'SELECT id, doctor_id, branch_id, date, status, max_bookings, leaves_at, reason_code, '
      'reason_text, late_min, absence_id, from_min, to_min, start_min, ends_min '
      'FROM ${Tables.doctorDayStatus} WHERE date = ? AND deleted_at IS NULL';
  static const String _load =
      'SELECT doctor_id, starts, period_id FROM ${Tables.appointments} '
      'WHERE date = ? AND branch_id = ? AND deleted_at IS NULL AND ${ApptStates.takesPlaceBare}';

  /// Who can cover each of [rows] (by appointment id), best first.
  Future<Map<String, SubstituteRanking>> rank(AbsenceEntity absence, List<AffectedRow> rows) async {
    final List<DbRow> doctors = await db.getAll(_doctors);
    final Map<String, Set<String>> include = <String, Set<String>>{};
    final Map<String, Set<String>> exclude = <String, Set<String>>{};
    for (final DbRow r in await db.getAll(_rules)) {
      final String d = r['doctor_id']! as String;
      final String i = r['item_id']! as String;
      (r['rule'] == 'exclude' ? exclude : include).putIfAbsent(d, () => <String>{}).add(i);
    }
    final Map<String, String?> itemDept = <String, String?>{
      for (final DbRow r in await db.getAll(_items))
        r['id']! as String: r['department_id'] as String?,
    };
    final Map<String, List<ScheduleEntity>> schedules = <String, List<ScheduleEntity>>{};
    for (final DbRow r in await db.getAll(_schedules)) {
      (schedules[r['doctor_id']! as String] ??= <ScheduleEntity>[]).add(ScheduleModel.fromRow(r));
    }
    final Map<String, List<PeriodEntity>> periods = <String, List<PeriodEntity>>{};
    for (final DbRow r in await db.getAll(_periods)) {
      (periods[r['doctor_id']! as String] ??= <PeriodEntity>[]).add(PeriodModel.fromRow(r));
    }
    String? deptOf(String id) {
      for (final DbRow d in doctors) {
        if (d['id'] == id) {
          return d['department_id'] as String?;
        }
      }
      return null;
    }

    final String? absentDept = deptOf(absence.doctorId);
    final Map<String, List<DoctorDayStatus>> statuses = <String, List<DoctorDayStatus>>{};
    final Map<String, List<DbRow>> loads = <String, List<DbRow>>{};
    final Map<String, SubstituteRanking> out = <String, SubstituteRanking>{};
    for (final AffectedRow row in rows) {
      final DateTime day = DateTime.parse(row.date);
      final List<DoctorDayStatus> st = statuses[row.date] ??= (await db.getAll(_statuses, <Object?>[
        row.date,
      ])).map(DoctorDayStatusModel.fromRow).toList();
      final List<DbRow> load = loads['${row.date}|${row.branchId}'] ??= await db.getAll(
        _load,
        <Object?>[row.date, row.branchId],
      );
      int? at = row.hereNow ? null : row.startsMin;
      if (at == null && !row.hereNow && row.periodId != null) {
        // A period booking: the start of its period.
        for (final PeriodEntity p in periods[row.ownerDoctorId] ?? const <PeriodEntity>[]) {
          if (p.id == row.periodId) {
            at = p.startsMin;
          }
        }
      }
      final List<SubstituteCandidate> candidates = <SubstituteCandidate>[];
      for (final DbRow d in doctors) {
        final String id = d['id']! as String;
        final String? dept = d['department_id'] as String?;
        final bool all = ((d['offers_all_of_specialty'] as num?) ?? 1) != 0;
        final Set<String> services = <String>{
          ...?include[id],
          if (all)
            for (final MapEntry<String, String?> e in itemDept.entries)
              if (e.value != null && e.value == dept && !(exclude[id]?.contains(e.key) ?? false))
                e.key,
        };
        final List<PeriodEntity> on = DoctorHours(
          schedules: schedules[id] ?? const <ScheduleEntity>[],
          periods: periods[id] ?? const <PeriodEntity>[],
        ).on(day, branchId: row.branchId);
        final PeriodEntity? now = _periodAt(on, at);
        candidates.add(
          SubstituteCandidate(
            id: id,
            name: _name(d),
            departmentId: dept,
            branchIds: AbsenceModel.branchIdsOf(d['branch_ids']),
            serviceIds: services,
            onShift: at == null ? on.isNotEmpty : now != null,
            absent: _away(st, id, row.branchId, at),
            load: load
                .where(
                  (DbRow a) =>
                      a['doctor_id'] == id &&
                      (now == null || a['period_id'] == now.id || _inPeriod(now, a['starts'])),
                )
                .length,
          ),
        );
      }
      out[row.appointmentId] = SubstituteFit.rank(
        booking: SubstituteBooking(
          doctorId: absence.doctorId,
          branchId: row.branchId,
          departmentId: absentDept,
          serviceId: row.itemId,
        ),
        doctors: candidates,
        defaultSubstituteId: absence.defaultSubstituteId,
      );
    }
    return out;
  }

  static String _name(DbRow d) {
    final String title = (d['title'] as String?) ?? '';
    final String name = (d['name'] as String?) ?? '';
    return title.isEmpty ? name : '$title $name';
  }

  static PeriodEntity? _periodAt(List<PeriodEntity> on, int? at) {
    if (at == null) {
      return null;
    }
    for (final PeriodEntity p in on) {
      if (at >= p.startsMin && at < p.startsMin + p.lengthMin) {
        return p;
      }
    }
    return null;
  }

  static bool _inPeriod(PeriodEntity p, Object? starts) {
    if (starts is! String || !starts.contains(':')) {
      return false;
    }
    final int m = PeriodModel.parseClock(starts);
    return m >= p.startsMin && m < p.startsMin + p.lengthMin;
  }

  /// The doctor is away at [at] (any time of the day when null) at the branch.
  static bool _away(List<DoctorDayStatus> st, String doctorId, String branchId, int? at) {
    for (final DoctorDayStatus s in st) {
      if (s.doctorId != doctorId || s.branchId != branchId || !s.isAbsent) {
        continue;
      }
      if (!s.hasWindow || at == null || (at >= s.fromMin! && at < s.toMin!)) {
        return true;
      }
    }
    return false;
  }
}
