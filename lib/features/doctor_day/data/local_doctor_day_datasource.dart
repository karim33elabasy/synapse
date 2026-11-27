import 'dart:convert';

import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/booking_cols.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/doctor_day_status_cols.dart';
import 'package:synapse/core/db/queue_step_log.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/combine_latest.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/utils/deterministic_id.dart';
import 'package:synapse/features/booking/data/datasources/booking_sql.dart';
import 'package:synapse/features/booking/data/models/appointment_model.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/call_items/data/local_call_items_datasource.dart';
import 'package:synapse/features/doctor_day/data/doctor_day_sql.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_plan.dart';
import 'package:synapse/features/doctor_day/domain/entities/day_board.dart';
import 'package:synapse/features/doctor_day/domain/repo/doctor_day_repo.dart';
import 'package:synapse/features/doctors/data/models/doctor_day_status_model.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_day_status_entity.dart';
import 'package:synapse/features/queue/data/datasources/queue_sql.dart';
import 'package:synapse/features/queue/data/models/ticket_model.dart';
import 'package:synapse/features/queue/domain/entities/queue_move_entity.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';

/// One doctor's day on this PC (specs/011, first slice): the override and the patients it touches.
class LocalDoctorDayDatasource {
  const LocalDoctorDayDatasource({required this.db, required this.identity, required this.clock});

  final AppDatabase db;
  final CurrentIdentity identity;
  final ClockService clock;

  String get _stamp => clock.now().toUtc().toIso8601String();

  Stream<DayBoard> watchBoard(String branchId, String date) => combineLatest3(
    db.watch(DoctorDaySql.booked, parameters: <Object?>[branchId, date]),
    db.watch(DoctorDaySql.queue, parameters: <Object?>[branchId, date]),
    db.watch(DoctorDayStatusModel.ofBranchDay, parameters: <Object?>[branchId, date]),
    (List<DbRow> booked, List<DbRow> queue, List<DbRow> statuses) {
      final Map<String, int> n = <String, int>{
        for (final DbRow r in booked) r['doctor_id']! as String: (r['n'] as num?)?.toInt() ?? 0,
      };
      final Map<String, DbRow> q = <String, DbRow>{
        for (final DbRow r in queue) r['doctor_id']! as String: r,
      };
      return DayBoard(
        loads: <String, DoctorDayLoad>{
          for (final String id in <String>{...n.keys, ...q.keys})
            id: DoctorDayLoad(
              booked: n[id] ?? 0,
              waiting: (q[id]?['waiting'] as num?)?.toInt() ?? 0,
              inRoomName: q[id]?['in_room'] as String?,
            ),
        },
        statuses: <String, DoctorDayStatus>{
          for (final DbRow r in statuses)
            r['doctor_id']! as String: DoctorDayStatusModel.fromRow(r),
        },
      );
    },
  );

  /// The same id on every PC for the same doctor, branch and day, so two PCs write one row.
  String _idOf(DoctorDayStatus s) => statusIdOf(identity.orgId, s.branchId, s.doctorId, s.date);

  /// The override's id; call items name it too.
  static String statusIdOf(String orgId, String branchId, String doctorId, String date) =>
      DeterministicId.of(orgId, 'doctor_day|$branchId|$doctorId|$date');

  Future<void> setStatus(DoctorDayStatus s) =>
      db.writeTransaction((DbTransaction tx) => _write(tx, s));

  /// Several days or branches at once (a longer absence), in one transaction.
  Future<void> setStatuses(List<DoctorDayStatus> list) {
    return db.writeTransaction((DbTransaction tx) async {
      for (final DoctorDayStatus s in list) {
        await _write(tx, s);
      }
    });
  }

  Future<void> _write(DbTransaction tx, DoctorDayStatus s) => writeStatus(tx, s);

