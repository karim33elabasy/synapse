import 'dart:convert';

import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/appointment_states.dart';
import 'package:synapse/core/db/arrival_hooks.dart';
import 'package:synapse/core/db/cols/booking_cols.dart';
import 'package:synapse/core/db/lead_growth.dart';
import 'package:synapse/core/db/queue_step_log.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/booking_policy.dart';
import 'package:synapse/core/region/clinic_rules_repo_impl.dart';
import 'package:synapse/core/region/when_closed.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/utils/numbering_service.dart';
import 'package:synapse/features/booking/data/datasources/booking_sql.dart';
import 'package:synapse/features/booking/data/datasources/local_booking_datasource.dart';
import 'package:synapse/features/booking/data/datasources/offered_sql.dart';
import 'package:synapse/features/booking/data/models/appointment_model.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/booking/domain/entities/doctor_hours.dart';
import 'package:synapse/features/booking/domain/rules/booking_rules.dart';
import 'package:synapse/features/booking/domain/rules/free_times.dart';
import 'package:synapse/features/booking/domain/rules/intake_rules.dart';
import 'package:synapse/features/doctors/data/models/doctor_day_status_model.dart';
import 'package:synapse/features/doctors/data/models/schedule_model.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_day_status_entity.dart';
import 'package:synapse/features/doctors/domain/entities/period_entity.dart';
import 'package:synapse/features/doctors/domain/rules/day_status_rules.dart';
import 'package:synapse/features/queue/data/datasources/queue_room_writer.dart';
import 'package:synapse/features/queue/data/datasources/queue_sql.dart';
import 'package:synapse/features/queue/data/models/ticket_model.dart';
import 'package:synapse/features/queue/domain/entities/queue_move_entity.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';
import 'package:synapse/features/queue/domain/entities/undo_outcome.dart';
import 'package:synapse/features/queue/domain/params/queue_params.dart';
import 'package:synapse/features/queue/domain/rules/queue_flow.dart';
import 'package:synapse/features/queue/domain/rules/queue_rules.dart';
import 'package:synapse/features/queue/domain/rules/step_history.dart';

/// Arrivals, tickets and moves on this PC (specs/004 T039). Each action is one transaction with its
/// event, move and audit rows.
class LocalQueueDatasource {
  const LocalQueueDatasource({
    required this.db,
    required this.identity,
    required this.clock,
    required this.numbering,
    this.hooks,
  });

  final AppDatabase db;
  final CurrentIdentity identity;
  final ClockService clock;
  final NumberingService numbering;

  /// Other features' work that joins the arrival transaction (the invoice at check-in).
  final ArrivalHooks? hooks;

  ClinicNow get _now => ClinicTime.at(clock.now(), ClinicTime.clinicZone);

  String get _today => ScheduleModel.formatDate(_now.date);

  String get _stamp => clock.now().toUtc().toIso8601String();

  Stream<List<AppointmentEntity>> watchArrivals(String branchId, DateTime day) => db
      .watch(QueueSql.arrivals, parameters: <Object?>[branchId, ScheduleModel.formatDate(day)])
      .map((List<DbRow> rows) => rows.map(AppointmentModel.fromRow).toList());

  Stream<List<TicketEntity>> watchQueue(String branchId, DateTime day) => db
      .watch(QueueSql.tickets, parameters: <Object?>[branchId, ScheduleModel.formatDate(day)])
      .map((List<DbRow> rows) => rows.map(TicketModel.fromRow).toList());

  Stream<List<QueueMoveEntity>> watchMoves(String branchId, DateTime day) => db
      .watch(QueueSql.moves, parameters: <Object?>[branchId, ScheduleModel.formatDate(day)])
      .map((List<DbRow> rows) => rows.map(TicketModel.moveFromRow).toList());

  /// Raises today's ticket counter (start of the queue screen).
  Future<void> reconcile() => numbering.reconcileTickets(_today);

  /// Clinics work past midnight: a clinic day is over only at this clinic-local hour of the next
  /// morning. Before it, yesterday's tickets stay open (review E side finding: at 00:16 a patient
  /// still waiting was closed as "did not come").
  static const int clinicDayEndHour = 6;

  /// Closes tickets left open on past clinic days (see [clinicDayEndHour]); how many were closed.
  Future<int> closePastDays() => room.closePastDays(
    ScheduleModel.formatDate(
      DateTime(
        _now.date.year,
        _now.date.month,
        _now.date.day - (_now.minutes < clinicDayEndHour * 60 ? 1 : 0),
      ),
    ),
  );

