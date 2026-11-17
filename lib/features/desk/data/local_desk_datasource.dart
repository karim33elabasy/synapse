import 'dart:async';
import 'dart:convert';

import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/booking_cols.dart';
import 'package:synapse/core/db/cols/room_signals_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/booking/data/models/appointment_model.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/conflicts/domain/booking_conflict.dart';
import 'package:synapse/features/desk/data/desk_sql.dart';
import 'package:synapse/features/desk/domain/desk_snapshot.dart';
import 'package:synapse/features/desk/domain/next_in.dart';
import 'package:synapse/features/doctors/data/models/schedule_model.dart';
import 'package:synapse/features/queue/data/models/ticket_model.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';

/// Reads the Desk's sources from local SQLite and applies "Next in" / "Out" / Undo (slice 010 T069).
class LocalDeskDatasource {
  const LocalDeskDatasource({required this.db, required this.clock});

  /// How long an Undo token stays valid.
  static const Duration undoWindow = Duration(seconds: 5);

  final AppDatabase db;
  final ClockService clock;

  ClinicNow get _now => ClinicTime.at(clock.now(), ClinicTime.clinicZone);

  String get _stamp => clock.now().toUtc().toIso8601String();

  Stream<DeskSnapshot> watch(String branchId, DateTime date) {
    final String day = ScheduleModel.formatDate(date);
    final String tomorrow = ScheduleModel.formatDate(date.add(const Duration(days: 1)));
    final int weekday = date.weekday;
    final Map<String, List<DbRow>> latest = <String, List<DbRow>>{};
    final StreamController<DeskSnapshot> out = StreamController<DeskSnapshot>();
    final List<StreamSubscription<List<DbRow>>> subs = <StreamSubscription<List<DbRow>>>[];

    final Map<String, (String, List<Object?>)> sources = <String, (String, List<Object?>)>{
      'doctors': (DeskSql.doctors, <Object?>[branchId, weekday, branchId, weekday, branchId, day]),
      'tickets': (DeskSql.tickets, <Object?>[branchId, day]),
      'appts': (DeskSql.appointments, <Object?>[branchId, day, tomorrow]),
      'unpaid': (DeskSql.unpaid, <Object?>[branchId, day]),
      'signals': (DeskSql.signals, <Object?>[branchId, day]),
      'conflicts': (DeskSql.conflicts, <Object?>[branchId, day]),
      'approvals': (DeskSql.approvals, <Object?>[branchId]),
      'needs': (DeskSql.needsCompletion, const <Object?>[]),
      'issues': (DeskSql.syncIssues, const <Object?>[]),
    };

    void emit() {
      if (latest.length < sources.length || out.isClosed) {
        return;
      }
      out.add(_build(latest, branchId, day, tomorrow));
    }

    out.onListen = () {
      sources.forEach((String key, (String, List<Object?>) src) {
        subs.add(
          db.watch(src.$1, parameters: src.$2).listen((List<DbRow> rows) {
            latest[key] = rows;
            emit();
          }, onError: out.addError),
        );
      });
    };
    out.onCancel = () async {
      for (final StreamSubscription<List<DbRow>> s in subs) {
        await s.cancel();
      }
      await out.close();
    };
    return out.stream;
  }

  DeskSnapshot _build(Map<String, List<DbRow>> r, String branchId, String day, String tomorrow) {
    final ClinicNow now = _now;
    final List<TicketEntity> tickets = r['tickets']!.map(TicketModel.fromRow).toList();
    final List<AppointmentEntity> appts = r['appts']!.map(AppointmentModel.fromRow).toList();
    final Set<String> doctorIdsWithWork = <String>{
      for (final TicketEntity t in tickets) t.doctorId,
      for (final AppointmentEntity a in appts)
        if (a.date == day) a.doctorId,
    };
    final List<DoctorLite> doctors = <DoctorLite>[
      for (final DbRow d in r['doctors']!)
        if (_inBranch(d['branch_ids'], branchId) &&
            (((d['periods_today'] as num?) ?? 0) > 0 || doctorIdsWithWork.contains(d['id'])))
          DoctorLite(
            id: d['id']! as String,
            name: (d['name'] as String?) ?? '',
            room: d['room'] as String?,
          ),
    ];
    return DeskSnapshot(
      now: clock.now(),
      clinicMinute: now.minutes,
      doctors: doctors,
      tickets: tickets,
      appts: <AppointmentEntity>[
        for (final AppointmentEntity a in appts)
          if (a.date == day) a,
      ],
      unpaidVisits: <UnpaidVisit>[for (final DbRow v in r['unpaid']!) ?_unpaid(v)],
      roomSignals: <RoomSignalLite>[
        for (final DbRow s in r['signals']!)
          RoomSignalLite(
            doctorId: s[RoomSignalsCols.doctorId]! as String,
            readyAt: DateTime.parse(s[RoomSignalsCols.readyAt]! as String),
            clearedAt: s[RoomSignalsCols.clearedAt] == null
                ? null
                : DateTime.parse(s[RoomSignalsCols.clearedAt]! as String),
          ),
      ],
      conflicts: <BookingConflict>[for (final DbRow c in r['conflicts']!) ?_conflict(c)],
      approvals: <ApprovalLite>[
        for (final DbRow a in r['approvals']!)
          ApprovalLite(
            id: a['id']! as String,
            createdAt: DateTime.tryParse((a['created_at'] as String?) ?? '') ?? clock.now(),
            subject: a['kind'] as String?,
          ),
      ],
      needsCompletion: <String>{for (final DbRow c in r['needs']!) c['id']! as String},
      unconfirmedTomorrow: <String>[
        for (final AppointmentEntity a in appts)
          if (a.date == tomorrow && a.confirmState == ConfirmState.none) a.id,
      ],
      tomorrowAppts: <AppointmentEntity>[
        for (final AppointmentEntity a in appts)
          if (a.date == tomorrow && a.confirmState == ConfirmState.none) a,
      ],
      syncIssueIds: <String>[for (final DbRow i in r['issues']!) i['id']! as String],
    );
  }

