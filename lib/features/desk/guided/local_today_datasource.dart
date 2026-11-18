import 'dart:async';

import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/desk/guided/today_entities.dart';
import 'package:synapse/features/doctors/data/models/schedule_model.dart';
import 'package:synapse/features/patients/data/models/patient_model.dart';

/// What the Today screen shows, read live from this PC's database (specs/006 research R10).
class LocalTodayDatasource {
  const LocalTodayDatasource({required this.db, required this.identity, required this.clock});

  final AppDatabase db;
  final CurrentIdentity identity;
  final ClockService clock;

  static int _i(Object? v) => v is num ? v.toInt() : (int.tryParse('${v ?? ''}') ?? 0);

  ClinicNow get _now => ClinicTime.at(clock.now(), ClinicTime.clinicZone);

  static const String _appointments =
      "SELECT a.id, a.contact_id, a.doctor_id, a.kind, a.booking_mode, a.starts, a.status, c.full_name AS patient_name, "
      'c.alert_kinds AS alert_kinds, d.name AS doctor_name FROM appointments a LEFT JOIN contacts c ON c.id = a.contact_id '
      'LEFT JOIN doctors d ON d.id = a.doctor_id '
      "WHERE a.branch_id = ? AND a.date = ? AND a.deleted_at IS NULL AND a.status <> 'cancelled' "
      'ORDER BY (a.starts IS NULL), a.starts, c.full_name';

  static const String _tickets =
      "SELECT t.id, t.appointment_id, t.contact_id, t.doctor_id, t.ticket_no, t.status, t.arrived_at, t.done_at, "
      'c.full_name AS patient_name, d.name AS doctor_name, '
      'EXISTS (SELECT 1 FROM visits v WHERE v.appointment_id = t.appointment_id AND v.deleted_at IS NULL) AS has_visit, '
      'COALESCE((SELECT SUM(i.total_minor) FROM invoices i WHERE i.contact_id = t.contact_id AND NOT EXISTS '
      '(SELECT 1 FROM invoice_voids x WHERE x.invoice_id = i.id)), 0) '
      '- COALESCE((SELECT SUM(p.amount_minor) FROM payments p WHERE p.contact_id = t.contact_id), 0) AS owed, '
      "EXISTS (SELECT 1 FROM appointments n WHERE n.contact_id = t.contact_id AND n.date > t.date "
      "AND n.status IN ('booked', 'confirmed') AND n.deleted_at IS NULL) AS next_booked "
      'FROM queue_tickets t LEFT JOIN contacts c ON c.id = t.contact_id LEFT JOIN doctors d ON d.id = t.doctor_id '
      "WHERE t.branch_id = ? AND t.date = ? AND t.deleted_at IS NULL AND t.status <> 'undone' ORDER BY t.due_key";

  static const String _lastEnd =
      'SELECT MAX(p.ends) AS ends FROM doctor_periods p WHERE p.branch_id = ? AND p.weekday = ? AND p.deleted_at IS NULL';

  Stream<TodayData> watch() {
    late StreamController<TodayData> controller;
    final List<StreamSubscription<List<DbRow>>> subs = <StreamSubscription<List<DbRow>>>[];
    List<DbRow>? appts;
    List<DbRow>? tickets;

    Future<void> push() async {
      if (appts == null || tickets == null || controller.isClosed) {
        return;
      }
      final ClinicNow now = _now;
      final DbRow? last = await db.getOptional(_lastEnd, <Object?>[
        identity.branchId,
        now.date.weekday,
      ]);
      controller.add(_build(appts!, tickets!, last?['ends'] as String?, now.minutes));
    }

    controller = StreamController<TodayData>(
      onListen: () {
        final ClinicNow now = _now;
        final String today = ScheduleModel.formatDate(now.date);
        final List<Object?> args = <Object?>[identity.branchId, today];
        subs
          ..add(
            db.watch(_appointments, parameters: args).listen((List<DbRow> r) {
              appts = r;
              unawaited(push());
            }, onError: controller.addError),
          )
          ..add(
            db.watch(_tickets, parameters: args).listen((List<DbRow> r) {
              tickets = r;
              unawaited(push());
            }, onError: controller.addError),
          );
      },
      onCancel: () async {
        for (final StreamSubscription<List<DbRow>> s in subs) {
          unawaited(s.cancel());
        }
      },
    );
    return controller.stream;
  }