  Future<TicketEntity> _insertTicket(
    DbTransaction tx, {
    required AppointmentEntity a,
    required double dueKey,
    required bool onTime,
    int? bookingNo,
    String? lateReason,
  }) async {
    final String date = _today;
    final String at = _stamp;
    // An urgent visit booked on the website (specs/024 US10) arrives as an urgent ticket: the same mark
    // «Urgent» sets by hand (first in the doctor's list), with its move and audit rows.
    final bool urgent = a.kind == AppointmentKind.urgent;
    // One live ticket per booking (server key queue_tickets_appointment_live_key): a booking whose
    // arrival was undone gets its old ticket back (same number when it is the same day) instead of
    // a second one the server would refuse.
    final DbRow? old = await tx.getOptional(
      'SELECT id, date, ticket_no FROM ${Tables.queueTickets} '
      "WHERE appointment_id = ? AND status = 'undone' AND deleted_at IS NULL",
      <Object?>[a.id],
    );
    final String no = old != null && old['date'] == date
        ? old['ticket_no']! as String
        : TicketNumber.format(identity.deviceCode, await numbering.nextTicketSerial(tx, date));
    final Map<String, Object?> row = <String, Object?>{
      QueueTicketsCols.appointmentId: a.id,
      QueueTicketsCols.branchId: a.branchId,
      QueueTicketsCols.doctorId: a.doctorId,
      QueueTicketsCols.contactId: a.contactId,
      QueueTicketsCols.date: date,
      QueueTicketsCols.ticketNo: no,
      QueueTicketsCols.dueKey: dueKey,
      QueueTicketsCols.urgent: urgent ? 1 : 0,
      QueueTicketsCols.bookedOnTime: onTime ? 1 : 0,
      QueueTicketsCols.pinned: 0,
      QueueTicketsCols.status: TicketStatus.waiting.value,
      QueueTicketsCols.arrivedAt: at,
      QueueTicketsCols.calledAt: null,
      QueueTicketsCols.inRoomAt: null,
      QueueTicketsCols.doneAt: null,
      QueueTicketsCols.bookingNo: bookingNo,
      QueueTicketsCols.lateReason: lateReason,
      QueueTicketsCols.missCount: 0,
    };
    final String id;
    if (old != null) {
      id = old['id']! as String;
      await tx.update(Tables.queueTickets, id, row);
    } else {
      id = await tx.insert(Tables.queueTickets, row);
    }
    await tx.insertEvent(
      contactId: a.contactId,
      typeKey: 'patient_arrived',
      data: <String, Object?>{'appointment_id': a.id, 'ticket_no': no},
    );
    if (old == null) {
      await LeadGrowth.arrived(tx, a.contactId, clock.now());
    }
    final TicketEntity ticket = TicketEntity(
      id: id,
      appointmentId: a.id,
      branchId: a.branchId,
      doctorId: a.doctorId,
      contactId: a.contactId,
      date: date,
      ticketNo: no,
      dueKey: dueKey,
      urgent: urgent,
      status: TicketStatus.waiting,
      bookedOnTime: onTime,
      arrivedAt: DateTime.parse(at),
      patientName: a.patientName,
      bookedStartsMin: a.startsMin,
      bookingNo: bookingNo,
      lateReason: lateReason,
    );
    if (urgent) {
      await _move(tx, ticket, QueueMoveAction.urgent, dueKey, dueKey, urgentOnArrivalCode, null);
      await _audit(tx, 'queue_urgent', id, <String, Object?>{
        'ticket_no': no,
        'urgent': true,
      }, urgentOnArrivalCode);
    }
    return ticket;
  }

  /// The reason code of the urgent mark an urgent booking gets when it arrives (no one chose it by hand).
  static const String urgentOnArrivalCode = 'urgent_booking';

  /// For a booking-order patient: the number held, and `arrived_late` when the queue has already
  /// passed it (the number is below the one in the room, or the last one done, and was not served).
  Future<({int? no, String? late})> _orderArrival(
    DbTransaction tx,
    AppointmentEntity a,
    int nowMin,
  ) async {
    final int? no = a.bookingNo;
    if (a.bookingMode != AppointmentBookingMode.bookingOrder || no == null) {
      return (no: no, late: null);
    }
    final List<DbRow> rows = await tx.getAll(
      'SELECT booking_no, status FROM ${Tables.queueTickets} '
      'WHERE doctor_id = ? AND branch_id = ? AND date = ? AND booking_no IS NOT NULL '
      "AND deleted_at IS NULL AND status IN ('in_room', 'called', 'done')",
      <Object?>[a.doctorId, a.branchId, _today],
    );
    int? inRoom;
    final List<int> done = <int>[];
    for (final DbRow r in rows) {
      final int n = (r['booking_no'] as num).toInt();
      if (r['status'] == TicketStatus.done.value) {
        done.add(n);
      } else {
        inRoom = n;
      }
    }
    final bool late = isArrivedLate(
      QueueInput(id: a.id, arrivedMin: nowMin, bookingNo: no),
      QueueContext(policy: BookingPolicy.bookingOrder, inRoomNo: inRoom, doneNos: done),
    );
    return (no: no, late: late ? 'arrived_late' : null);
  }