  /// Writes one day row inside [tx] (the absence record writes its days through this too). With
  /// [audit] false the caller writes one audit row for all of them.
  /// «وصل» on the Desk's attendance card (phase 2): the day's row (made "available" when there is none)
  /// records when and who; nothing else on it changes.
  Future<void> markArrived({
    required String doctorId,
    required String branchId,
    required String date,
  }) {
    return db.writeTransaction((DbTransaction tx) async {
      final String id = statusIdOf(identity.orgId, branchId, doctorId, date);
      final DbRow? existing = await tx.getOptional(DoctorDaySql.statusRow, <Object?>[id]);
      final Map<String, Object?> arrived = <String, Object?>{
        DoctorDayStatusCols.arrivedAt: _stamp,
        DoctorDayStatusCols.arrivedBy: identity.memberId,
      };
      if (existing == null) {
        await tx.insert(Tables.doctorDayStatus, <String, Object?>{
          'id': id,
          DoctorDayStatusCols.branchId: branchId,
          DoctorDayStatusCols.doctorId: doctorId,
          DoctorDayStatusCols.date: date,
          DoctorDayStatusCols.status: DayStatusKind.available.value,
          ...arrived,
        });
      } else {
        await tx.update(Tables.doctorDayStatus, id, <String, Object?>{
          ...arrived,
          // A deleted override comes back as a plain available day with the arrival.
          if (existing[CommonCols.deletedAt] != null) ...<String, Object?>{
            CommonCols.deletedAt: null,
            DoctorDayStatusCols.status: DayStatusKind.available.value,
          },
        });
      }
    });
  }

  Future<void> writeStatus(DbTransaction tx, DoctorDayStatus s, {bool audit = true}) async {
    final String id = _idOf(s);
    final DbRow? existing = await tx.getOptional(DoctorDaySql.statusRow, <Object?>[id]);
    final DbRow row = <String, Object?>{
      ...DoctorDayStatusModel.toRow(s),
      DoctorDayStatusCols.blockedSince: _blockedSince(existing, s),
    };
    if (existing == null) {
      await tx.insert(Tables.doctorDayStatus, <String, Object?>{'id': id, ...row});
    } else {
      await tx.update(Tables.doctorDayStatus, id, row);
    }
    if (s.kind == DayStatusKind.available) {
      // "Back today": nobody needs to phone the patients about the absence any more.
      await LocalCallItemsDatasource.closeForSource(tx, id);
    }
    if (!audit) {
      return;
    }
    await tx.insert(Tables.auditLog, <String, Object?>{
      'actor_member_id': identity.memberId,
      'entity': Tables.doctorDayStatus,
      'entity_id': id,
      'action': 'doctor_day_status_set',
      'diff': jsonEncode(<String, Object?>{'doctor_id': s.doctorId, 'date': s.date, ...row}),
      'reason': s.reasonText ?? s.reason?.value,
      'at': _stamp,
    });
  }

  static bool _blocking(Object? status) =>
      status == DayStatusKind.closed.value || status == DayStatusKind.absent.value;

  /// When the day first became closed or absent: kept from the row while it stays blocking (closed
  /// then absent keeps the closing time), now when it starts blocking, null otherwise. The server
  /// trigger computes the same, so an offline booking made while closed is refused once absent.
  String? _blockedSince(DbRow? existing, DoctorDayStatus s) {
    if (!_blocking(s.kind.value)) {
      return null;
    }
    final Object? kept = existing?[DoctorDayStatusCols.blockedSince];
    if (existing != null &&
        existing[CommonCols.deletedAt] == null &&
        _blocking(existing[DoctorDayStatusCols.status]) &&
        kept is String &&
        kept.isNotEmpty) {
      return kept;
    }
    return _stamp;
  }

  Stream<List<AffectedPatient>> watchAffected(AffectedQuery q) => combineLatest2(
    q.from == q.to && !q.allBranches
        ? db.watch(
            BookingSql.doctorBranchDay,
            parameters: <Object?>[q.doctorId, q.branchId, q.from],
          )
        : db.watch(BookingSql.doctorRange, parameters: <Object?>[q.doctorId, q.from, q.to]),
    // The queue is today's only: the first day of the range.
    db.watch(QueueSql.doctorTickets, parameters: <Object?>[q.doctorId, q.from]),
    (List<DbRow> a, List<DbRow> t) {
      bool here(String branchId) => q.allBranches || branchId == q.branchId;
      final List<AppointmentEntity> appts = a
          .map(AppointmentModel.fromRow)
          .where((AppointmentEntity x) => here(x.branchId))
          .toList();
      final Map<String, AppointmentEntity> byId = <String, AppointmentEntity>{
        for (final AppointmentEntity x in appts) x.id: x,
      };
      final List<TicketEntity> tickets =
          t
              .map(TicketModel.fromRow)
              .where(
                (TicketEntity x) =>
                    here(x.branchId) &&
                    (x.status == TicketStatus.waiting || x.status == TicketStatus.called),
              )
              .toList()
            ..sort((TicketEntity x, TicketEntity y) => x.dueKey.compareTo(y.dueKey));
      return <AffectedPatient>[
        for (final TicketEntity x in tickets)
          if (byId[x.appointmentId] != null)
            AffectedPatient(appointment: byId[x.appointmentId]!, ticket: x),
        for (final AppointmentEntity x in appts)
          if (x.status == AppointmentStatus.booked || x.status == AppointmentStatus.confirmed)
            AffectedPatient(appointment: x),
      ];
    },
  );