  /// The ids of the colleague's steps already ticked or skipped on this PC (local only, never synced).
  Stream<Set<String>> watchSteps() => db
      .watch('SELECT id FROM ${Tables.guidedSteps}')
      .map((List<DbRow> rows) => <String>{for (final DbRow r in rows) r['id'] as String});

  Future<void> markStep(String id, String state) {
    return db.writeTransaction((DbTransaction tx) async {
      await tx.executeLocal('DELETE FROM ${Tables.guidedSteps} WHERE id = ?', <Object?>[id]);
      await tx.executeLocal(
        'INSERT INTO ${Tables.guidedSteps} (id, state, at) VALUES (?, ?, ?)',
        <Object?>[id, state, clock.now().toUtc().toIso8601String()],
      );
    });
  }

  static int? _minutes(String? hhmm) {
    if (hhmm == null || hhmm.length < 5) {
      return null;
    }
    return (int.tryParse(hhmm.substring(0, 2)) ?? 0) * 60 +
        (int.tryParse(hhmm.substring(3, 5)) ?? 0);
  }

  static TodayData _build(List<DbRow> appts, List<DbRow> tickets, String? lastEnd, int nowMinutes) {
    final Map<String, ({String name, int waiting, String? inRoom, int done})> byDoctor =
        <String, ({String name, int waiting, String? inRoom, int done})>{};
    for (final DbRow t in tickets) {
      final String id = (t['doctor_id'] as String?) ?? '';
      final ({String name, int waiting, String? inRoom, int done}) q =
          byDoctor[id] ??
          (name: (t['doctor_name'] as String?) ?? '', waiting: 0, inRoom: null, done: 0);
      final String status = (t['status'] as String?) ?? '';
      byDoctor[id] = (
        name: q.name,
        waiting: q.waiting + ((status == 'waiting' || status == 'called') ? 1 : 0),
        inRoom: status == 'in_room' ? ((t['patient_name'] as String?) ?? q.inRoom) : q.inRoom,
        done: q.done + (status == 'done' ? 1 : 0),
      );
    }
    return TodayData(
      appointments: <TodayAppointment>[
        for (final DbRow a in appts)
          TodayAppointment(
            id: a['id'] as String,
            contactId: (a['contact_id'] as String?) ?? '',
            patientName: (a['patient_name'] as String?) ?? '',
            doctorId: (a['doctor_id'] as String?) ?? '',
            doctorName: (a['doctor_name'] as String?) ?? '',
            starts: a['starts'] as String?,
            status: (a['status'] as String?) ?? 'booked',
            isWalkIn: a['kind'] == 'walk_in' || a['booking_mode'] == 'walk_in',
            alertKinds: parseAlertKinds(a['alert_kinds']),
          ),
      ],
      queues: <TodayDoctorQueue>[
        for (final MapEntry<String, ({String name, int waiting, String? inRoom, int done})> e
            in byDoctor.entries)
          TodayDoctorQueue(
            doctorId: e.key,
            doctorName: e.value.name,
            waiting: e.value.waiting,
            inRoomPatient: e.value.inRoom,
            done: e.value.done,
          ),
      ],
      tickets: <TodayTicket>[
        for (final DbRow t in tickets)
          TodayTicket(
            id: t['id'] as String,
            appointmentId: t['appointment_id'] as String?,
            contactId: (t['contact_id'] as String?) ?? '',
            patientName: (t['patient_name'] as String?) ?? '',
            doctorId: (t['doctor_id'] as String?) ?? '',
            doctorName: (t['doctor_name'] as String?) ?? '',
            ticketNo: (t['ticket_no'] as String?) ?? '',
            status: (t['status'] as String?) ?? '',
            arrivedAt: DateTime.tryParse((t['arrived_at'] as String?) ?? ''),
            doneAt: DateTime.tryParse((t['done_at'] as String?) ?? ''),
            hasVisit: _i(t['has_visit']) == 1,
            owedMinor: _i(t['owed']),
            nextBooked: _i(t['next_booked']) == 1,
          ),
      ],
      lastWorkingEndMinutes: _minutes(lastEnd),
      nowMinutes: nowMinutes,
    );
  }
}