  /// "Arrived": a ticket for a booked patient.
  Future<TicketEntity> arrive(ArriveParams p) {
    return db.writeTransaction((DbTransaction tx) async {
      final AppointmentEntity a = p.appointment;
      // Read the stored status inside the transaction: a second press (or a change synced from
      // another PC) must not give a second ticket.
      final DbRow? stored = await tx.getOptional(
        'SELECT status FROM ${Tables.appointments} WHERE id = ?',
        <Object?>[a.id],
      );
      final AppointmentStatus now = stored == null
          ? a.status
          : AppointmentStatus.fromValue(stored['status']);
      final Failure? refused = AppointmentStatusRules.can(now, AppointmentAction.arrive);
      if (refused != null) {
        throw refused;
      }
      await _checkArrival(tx, a.doctorId, a.branchId);
      final ({double key, bool onTime}) due = DueKey.at(
        a: a,
        arrival: _now,
        lateAfterMin: p.settings.lateAfterMin,
      );
      final ({int? no, String? late}) order = await _orderArrival(tx, a, _now.minutes);
      final TicketEntity t = await _insertTicket(
        tx,
        a: a,
        dueKey: due.key,
        onTime: due.onTime,
        bookingNo: order.no,
        lateReason: order.late,
      );
      await tx.update(Tables.appointments, a.id, <String, Object?>{
        AppointmentsCols.status: AppointmentStatus.arrived.value,
      });
      await hooks?.arrived(tx, a.id);
      return t;
    });
  }

  /// A walk-in: an appointment that arrives at once, and its ticket.
  Future<TicketEntity> addWalkIn(WalkInParams p) {
    return db.writeTransaction((DbTransaction tx) async {
      final ClinicNow now = _now;
      await _checkDayStatus(tx, p.doctorId, p.branchId, now);
      await _checkIntake(tx, p, now);
      final int? max = p.settings.maxPerPeriod;
      if (max != null && !p.overConfirmed) {
        final int count = await _countInPeriod(tx, p.doctorId, p.branchId, now);
        if (count >= max) {
          throw const PeriodFullFailure();
        }
      }
      // A walk-in pays when added, like a booked patient pays on arrival: the visit opens with the
      // doctor's consultation (or follow-up) service, so the arrival step can bill it.
      final String? itemId = p.freeFollowUp
          ? null
          : await OfferedSql.entryServiceId(
              tx.getAll,
              p.doctorId,
              followUp: p.isFollowUp,
              fee: p.followUpFee,
            );
      final String id = await tx.insert(Tables.appointments, <String, Object?>{
        AppointmentsCols.branchId: p.branchId,
        AppointmentsCols.doctorId: p.doctorId,
        AppointmentsCols.contactId: p.contactId,
        AppointmentsCols.itemId: itemId,
        // A walk-in marked as a follow-up is a follow-up visit that came without a booking: kind
        // follow_up, booking mode walk_in. Checkout then charges it by the follow-up rule even when no
        // earlier visit is on record.
        AppointmentsCols.kind:
            (p.isFollowUp ? AppointmentKind.followUp : AppointmentKind.walkIn).value,
        // The server requires walk-ins to carry booking_mode 'walk_in' (no clock time).
        AppointmentsCols.bookingMode: AppointmentBookingMode.walkIn.value,
        AppointmentsCols.source: AppointmentSource.desk.value,
        AppointmentsCols.date: ScheduleModel.formatDate(now.date),
        AppointmentsCols.status: AppointmentStatus.arrived.value,
        AppointmentsCols.confirmState: ConfirmState.none.value,
        AppointmentsCols.followUpOf: p.isFollowUp ? p.followUpOf : null,
        AppointmentsCols.kindSuggested: p.kindSuggested?.value,
      });
      final AppointmentKind chosen = p.isFollowUp
          ? AppointmentKind.followUp
          : AppointmentKind.newVisit;
      if (p.kindSuggested != null && p.kindSuggested != chosen) {
        await tx.insert(Tables.auditLog, <String, Object?>{
          'actor_member_id': identity.memberId,
          'entity': 'appointments',
          'entity_id': id,
          'action': 'visit_kind_overridden',
          'diff': jsonEncode(<String, Object?>{
            'suggested': p.kindSuggested!.value,
            'chosen': chosen.value,
          }),
          'at': _stamp,
        });
      }
      // The appointment comes first, as on the server, so the journey reads "booked" there too.
      await LeadGrowth.booked(tx, p.contactId, clock.now());
      final AppointmentEntity a = AppointmentEntity(
        id: id,
        branchId: p.branchId,
        doctorId: p.doctorId,
        contactId: p.contactId,
        kind: p.isFollowUp ? AppointmentKind.followUp : AppointmentKind.walkIn,
        source: AppointmentSource.desk,
        date: ScheduleModel.formatDate(now.date),
        status: AppointmentStatus.arrived,
        bookingMode: AppointmentBookingMode.walkIn,
      );
      final TicketEntity t = await _insertTicket(
        tx,
        a: a,
        dueKey: now.minutes.toDouble(),
        onTime: false,
      );
      // The same step a booked arrival takes: the fee invoice when the clinic bills on arrival.
      await hooks?.arrived(tx, id);
      return t;
    });
  }