  static bool _inBranch(Object? raw, String branchId) {
    if (raw is! String || raw.isEmpty) {
      return true; // no restriction recorded: every branch
    }
    try {
      final Object? v = jsonDecode(raw);
      return v is List ? v.contains(branchId) : true;
    } on FormatException {
      return true;
    }
  }

  static UnpaidVisit? _unpaid(DbRow v) {
    final String? visitId = v['visit_id'] as String?;
    final bool hasInvoice = ((v['invoice_count'] as num?) ?? 0) > 0;
    final num total = hasInvoice
        ? (v['invoice_total'] as num? ?? 0)
        : (v['items_total'] as num? ?? 0);
    final num paid = (v['paid'] as num?) ?? 0;
    // A recorded visit with nothing left to pay is settled. An unrecorded one always stays listed.
    if (visitId != null && (total <= 0 || (hasInvoice && total - paid <= 0))) {
      return null;
    }
    return UnpaidVisit(
      visitId: visitId ?? '',
      appointmentId: v['appointment_id'] as String?,
      recorded: visitId != null,
      contactId: v['contact_id']! as String,
      doctorId: (v['doctor_id'] as String?) ?? '',
      patientName: (v['patient_name'] as String?) ?? '',
      total: total,
      paid: paid,
      hasInvoice: hasInvoice,
      endedAt: DateTime.tryParse(((v['done_at'] ?? v['visited_at']) as String?) ?? ''),
    );
  }

  static BookingConflict? _conflict(DbRow c) {
    final ConflictKind? kind = ConflictKind.fromWire(c['kind'] as String?);
    if (kind == null) {
      return null;
    }
    return BookingConflict(
      id: c['id']! as String,
      kind: kind,
      doctorId: c['doctor_id']! as String,
      branchId: c['branch_id']! as String,
      date: c['date']! as String,
      periodId: c['period_id'] as String?,
      appointmentIds: _jsonList(c['appointment_ids']),
      detail: _jsonMap(c['detail']),
    );
  }

  static List<String> _jsonList(Object? raw) {
    if (raw is! String) return const <String>[];
    try {
      final Object? v = jsonDecode(raw);
      return v is List ? v.map((Object? e) => '$e').toList() : const <String>[];
    } on FormatException {
      return const <String>[];
    }
  }

  static Map<String, Object?> _jsonMap(Object? raw) {
    if (raw is! String) return const <String, Object?>{};
    try {
      final Object? v = jsonDecode(raw);
      return v is Map ? v.cast<String, Object?>() : const <String, Object?>{};
    } on FormatException {
      return const <String, Object?>{};
    }
  }

  // ---- actions -----------------------------------------------------------------------------

  Future<NextInResult> applyNextIn(NextInPlan plan) {
    if (plan.mismatch) {
      return Future<NextInResult>.value(const Changed());
    }
    if (plan.isEmpty) {
      return Future<NextInResult>.value(const QueueEmpty());
    }
    return db.writeTransaction((DbTransaction tx) async {
      final String? inRoom = await _inRoomId(
        tx,
        plan.doctorId,
        plan.incoming?.date ?? plan.outgoing!.date,
      );
      if (inRoom != plan.expectedInRoomTicketId) {
        return const Changed();
      }
      final String at = _stamp;
      String? outPrev;
      String? inPrev;
      if (plan.outgoing != null) {
        outPrev = plan.outgoing!.status.value;
        await _finish(tx, plan.outgoing!, at);
      }
      if (plan.incoming != null) {
        final DbRow? cur = await tx.getOptional(DeskSql.ticketById, <Object?>[plan.incoming!.id]);
        inPrev = cur?['status'] as String?;
        if (cur == null || (inPrev != 'waiting' && inPrev != 'called')) {
          return const Changed();
        }
        await _enter(tx, plan.incoming!, at);
      }
      if (plan.clearRoomSignal) {
        await _clearSignal(tx, plan.doctorId, plan.outgoing?.date ?? plan.incoming!.date, at);
      }
      return Done(
        jsonEncode(<String, Object?>{
          'doctorId': plan.doctorId,
          'outId': plan.outgoing?.id,
          'outPrev': outPrev,
          'inId': plan.incoming?.id,
          'inPrev': inPrev,
          'at': at,
        }),
      );
    });
  }

