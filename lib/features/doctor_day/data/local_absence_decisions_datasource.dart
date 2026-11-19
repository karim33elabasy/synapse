import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/absence_cols.dart';
import 'package:synapse/core/db/cols/booking_cols.dart';
import 'package:synapse/core/db/event_keys.dart';
import 'package:synapse/core/db/queue_step_log.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/booking_policy.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/booking/data/datasources/local_booking_datasource.dart';
import 'package:synapse/features/booking/data/models/appointment_model.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/booking/domain/params/booking_params.dart';
import 'package:synapse/features/call_items/data/local_call_items_datasource.dart';
import 'package:synapse/features/call_items/domain/call_item.dart';
import 'package:synapse/features/doctor_day/data/absence_sql.dart';
import 'package:synapse/features/doctor_day/data/absence_tx_reads.dart';
import 'package:synapse/features/doctor_day/data/absence_undo_writer.dart';
import 'package:synapse/features/doctor_day/data/models/absence_decision_model.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_decision.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_failures.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_plan.dart';
import 'package:synapse/features/doctor_day/domain/params/absence_decision_params.dart';
import 'package:synapse/features/doctor_day/domain/rules/decision_plan.dart';
import 'package:synapse/features/doctor_day/domain/usecases/doctor_day_usecases.dart'
    show kDoctorAbsentReason;
import 'package:synapse/features/queue/data/datasources/local_queue_datasource.dart';
import 'package:synapse/features/queue/domain/entities/queue_move_entity.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';

/// The choices of an absence on this PC (specs/011 US2): each one changes the booking through the
/// normal booking and queue paths and then saves its `absence_decisions` row, in one transaction.
class LocalAbsenceDecisionsDatasource {
  const LocalAbsenceDecisionsDatasource({
    required this.db,
    required this.identity,
    required this.clock,
    required this.booking,
    required this.queue,
  });

  final AppDatabase db;
  final CurrentIdentity identity;
  final ClockService clock;
  final LocalBookingDatasource booking;
  final LocalQueueDatasource queue;

  String get _stamp => clock.now().toUtc().toIso8601String();

  /// "Change choice" (specs/011 R8): see [AbsenceUndoWriter.undo].
  Future<AbsenceDecision> undo(UndoWrite w) =>
      AbsenceUndoWriter(db: db, identity: identity, clock: clock, booking: booking).undo(w);

  /// Every choice of an absence, live.
  Stream<List<AbsenceDecision>> watchOfAbsence(String absenceId) => db
      .watch(AbsenceSql.decisions, parameters: <Object?>[absenceId])
      .map((List<DbRow> r) => r.map(AbsenceDecisionModel.fromRow).toList(growable: false));