  /// Refuses "Arrived" for a booked patient when reception closed the doctor's bookings today and
  /// the clinic's rule (`settings.when_closed`) takes no new arrivals then.
  Future<void> _checkArrival(DbTransaction tx, String doctorId, String branchId) async {
    final DbRow? row = await tx.getOptional(DoctorDayStatusModel.one, <Object?>[
      doctorId,
      branchId,
      ScheduleModel.formatDate(_now.date),
    ]);
    if (row == null) {
      return;
    }
    final DbRow? org = await tx.getOptional('SELECT settings FROM ${Tables.organizations} LIMIT 1');
    final WhenClosed rule = WhenClosed.of(
      ClinicRulesRepoImpl.parseSettings(org?['settings'] as String?)['when_closed'],
    );
    final DoctorDayStatus s = DoctorDayStatusModel.fromRow(row);
    if (s.absentAt(_now.minutes)) {
      // specs/011 US5: the doctor is away now; a substitute must take the patient first.
      throw await LocalBookingDatasource.awayFailure(
        tx,
        doctorId: doctorId,
        branchId: branchId,
        date: _now.date,
      );
    }
    if (!DayStatusRules.canAddArrival(s, rule, nowMin: _now.minutes)) {
      throw const DoctorNoArrivalsFailure();
    }
  }

  /// Refuses a walk-in when reception closed the doctor's day, its maximum is reached, the doctor
  /// has left, or is not available (specs/011). The server checks the same.
  Future<void> _checkDayStatus(
    DbTransaction tx,
    String doctorId,
    String branchId,
    ClinicNow now,
  ) async {
    final String date = ScheduleModel.formatDate(now.date);
    final DbRow? row = await tx.getOptional(DoctorDayStatusModel.one, <Object?>[
      doctorId,
      branchId,
      date,
    ]);
    if (row == null) {
      return;
    }
    final DbRow? n = await tx.getOptional(
      'SELECT COUNT(*) AS n FROM ${Tables.appointments} WHERE doctor_id = ? AND branch_id = ? '
      'AND date = ? AND ${ApptStates.takesPlaceBare} AND deleted_at IS NULL',
      <Object?>[doctorId, branchId, date],
    );
    switch (DayStatusRules.refuseNew(
      DoctorDayStatusModel.fromRow(row),
      liveCount: (n?['n'] as num?)?.toInt() ?? 0,
      nowMin: now.minutes,
    )) {
      case null:
        return;
      case DayRefusal.closed:
        throw const DoctorDayClosedFailure();
      case DayRefusal.full:
        throw const DoctorDayFullFailure();
      case DayRefusal.leaves:
        throw const DoctorLeavesEarlyFailure();
      case DayRefusal.startsLate:
        throw const DoctorStartsLateFailure();
      case DayRefusal.away:
        throw await LocalBookingDatasource.awayFailure(
          tx,
          doctorId: doctorId,
          branchId: branchId,
          date: now.date,
        );
    }
  }