  Future<PaidVisit> paidFor(String appointmentId) async {
    final List<DbRow> inv = await db.getAll(DoctorDaySql.liveInvoicesOfAppointment, <Object?>[
      appointmentId,
    ]);
    final List<DbRow> pays = await db.getAll(DoctorDaySql.paidOfAppointment, <Object?>[
      appointmentId,
    ]);
    return PaidVisit(
      appointmentId: appointmentId,
      currency: (inv.isEmpty ? null : inv.first['currency'] as String?) ?? '',
      contactId: inv.isEmpty ? null : inv.first['contact_id'] as String?,
      invoiceIds: <String>[for (final DbRow r in inv) r['id']! as String],
      payments: <PaidPayment>[
        for (final DbRow r in pays)
          PaidPayment(
            id: r['id']! as String,
            invoiceId: r['invoice_id']! as String,
            amountMinor: (r['amount_minor'] as num?)?.toInt() ?? 0,
            refundedMinor: (r['refunded'] as num?)?.toInt() ?? 0,
            methodId: r['payment_method_id'] as String?,
          ),
      ],
    );
  }

  Future<List<PaidPayment>> depositsOf(String receiptNo) async {
    final List<DbRow> rows = await db.getAll(DoctorDaySql.depositsOfReceipt, <Object?>[receiptNo]);
    return <PaidPayment>[
      for (final DbRow r in rows)
        PaidPayment(
          id: r['id']! as String,
          invoiceId: '',
          amountMinor: (r['amount_minor'] as num?)?.toInt() ?? 0,
          refundedMinor: (r['refunded'] as num?)?.toInt() ?? 0,
          methodId: r['payment_method_id'] as String?,
        ),
    ];
  }

  /// A waiting patient moves to [toDoctorId]'s queue: the ticket and its booking change doctor, the
  /// arrival order is kept, and the move is written to the queue history and the audit log.
  Future<void> moveTicketToDoctor({
    required TicketEntity ticket,
    required String toDoctorId,
    required String reasonCode,
    required String reasonText,
    String? periodId,
  }) {
    return db.writeTransaction((DbTransaction tx) async {
      final DbRow? stored = await tx.getOptional(DoctorDaySql.ticketStatus, <Object?>[ticket.id]);
      final TicketStatus now = stored == null
          ? TicketStatus.undone
          : TicketStatus.fromValue(stored['status']);
      if (now != TicketStatus.waiting && now != TicketStatus.called) {
        throw const NotCallableFailure();
      }
      // What the ticket and its booking were, so "Undo last step" can move the patient back.
      final DbRow before = (await tx.getOptional(QueueStepLog.ticketById, <Object?>[ticket.id]))!;
      await tx.update(Tables.queueTickets, ticket.id, <String, Object?>{
        QueueTicketsCols.doctorId: toDoctorId,
        QueueTicketsCols.status: TicketStatus.waiting.value,
        // The old doctor's booking number means nothing in the new line.
        QueueTicketsCols.bookingNo: null,
        QueueTicketsCols.pinned: 0,
      });
      // The new doctor's period of now (or none), so the period counts stay right.
      await tx.update(Tables.appointments, ticket.appointmentId, <String, Object?>{
        AppointmentsCols.doctorId: toDoctorId,
        AppointmentsCols.periodId: periodId,
      });
      await QueueStepLog.write(
        tx,
        before: before,
        action: QueueMoveAction.doctorChanged.value,
        to: TicketStatus.waiting.value,
        at: _stamp,
        reasonCode: reasonCode,
        reasonText: reasonText,
      );
      await tx.insert(Tables.auditLog, <String, Object?>{
        'actor_member_id': identity.memberId,
        'entity': Tables.queueTickets,
        'entity_id': ticket.id,
        'action': 'queue_doctor_changed',
        'diff': jsonEncode(<String, Object?>{
          'ticket_no': ticket.ticketNo,
          'from_doctor_id': ticket.doctorId,
          'to_doctor_id': toDoctorId,
        }),
        'reason': reasonText,
        'at': _stamp,
      });
      await tx.insertEvent(
        contactId: ticket.contactId,
        typeKey: 'appointment_rescheduled',
        data: <String, Object?>{
          'appointment_id': ticket.appointmentId,
          'doctor_id': toDoctorId,
          'reason_code': reasonCode,
        },
      );
    });
  }
}