  /// Saves one choice: the booking change, then the decision row and the history row.
  Future<AbsenceDecision> decide(DecisionWrite w) {
    final DecideRowParams p = w.params;
    return db.writeTransaction((DbTransaction tx) async {
      final AbsenceDecision? last = DecisionPlan.latest(
        await AbsenceTxReads.decisionsOf(tx, p.absence.id, p.row.appointmentId),
      );
      if (last != null && last.kind != AbsenceChoiceKind.keep) {
        throw const AlreadyDecidedFailure();
      }
      final AppointmentEntity a = await AbsenceTxReads.appointment(tx, p.row.appointmentId);
      final TicketEntity? t = await AbsenceTxReads.ticket(tx, a.id);
      final String owner = a.ownerDoctorId;
      final String note = _reason(p.reasonText);
      String? newAppointmentId;
      String? newDoctorId;
      String? newDate;
      int? newStartsMin;
      String? newPeriodId;
      switch (p.choice.kind) {
        case AbsenceChoiceKind.substitute:
          final String to = p.choice.doctorId!;
          // specs/011 US5: a waiting patient keeps the arrival time (`due_key`) and number, now in
          // the substitute's line; one queue step (read before the booking changes) so "Undo last
          // step" moves him back.
          final bool waiting =
              t != null &&
              (t.status == TicketStatus.waiting || t.status == TicketStatus.called) &&
              t.doctorId != to;
          final DbRow? before = waiting
              ? await tx.getOptional(QueueStepLog.ticketById, <Object?>[t.id])
              : null;
          await tx.update(Tables.appointments, a.id, <String, Object?>{
            AppointmentsCols.doctorId: to,
            CoveredForCols.coveredForDoctorId: owner,
          });
          if (waiting && before != null) {
            await tx.update(Tables.queueTickets, t.id, <String, Object?>{
              QueueTicketsCols.doctorId: to,
              CoveredForCols.coveredForDoctorId: owner,
            });
            await QueueStepLog.write(
              tx,
              before: before,
              action: QueueMoveAction.doctorChanged.value,
              to: t.status.value,
              at: _stamp,
              reasonCode: kDoctorAbsentReason,
              reasonText: note,
            );
          }
          newDoctorId = to;
        case AbsenceChoiceKind.newTime:
          final FreePlace place = p.choice.place ?? (throw const NoPlaceFailure());
          final String to = p.choice.doctorId ?? owner;
          final BookingSettings bs = w.settings ?? const BookingSettings();
          newAppointmentId = await _move(tx, p, a, to, bs, place, note);
          newDoctorId = to;
          newDate = AppointmentModel.day(place.day);
          newStartsMin = place.isPeriod ? null : place.startsMin;
          newPeriodId = place.period?.id;
        case AbsenceChoiceKind.cancel:
          await booking.cancelIn(
            tx,
            CancelParams(
              member: p.member,
              appointment: a,
              reasonCode: kDoctorAbsentReason,
              reasonText: note,
            ),
          );
        case AbsenceChoiceKind.sendHome:
          if (t == null || !(t.status == TicketStatus.waiting || t.status == TicketStatus.called)) {
            throw const NotCallableFailure();
          }
          await queue.undoArrivalIn(tx, t, kDoctorAbsentReason, note);
          if (!a.isWalkIn) {
            await booking.cancelIn(
              tx,
              CancelParams(
                member: p.member,
                appointment: await AbsenceTxReads.appointment(tx, a.id),
                reasonCode: kDoctorAbsentReason,
                reasonText: note,
              ),
            );
          }
        case AbsenceChoiceKind.keep:
          throw const NotFoundFailure();
      }
      final int round = last == null ? 0 : last.round + 1;
      final DbRow? moved = newAppointmentId == null
          ? null
          : await tx.getOptional(AbsenceSql.bookingNoOf, <Object?>[newAppointmentId]);
      final AbsenceDecision d = AbsenceDecision(
        id: AbsenceDecisionModel.idOf(
          orgId: identity.orgId,
          absenceId: p.absence.id,
          bookingId: a.id,
          round: round,
        ),
        absenceId: p.absence.id,
        branchId: a.branchId,
        appointmentId: a.id,
        contactId: a.contactId,
        kind: p.choice.kind,
        substituteDoctorId: p.choice.kind == AbsenceChoiceKind.substitute
            ? p.choice.doctorId
            : null,
        newAppointmentId: newAppointmentId,
        newDoctorId: newDoctorId,
        newDate: newDate,
        newStartsMin: newStartsMin,
        newPeriodId: newPeriodId,
        newBookingNo: (moved?[AppointmentsCols.bookingNo] as num?)?.toInt(),
        oldPriceMinor: w.oldPriceMinor,
        newPriceMinor: w.newPriceMinor,
        wasDoctorId: a.doctorId,
        wasDate: a.date,
        wasStartsMin: a.startsMin,
        wasStatus: _was(a.status),
        reversesId: last?.id,
        round: round,
        decidedAt: clock.now().toUtc(),
      );
      await tx.insert(
        Tables.absenceDecisions,
        AbsenceDecisionModel.toRow(d, decidedBy: identity.memberId, decidedAt: _stamp),
      );
      await tx.insertEvent(
        contactId: a.contactId,
        typeKey: EventKeys.absenceDecision,
        data: <String, Object?>{
          'absence_id': p.absence.id,
          'appointment_id': a.id,
          'kind': d.kind.value,
          'doctor_id': ?newDoctorId,
          'new_date': ?newDate,
          'old_price_minor': ?d.oldPriceMinor,
          'new_price_minor': ?d.newPriceMinor,
        },
      );
      // specs/011 US3: the patient's call, in the same write.
      await LocalCallItemsDatasource.openForAbsenceIn(
        tx,
        orgId: identity.orgId,
        d: AbsenceCallDraft(
          absenceId: p.absence.id,
          appointment: a,
          doctorId: p.absence.doctorId,
          change: _callChange(d.kind, newDoctorId == null || newDoctorId == owner),
          newDoctorId: newDoctorId,
          newDate: newDate,
          newStartsMin: newStartsMin,
          oldPriceMinor: d.oldPriceMinor,
          newPriceMinor: d.newPriceMinor,
        ),
      );
      return d;
    });
  }