  /// The doctor's mode decides (review B item 3): a doctor or period that books by appointment only takes no
  /// walk-in; near the end of the doctor's day (the cut-off) or after it, only "Add anyway" adds one.
  Future<void> _checkIntake(DbTransaction tx, WalkInParams p, ClinicNow now) async {
    final DoctorHours hours = DoctorHours(
      schedules: (await tx.getAll(BookingSql.schedules, <Object?>[
        p.doctorId,
      ])).map(ScheduleModel.fromRow).toList(),
      periods: (await tx.getAll(BookingSql.periods, <Object?>[
        p.doctorId,
      ])).map(PeriodModel.fromRow).toList(),
    );
    final WalkInVerdict v = IntakeRules.walkIn(
      settings: p.settings,
      periods: hours.on(now.date, branchId: p.branchId),
      nowMin: now.minutes,
      hasAnyHours: hours.periods.any((PeriodEntity per) => per.branchId == p.branchId),
    );
    switch (v.refusal) {
      case null:
        return;
      case WalkInRefusal.dayOff:
        final String reason = (p.offDayReason ?? '').trim();
        final CurrentMember? m = p.member;
        if (m == null || !m.can(Permission.adminApproveRequests) || reason.length < 3) {
          throw const WalkInOffDayFailure();
        }
        await tx.insert(Tables.auditLog, <String, Object?>{
          'actor_member_id': identity.memberId,
          'entity': 'doctors',
          'entity_id': p.doctorId,
          'action': 'walk_in_off_day',
          'reason': reason,
          'diff': jsonEncode(<String, Object?>{
            'contact_id': p.contactId,
            'date': ScheduleModel.formatDate(now.date),
          }),
          'at': _stamp,
        });
      case WalkInRefusal.bookingsOnly:
        throw const WalkInBookingsOnlyFailure();
      case WalkInRefusal.afterCutoff:
      case WalkInRefusal.dayOver:
        if (!p.lateConfirmed) {
          throw WalkInLateFailure(
            lastMin: v.lastMin ?? now.minutes,
            dayOver: v.refusal == WalkInRefusal.dayOver,
          );
        }
    }
  }

  /// Bookings of the doctor in the period running now (or the next one today): fixed times that
  /// start in it and period / booking-order bookings of it. Walk-ins take no place (spec 010:
  /// "walk-ins do not count toward a period's maximum"), nor do cancelled or no-show bookings.
  Future<int> _countInPeriod(
    DbTransaction tx,
    String doctorId,
    String branchId,
    ClinicNow now,
  ) async {
    final DoctorHours hours = DoctorHours(
      schedules: (await tx.getAll(BookingSql.schedules, <Object?>[
        doctorId,
      ])).map(ScheduleModel.fromRow).toList(),
      periods: (await tx.getAll(BookingSql.periods, <Object?>[
        doctorId,
      ])).map(PeriodModel.fromRow).toList(),
    );
    final List<PeriodEntity> periods = hours.on(now.date, branchId: branchId);
    PeriodEntity? current;
    for (final PeriodEntity per in periods) {
      if (now.minutes < per.startsMin + per.lengthMin) {
        current = per;
        break;
      }
    }
    if (current == null) {
      return 0;
    }
    final String date = ScheduleModel.formatDate(now.date);
    final List<AppointmentEntity> booked = (await tx.getAll(BookingSql.doctorDay, <Object?>[
      doctorId,
      date,
    ])).map(AppointmentModel.fromRow).toList();
    final int fixed = FreeTimes.countIn(
      current,
      booked.where((AppointmentEntity a) => !a.isWalkIn).toList(),
    );
    final String periodId = current.id;
    final int inPeriod = booked
        .where(
          (AppointmentEntity a) =>
              a.periodId == periodId && a.startsMin == null && !a.isWalkIn && a.takesPlace,
        )
        .length;
    return fixed + inPeriod;
  }

  /// Undoes an arrival before the call: the number is retired, the appointment goes back.
  Future<void> undoArrival(TicketActionParams p) {
    return db.writeTransaction((DbTransaction tx) async {
      if ((p.reasonCode ?? '').isEmpty) {
        throw const ReasonRequiredFailure();
      }
      await undoArrivalIn(tx, p.ticket, p.reasonCode, p.reasonText);
    });
  }

  /// Net money paid on a visit's bills and not refunded (`[appointmentId]`).
  static const String _paidOnVisit =
      'SELECT COALESCE(SUM(p.amount_minor + COALESCE((SELECT SUM(r.amount_minor) '
      'FROM ${Tables.payments} r WHERE r.reverses_payment_id = p.id), 0)), 0) AS net '
      'FROM ${Tables.payments} p JOIN ${Tables.invoices} i ON i.id = p.invoice_id '
      "WHERE i.appointment_id = ? AND p.kind = 'payment' "
      'AND NOT EXISTS (SELECT 1 FROM ${Tables.invoiceVoids} v WHERE v.invoice_id = i.id)';

