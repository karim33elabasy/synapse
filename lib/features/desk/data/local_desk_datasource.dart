import 'dart:async';
import 'dart:convert';

import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/room_signals_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/region/clinic_rules_repo_impl.dart';
import 'package:synapse/core/region/not_here_rule.dart';
import 'package:synapse/core/region/when_closed.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/booking/data/models/appointment_model.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/conflicts/domain/booking_conflict.dart';
import 'package:synapse/features/desk/data/desk_sql.dart';
import 'package:synapse/features/desk/domain/desk_snapshot.dart';
import 'package:synapse/features/desk/domain/next_in.dart';
import 'package:synapse/features/doctors/data/models/doctor_day_status_model.dart';
import 'package:synapse/features/doctors/data/models/schedule_model.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_day_status_entity.dart';
import 'package:synapse/features/queue/data/datasources/queue_room_writer.dart';
import 'package:synapse/features/queue/data/models/ticket_model.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';
import 'package:synapse/features/queue/domain/rules/queue_flow.dart' show QueueSteps;

/// Reads the Desk's sources from local SQLite and applies "Next in" / "Out" / Undo (slice 010 T069).
class LocalDeskDatasource {
  const LocalDeskDatasource({required this.db, required this.clock, this.identity});

  /// How long an Undo token stays valid.
  static const Duration undoWindow = QueueSteps.undoWindow;

  final AppDatabase db;
  final ClockService clock;

  /// Who acts, for the audit row of an Undo.
  final CurrentIdentity? identity;

  ClinicNow get _now => ClinicTime.at(clock.now(), ClinicTime.clinicZone);

  Stream<DeskSnapshot> watch(String branchId, DateTime date) {
    final String day = ScheduleModel.formatDate(date);
    final String tomorrow = ScheduleModel.formatDate(date.add(const Duration(days: 1)));
    final int weekday = date.weekday;
    final Map<String, List<DbRow>> latest = <String, List<DbRow>>{};
    final StreamController<DeskSnapshot> out = StreamController<DeskSnapshot>();
    final List<StreamSubscription<List<DbRow>>> subs = <StreamSubscription<List<DbRow>>>[];

    final Map<String, (String, List<Object?>)> sources = <String, (String, List<Object?>)>{
      'doctors': (
        DeskSql.doctors,
        <Object?>[
          branchId,
          weekday,
          branchId,
          weekday,
          branchId,
          weekday,
          branchId,
          weekday,
          branchId,
          day,
        ],
      ),
      'tickets': (DeskSql.tickets, <Object?>[branchId, day]),
      'appts': (DeskSql.appointments, <Object?>[branchId, day, tomorrow]),
      'unpaid': (DeskSql.unpaid, <Object?>[branchId, day]),
      'signals': (DeskSql.signals, <Object?>[branchId, day]),
      'conflicts': (DeskSql.conflicts, <Object?>[branchId, day]),
      'approvals': (DeskSql.approvals, <Object?>[branchId]),
      'review': (
        "SELECT COUNT(*) AS n, MIN(created_at) AS oldest FROM ${Tables.reviewFlags} WHERE status = 'open'",
        const <Object?>[],
      ),
      'needs': (DeskSql.needsCompletion, const <Object?>[]),
      'day_status': (DoctorDayStatusModel.ofBranchDay, <Object?>[branchId, day]),
      'org': ('SELECT settings FROM ${Tables.organizations} LIMIT 1', const <Object?>[]),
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
    final Map<String, dynamic> org = r['org']!.isEmpty
        ? const <String, dynamic>{}
        : ClinicRulesRepoImpl.parseSettings(r['org']!.first['settings'] as String?);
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
            startMin: _clock(d['first_start']),
            endMin: _clock(d['last_end']),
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
      reviewOpen: r['review']!.isEmpty ? 0 : ((r['review']!.first['n'] as num?) ?? 0).toInt(),
      reviewOldest: r['review']!.isEmpty
          ? null
          : DateTime.tryParse((r['review']!.first['oldest'] as String?) ?? ''),
      needsCompletion: <String>{for (final DbRow c in r['needs']!) c['id']! as String},
      dayStatuses: <String, DoctorDayStatus>{
        for (final DbRow s in r['day_status']!)
          s['doctor_id']! as String: DoctorDayStatusModel.fromRow(s),
      },
      whenClosed: WhenClosed.of(org['when_closed']),
      notHereAfter: NotHereRule.of(org['not_here_after']),
      unconfirmedTomorrow: <String>[
        for (final AppointmentEntity a in appts)
          if (a.date == tomorrow && a.confirmState == ConfirmState.none) a.id,
      ],
      tomorrowAppts: <AppointmentEntity>[
        for (final AppointmentEntity a in appts)
          if (a.date == tomorrow && a.confirmState == ConfirmState.none) a,
      ],
    );
  }

  /// "HH:MM" as minutes; null when empty.
  static int? _clock(Object? t) {
    if (t is! String || !t.contains(':')) {
      return null;
    }
    final List<String> p = t.split(':');
    return (int.tryParse(p[0]) ?? 0) * 60 + (int.tryParse(p[1]) ?? 0);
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

  // ---- actions: the queue's room writer is the one place that moves the room ------------------

  QueueRoomWriter get _room => QueueRoomWriter(db: db, clock: clock, identity: identity);

  Future<NextInResult> applyNextIn(NextInPlan plan) => _room.apply(plan);

  Future<NextInResult> out(String doctorId, String expectedTicketId) =>
      _room.out(doctorId, expectedTicketId);

  Future<bool> undo(String token) => _room.undo(token);
}