  /// What the call tells the patient for a choice.
  static CallChange _callChange(AbsenceChoiceKind kind, bool sameDoctor) => switch (kind) {
    AbsenceChoiceKind.substitute => CallChange.substitute,
    AbsenceChoiceKind.newTime => sameDoctor ? CallChange.later : CallChange.otherDoctor,
    AbsenceChoiceKind.cancel => CallChange.cancelled,
    AbsenceChoiceKind.sendHome => CallChange.sentHome,
    AbsenceChoiceKind.keep => CallChange.notChanged,
  };

  /// A new time: a clock-time booking moving to a clock time is rescheduled in place (the same
  /// booking); any other move books the new place first, then cancels the old booking. Returns the
  /// booking that holds the new place.
  Future<String> _move(
    DbTransaction tx,
    DecideRowParams p,
    AppointmentEntity a,
    String doctorId,
    BookingSettings bs,
    FreePlace place,
    String note,
  ) async {
    final bool fixed = a.bookingMode == AppointmentBookingMode.fixedTime && a.startsMin != null;
    if (fixed && !place.isPeriod) {
      await booking.rescheduleIn(
        tx,
        RescheduleParams(
          member: p.member,
          appointment: a,
          doctorId: doctorId == a.doctorId ? null : doctorId,
          date: place.day,
          startsMin: place.startsMin,
          settings: bs,
          reason: kDoctorAbsentReason,
        ),
      );
      return a.id;
    }
    final int minutes = (a.startsMin != null && a.endsMin != null)
        ? (a.endsMin! - a.startsMin!) % (24 * 60)
        : bs.defaultMinutes;
    final String id = await booking.bookIn(
      tx,
      BookParams(
        member: p.member,
        contactId: a.contactId,
        doctorId: doctorId,
        branchId: a.branchId,
        date: place.day,
        startsMin: place.startsMin,
        minutes: minutes,
        settings: bs,
        itemId: a.itemId,
        kind: a.kind == AppointmentKind.walkIn ? AppointmentKind.newVisit : a.kind,
        source: a.source,
        notes: note,
        sameDayConfirmed: true,
        bookingMode: !place.isPeriod
            ? AppointmentBookingMode.fixedTime
            : (bs.policy == BookingPolicy.bookingOrder
                  ? AppointmentBookingMode.bookingOrder
                  : AppointmentBookingMode.period),
        periodId: place.period?.id,
      ),
    );
    await booking.cancelIn(
      tx,
      CancelParams(
        member: p.member,
        appointment: a,
        reasonCode: kDoctorAbsentReason,
        reasonText: note,
      ),
    );
    return id;
  }

  static String? _was(AppointmentStatus s) => switch (s) {
    AppointmentStatus.booked => s.value,
    AppointmentStatus.confirmed => s.value,
    AppointmentStatus.arrived => s.value,
    _ => null,
  };

  static String _reason(String text) {
    final String t = text.trim();
    return t.length > 200 ? t.substring(0, 200) : t;
  }
}