  /// The arrival was a mistake: the number is retired and the booking is "booked" again, inside
  /// [tx]. Refused while money paid on the visit is not refunded (the refund has its own approval).
  Future<void> undoArrivalIn(
    DbTransaction tx,
    TicketEntity t,
    String? reasonCode,
    String? reasonText,
  ) async {
    {
      if (!QueueSteps.allowed(await _stored(tx, t.id), QueueStep.undoArrival)) {
        throw const NotCallableFailure();
      }
      final DbRow? paid = await tx.getOptional(_paidOnVisit, <Object?>[t.appointmentId]);
      if (((paid?['net'] as num?) ?? 0) > 0) {
        throw const MoneyOnVisitFailure();
      }
      await tx.update(Tables.queueTickets, t.id, <String, Object?>{
        QueueTicketsCols.status: TicketStatus.undone.value,
      });
      final DbRow? a = await tx.getOptional(
        'SELECT kind, booking_mode, confirm_state FROM ${Tables.appointments} WHERE id = ?',
        <Object?>[t.appointmentId],
      );
      final bool walkIn =
          a?['kind'] == AppointmentKind.walkIn.value ||
          a?['booking_mode'] == AppointmentBookingMode.walkIn.value;
      if (a != null && !walkIn) {
        final bool confirmed = a['confirm_state'] == ConfirmState.confirmed.value;
        await tx.update(Tables.appointments, t.appointmentId, <String, Object?>{
          AppointmentsCols.status:
              (confirmed ? AppointmentStatus.confirmed : AppointmentStatus.booked).value,
        });
      } else if (a != null) {
        // A walk-in's appointment was made by the arrival itself: undoing the arrival cancels it, so
        // it is never left "arrived" with no ticket, on no list (review E, B3).
        await tx.update(Tables.appointments, t.appointmentId, <String, Object?>{
          AppointmentsCols.status: AppointmentStatus.cancelled.value,
          AppointmentsCols.cancelReasonCode: arrivalUndoneReason,
          AppointmentsCols.cancelReasonText: _clip(reasonText ?? reasonCode),
        });
      }
      await _move(tx, t, QueueMoveAction.undoArrival, t.dueKey, t.dueKey, reasonCode, reasonText);
      await _audit(tx, 'queue_arrival_undone', t.id, <String, Object?>{
        'ticket_no': t.ticketNo,
      }, reasonText ?? reasonCode);
      await hooks?.undone(tx, t.appointmentId);
    }
  }

  /// `cancel_reason_code` of a walk-in appointment whose arrival was undone.
  static const String arrivalUndoneReason = 'arrival_undone';

  static String? _clip(String? s) => s == null || s.length <= 200 ? s : s.substring(0, 200);

  /// The last step done on [ticketId] today, for the "Undo last step" question; null when none.
  Future<LastStep?> lastStepOf(String ticketId) async {
    final DbRow? r = await db.getOptional(QueueSql.ticket, <Object?>[ticketId]);
    if (r == null) {
      return null;
    }
    final List<DbRow> moves = await db.getAll(QueueStepLog.stepsOf, <Object?>[ticketId]);
    return lastStep(TicketModel.fromRow(r), moves.map(TicketModel.moveFromRow));
  }

  /// "Undo last step": reverts the step [UndoStepParams.expectedKey] names when it is still the
  /// last one; the ticket gets its original place back. Audited (who, when, what).
  Future<LastStep> undoLastStep(UndoStepParams p) {
    return db.writeTransaction((DbTransaction tx) async {
      final DbRow? r = await tx.getOptional(QueueSql.ticket, <Object?>[p.ticketId]);
      if (r == null) {
        throw const StepChangedFailure();
      }
      final TicketEntity t = TicketModel.fromRow(r);
      final List<DbRow> moves = await tx.getAll(QueueStepLog.stepsOf, <Object?>[t.id]);
      final LastStep? step = lastStep(t, moves.map(TicketModel.moveFromRow));
      if (step == null || step.key != p.expectedKey) {
        throw const StepChangedFailure();
      }
      if (step.isArrival) {
        // "Undo last step" never goes past the beginning of the visit (review E, B2): an arrival is
        // taken back only with "Undo arrival" and a reason.
        throw const StepChangedFailure();
      }
      if (step.backTo == TicketStatus.inRoom) {
        final String doctor = (step.restore[QueueTicketsCols.doctorId] as String?) ?? t.doctorId;
        final DbRow? inside = await tx.getOptional(
          'SELECT id FROM ${Tables.queueTickets} WHERE doctor_id = ? AND date = ? '
          "AND status = 'in_room' AND id <> ? AND deleted_at IS NULL",
          <Object?>[doctor, t.date, t.id],
        );
        if (inside != null) {
          throw const RoomTakenFailure();
        }
      }
      // A step that was part of a desk action ("Next" = out + call) is undone with its whole
      // action, never half (review E item 11, B4).
      final DbRow? stepRow = step.moveId == null
          ? null
          : await tx.getOptional(
              'SELECT action_id FROM ${Tables.queueMoves} WHERE id = ?',
              <Object?>[step.moveId],
            );
      final String? actionId = stepRow?['action_id'] as String?;
      if (actionId != null) {
        final UndoOutcome o = await room.undoActionIn(tx, actionId);
        if (o.kind == UndoKind.done) {
          return step;
        }
        throw const StepChangedFailure();
      }
      final DbRow before = (await tx.getOptional(QueueStepLog.ticketById, <Object?>[t.id]))!;
      await QueueStepLog.restore(tx, t.id, t.appointmentId, step.restore);
      await QueueStepLog.write(
        tx,
        before: before,
        action: QueueMoveAction.stepUndone.value,
        to: step.backTo.value,
        at: _stamp,
        undoes: step.moveId,
      );
      await _audit(tx, 'queue_step_undone', t.id, <String, Object?>{
        'ticket_no': t.ticketNo,
        'name': ticketLabel(t),
        'step': step.kind.name,
        'from': t.status.value,
        'to': step.backTo.value,
      }, null);
      return step;
    });
  }