  Future<NextInResult> out(String doctorId, String expectedTicketId) {
    return db.writeTransaction((DbTransaction tx) async {
      final DbRow? row = await tx.getOptional(DeskSql.ticketById, <Object?>[expectedTicketId]);
      if (row == null || row['status'] != 'in_room' || row['doctor_id'] != doctorId) {
        return const Changed();
      }
      final String at = _stamp;
      await _finishRow(tx, row, at);
      return Done(
        jsonEncode(<String, Object?>{
          'doctorId': doctorId,
          'outId': expectedTicketId,
          'outPrev': 'in_room',
          'inId': null,
          'inPrev': null,
          'at': at,
        }),
      );
    });
  }

  Future<bool> undo(String token) async {
    final Map<String, Object?> t = (jsonDecode(token) as Map<String, Object?>);
    final DateTime at = DateTime.parse(t['at']! as String);
    if (clock.now().toUtc().difference(at) > undoWindow) {
      return false;
    }
    await db.writeTransaction((DbTransaction tx) async {
      final String? inId = t['inId'] as String?;
      final String? outId = t['outId'] as String?;
      if (inId != null) {
        final String prev = (t['inPrev'] as String?) ?? 'waiting';
        await tx.update(Tables.queueTickets, inId, <String, Object?>{
          QueueTicketsCols.status: prev,
          QueueTicketsCols.inRoomAt: null,
          QueueTicketsCols.undoOf: inId,
        });
        final DbRow? r = await tx.getOptional(DeskSql.ticketById, <Object?>[inId]);
        if (r != null) {
          await tx.update(Tables.appointments, r['appointment_id']! as String, <String, Object?>{
            AppointmentsCols.status: AppointmentStatus.arrived.value,
          });
        }
      }
      if (outId != null) {
        await tx.update(Tables.queueTickets, outId, <String, Object?>{
          QueueTicketsCols.status: 'in_room',
          QueueTicketsCols.doneAt: null,
          QueueTicketsCols.undoOf: outId,
        });
        final DbRow? r = await tx.getOptional(DeskSql.ticketById, <Object?>[outId]);
        if (r != null) {
          await tx.update(Tables.appointments, r['appointment_id']! as String, <String, Object?>{
            AppointmentsCols.status: AppointmentStatus.inRoom.value,
          });
        }
      }
    });
    return true;
  }

  Future<String?> _inRoomId(DbTransaction tx, String doctorId, String date) async {
    final List<DbRow> rows = await tx.getAll(
      "SELECT id FROM ${Tables.queueTickets} WHERE doctor_id = ? AND date = ? AND status = 'in_room' AND deleted_at IS NULL",
      <Object?>[doctorId, date],
    );
    return rows.isEmpty ? null : rows.first['id'] as String;
  }

  Future<void> _finish(DbTransaction tx, TicketEntity t, String at) async {
    await tx.update(Tables.queueTickets, t.id, <String, Object?>{
      QueueTicketsCols.status: TicketStatus.done.value,
      QueueTicketsCols.doneAt: at,
    });
    await tx.update(Tables.appointments, t.appointmentId, <String, Object?>{
      AppointmentsCols.status: AppointmentStatus.done.value,
    });
    await tx.insertEvent(contactId: t.contactId, typeKey: 'patient_done');
  }

  Future<void> _finishRow(DbTransaction tx, DbRow t, String at) async {
    await tx.update(Tables.queueTickets, t['id']! as String, <String, Object?>{
      QueueTicketsCols.status: TicketStatus.done.value,
      QueueTicketsCols.doneAt: at,
    });
    await tx.update(Tables.appointments, t['appointment_id']! as String, <String, Object?>{
      AppointmentsCols.status: AppointmentStatus.done.value,
    });
    await tx.insertEvent(contactId: t['contact_id']! as String, typeKey: 'patient_done');
  }

  Future<void> _enter(DbTransaction tx, TicketEntity t, String at) async {
    await tx.update(Tables.queueTickets, t.id, <String, Object?>{
      QueueTicketsCols.status: TicketStatus.inRoom.value,
      QueueTicketsCols.inRoomAt: at,
    });
    await tx.update(Tables.appointments, t.appointmentId, <String, Object?>{
      AppointmentsCols.status: AppointmentStatus.inRoom.value,
    });
    await tx.insertEvent(contactId: t.contactId, typeKey: 'patient_in_room');
  }

  Future<void> _clearSignal(DbTransaction tx, String doctorId, String date, String at) async {
    final List<DbRow> rows = await tx.getAll(
      'SELECT id FROM ${Tables.roomSignals} WHERE doctor_id = ? AND date = ? AND deleted_at IS NULL',
      <Object?>[doctorId, date],
    );
    for (final DbRow r in rows) {
      await tx.update(Tables.roomSignals, r['id']! as String, <String, Object?>{
        RoomSignalsCols.clearedAt: at,
      });
    }
  }
}