  /// Calls the head of the doctor's list.
  Future<TicketEntity> callNext(CallNextParams p) {
    return db.writeTransaction((DbTransaction tx) async {
      if (p.ordered.isEmpty) {
        throw const NotCallableFailure();
      }
      final TicketEntity t = p.ordered.first;
      // Another PC (the Desk) may have sent this patient in already.
      if (!QueueSteps.allowed(await _stored(tx, t.id), QueueStep.call)) {
        throw const NotCallableFailure();
      }
      final DbRow before = (await tx.getOptional(QueueStepLog.ticketById, <Object?>[t.id]))!;
      await tx.update(Tables.queueTickets, t.id, <String, Object?>{
        QueueTicketsCols.status: TicketStatus.called.value,
        QueueTicketsCols.calledAt: _stamp,
      });
      await QueueStepLog.write(
        tx,
        before: before,
        action: QueueMoveAction.called.value,
        to: TicketStatus.called.value,
        at: _stamp,
      );
      await tx.insertEvent(
        contactId: t.contactId,
        typeKey: 'patient_called',
        data: <String, Object?>{'ticket_no': t.ticketNo},
      );
      return t.copyWith(status: TicketStatus.called);
    });
  }

  /// The room writer: the one place that moves patients in and out of the room (the Desk uses it
  /// too), so both screens always agree.
  QueueRoomWriter get room => QueueRoomWriter(db: db, clock: clock, identity: identity);

  /// "Next in" / "Send in" / "Out" as one plan (with a 5-second Undo token).
  Future<NextInResult> applyRoomPlan(NextInPlan plan) => room.apply(plan);

  Future<NextInResult> markOut(String doctorId, String ticketId) => room.out(doctorId, ticketId);

  Future<NextInResult> markLeft(String ticketId) => room.left(ticketId);

  Future<bool> undoRoom(String token) => room.undo(token);

  /// "Not here ✗": back after the clinic's N patients, at the end of the line, or left; then the
  /// next one is called, in one transaction.
  Future<NextInResult> notHere(NotHereParams p) {
    final TicketEntity t = p.ticket;
    final double? key = switch (p.choice) {
      NotHereChoice.backAfterN => QueueOrder.afterN(p.ordered, t, p.afterN, p.rule, p.clinicMinute),
      NotHereChoice.end => QueueOrder.atEnd(p.ordered, t, p.rule, p.clinicMinute),
      NotHereChoice.left => null,
    };
    return room.notHere(ticketId: t.id, placeKey: key, callNext: p.callNext);
  }

  static void _mustBeDone(NextInResult r) {
    if (r is! Done) {
      throw const NotCallableFailure();
    }
  }

  Future<void> setStage(StageParams p) async {
    final TicketEntity t = p.ticket;
    switch (p.stage) {
      case TicketStage.inRoom:
        final List<TicketEntity> mine = (await db.getAll(QueueSql.doctorTickets, <Object?>[
          t.doctorId,
          t.date,
        ])).map(TicketModel.fromRow).toList();
        _mustBeDone(
          await room.apply(
            planRoom(
              tickets: mine,
              doctorId: t.doctorId,
              expectedInRoomTicketId: QueueLine.inRoom(mine, t.doctorId)?.id,
              rule: p.rule,
              clinicMinute: p.clinicMinute,
              sendIn: t.id,
            ),
          ),
        );
      case TicketStage.done:
        _mustBeDone(await room.out(t.doctorId, t.id));
      case TicketStage.left:
        _mustBeDone(await room.left(t.id));
      case TicketStage.calledLater:
        await db.writeTransaction((DbTransaction tx) async {
          if (!QueueSteps.allowed(t.status, QueueStep.callLater)) {
            throw const NotCallableFailure();
          }
          final double key = QueueOrder.afterNext(p.ordered, t, p.rule, p.clinicMinute);
          final DbRow before = (await tx.getOptional(QueueStepLog.ticketById, <Object?>[t.id]))!;
          await tx.update(Tables.queueTickets, t.id, <String, Object?>{
            QueueTicketsCols.status: TicketStatus.waiting.value,
            QueueTicketsCols.dueKey: key,
            QueueTicketsCols.pinned: 1,
          });
          await QueueStepLog.write(
            tx,
            before: before,
            action: QueueMoveAction.calledLater.value,
            to: TicketStatus.waiting.value,
            at: _stamp,
            toKey: key,
          );
        });
    }
  }

  Future<void> move(MoveParams p) {
    return db.writeTransaction((DbTransaction tx) async {
      final TicketEntity t = p.ticket;
      if (!QueueSteps.allowed(await _stored(tx, t.id), QueueStep.move)) {
        throw const NotCallableFailure();
      }
      if ((p.reasonCode ?? '').isEmpty) {
        throw const ReasonRequiredFailure();
      }
      final double key = QueueOrder.keyBetween(
        p.before == null ? null : QueueOrder.effectiveKey(p.before!, p.rule, p.clinicMinute),
        p.after == null ? null : QueueOrder.effectiveKey(p.after!, p.rule, p.clinicMinute),
      );
      await tx.update(Tables.queueTickets, t.id, <String, Object?>{
        QueueTicketsCols.dueKey: key,
        QueueTicketsCols.pinned: 1,
      });
      await _move(tx, t, QueueMoveAction.move, t.dueKey, key, p.reasonCode, p.reasonText);
      await _audit(tx, 'queue_moved', t.id, <String, Object?>{
        'ticket_no': t.ticketNo,
        'from': t.dueKey,
        'to': key,
      }, p.reasonText ?? p.reasonCode);
    });
  }

  Future<void> setUrgent(UrgentParams p) {
    return db.writeTransaction((DbTransaction tx) async {
      final TicketEntity t = p.ticket;
      if (p.urgent && (p.reasonCode ?? '').isEmpty) {
        throw const ReasonRequiredFailure();
      }
      await tx.update(Tables.queueTickets, t.id, <String, Object?>{
        QueueTicketsCols.urgent: p.urgent ? 1 : 0,
      });
      await _move(
        tx,
        t,
        p.urgent ? QueueMoveAction.urgent : QueueMoveAction.notUrgent,
        t.dueKey,
        t.dueKey,
        p.reasonCode,
        p.reasonText,
      );
      await _audit(tx, 'queue_urgent', t.id, <String, Object?>{
        'ticket_no': t.ticketNo,
        'urgent': p.urgent,
      }, p.reasonText ?? p.reasonCode);
    });
  }

  /// The ticket's stage as stored now (inside the transaction), not as the screen last saw it.
  Future<TicketStatus> _stored(DbTransaction tx, String id) async {
    final DbRow? r = await tx.getOptional(
      'SELECT status FROM ${Tables.queueTickets} WHERE id = ?',
      <Object?>[id],
    );
    return r == null ? TicketStatus.undone : TicketStatus.fromValue(r['status']);
  }

  Future<void> _move(
    DbTransaction tx,
    TicketEntity t,
    QueueMoveAction action,
    double from,
    double to,
    String? code,
    String? text,
  ) => tx.insert(Tables.queueMoves, <String, Object?>{
    QueueMovesCols.ticketId: t.id,
    QueueMovesCols.appointmentId: t.appointmentId,
    QueueMovesCols.action: action.value,
    QueueMovesCols.fromKey: from,
    QueueMovesCols.toKey: to,
    QueueMovesCols.reasonCode: code,
    QueueMovesCols.reasonText: text,
    QueueMovesCols.movedBy: identity.memberId,
    QueueMovesCols.at: _stamp,
  });

  Future<void> _audit(
    DbTransaction tx,
    String action,
    String entityId,
    Map<String, Object?> diff,
    String? reason,
  ) => tx.insert(Tables.auditLog, <String, Object?>{
    'actor_member_id': identity.memberId,
    'entity': 'queue_tickets',
    'entity_id': entityId,
    'action': action,
    'diff': jsonEncode(diff),
    'reason': reason,
    'at': _stamp,
  });
}
