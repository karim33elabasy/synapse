import 'dart:convert';

import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/absence_cols.dart';
import 'package:synapse/core/db/cols/booking_cols.dart';
import 'package:synapse/core/db/event_keys.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/booking/data/datasources/local_booking_datasource.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/booking/domain/params/booking_params.dart';
import 'package:synapse/features/call_items/data/local_call_items_datasource.dart';
import 'package:synapse/features/doctor_day/data/absence_sql.dart';
import 'package:synapse/features/doctor_day/data/absence_tx_reads.dart';
import 'package:synapse/features/doctor_day/data/models/absence_decision_model.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_decision.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_failures.dart';
import 'package:synapse/features/doctor_day/domain/params/absence_decision_params.dart';
import 'package:synapse/features/doctor_day/domain/rules/decision_plan.dart';
import 'package:synapse/features/doctor_day/domain/usecases/doctor_day_usecases.dart'
    show kDoctorAbsentReason;
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';

/// "Change choice" on an absence row (specs/011 R8), used by the decisions data source.
class AbsenceUndoWriter {
  const AbsenceUndoWriter({
    required this.db,
    required this.identity,
    required this.clock,
    required this.booking,
  });

  final AppDatabase db;
  final CurrentIdentity identity;
  final ClockService clock;
  final LocalBookingDatasource booking;

  String get _stamp => clock.now().toUtc().toIso8601String();

  /// "Change choice": puts the booking back through the normal paths, then saves a `keep` row that
  /// reverses the live choice. Refused once the patient was told. A new time whose old place is gone
  /// stays where it is and the row reads "Old time taken".
  Future<AbsenceDecision> undo(UndoWrite w) {
    final UndoDecisionParams p = w.params;
    return db.writeTransaction((DbTransaction tx) async {
      final AbsenceDecision? live = DecisionPlan.liveDecision(
        await AbsenceTxReads.decisionsOf(tx, p.absence.id, p.row.appointmentId),
      );
      if (live == null) {
        throw const AlreadyDecidedFailure();
      }
      if (live.kind == AbsenceChoiceKind.sendHome) {
        throw const NotReversibleFailure();
      }
      final String since = (live.decidedAt ?? DateTime.utc(2000)).toUtc().toIso8601String();
      if (await tx.getOptional(AbsenceSql.toldSince, <Object?>[live.appointmentId, since]) !=
          null) {
        throw const PatientToldFailure();
      }
      final AppointmentEntity a = await AbsenceTxReads.appointment(tx, live.appointmentId);
      String? note;
      switch (live.kind) {
        case AbsenceChoiceKind.substitute:
          await _uncover(tx, a);
        case AbsenceChoiceKind.newTime:
          note = await _moveBack(tx, p, live, w.settings ?? const BookingSettings());
        case AbsenceChoiceKind.cancel:
          await _restore(tx, a, live.wasStatus);
        case AbsenceChoiceKind.sendHome:
        case AbsenceChoiceKind.keep:
          break;
      }
      await tx.insert(Tables.auditLog, <String, Object?>{
        'actor_member_id': identity.memberId,
        'entity': Tables.appointments,
        'entity_id': a.id,
        'action': 'absence_decision_reversed',
        'diff': jsonEncode(<String, Object?>{
          'absence_id': p.absence.id,
          'kind': live.kind.value,
          'note': ?note,
        }),
        'reason': kDoctorAbsentReason,
        'at': _stamp,
      });
      final AbsenceDecision d = AbsenceDecision(
        id: AbsenceDecisionModel.idOf(
          orgId: identity.orgId,
          absenceId: p.absence.id,
          bookingId: a.id,
          round: live.round + 1,
        ),
        absenceId: p.absence.id,
        branchId: live.branchId,
        appointmentId: a.id,
        contactId: live.contactId,
        kind: AbsenceChoiceKind.keep,
        note: note,
        reversesId: live.id,
        round: live.round + 1,
        decidedAt: clock.now().toUtc(),
      );
      await tx.insert(
        Tables.absenceDecisions,
        AbsenceDecisionModel.toRow(d, decidedBy: identity.memberId, decidedAt: _stamp),
      );
      // Nobody calls about a choice that is gone (specs/011 US3).
      await LocalCallItemsDatasource.closeForAbsenceBookingIn(tx, p.absence.id, a.id);
      await tx.insertEvent(
        contactId: live.contactId,
        typeKey: EventKeys.absenceDecisionReversed,
        data: <String, Object?>{
          'absence_id': p.absence.id,
          'appointment_id': a.id,
          'kind': live.kind.value,
          'note': ?note,
        },
      );
      return d;
    });
  }

  /// The substitute steps back: the booking (and a waiting ticket) goes back to its own doctor.
  Future<void> _uncover(DbTransaction tx, AppointmentEntity a) async {
    final String? owner = a.coveredForDoctorId;
    if (owner == null) {
      return;
    }
    await tx.update(Tables.appointments, a.id, <String, Object?>{
      AppointmentsCols.doctorId: owner,
      CoveredForCols.coveredForDoctorId: null,
    });
    final TicketEntity? t = await AbsenceTxReads.ticket(tx, a.id);
    if (t != null && t.coveredForDoctorId != null) {
      await tx.update(Tables.queueTickets, t.id, <String, Object?>{
        QueueTicketsCols.doctorId: t.coveredForDoctorId,
        CoveredForCols.coveredForDoctorId: null,
      });
    }
  }

  /// Puts a moved booking back: in place when it was rescheduled, else the new booking is cancelled
  /// and the old one comes back. Returns `old_time_taken` when the old time is gone.
  Future<String?> _moveBack(
    DbTransaction tx,
    UndoDecisionParams p,
    AbsenceDecision live,
    BookingSettings bs,
  ) async {
    final String? moved = live.newAppointmentId;
    if (moved == live.appointmentId) {
      final AppointmentEntity a = await AbsenceTxReads.appointment(tx, live.appointmentId);
      final DateTime? day = DateTime.tryParse(live.wasDate ?? '');
      final int? starts = live.wasStartsMin;
      if (day == null || starts == null) {
        return AbsenceDecision.oldTimeTaken;
      }
      try {
        await booking.rescheduleIn(
          tx,
          RescheduleParams(
            member: p.member,
            appointment: a,
            doctorId: live.wasDoctorId == a.doctorId ? null : live.wasDoctorId,
            date: day,
            startsMin: starts,
            settings: bs,
            reason: kDoctorAbsentReason,
          ),
        );
        return null;
      } on Failure catch (f) {
        if (f is TimeTakenFailure || f is OutsideHoursFailure || f is PeriodFullFailure) {
          return AbsenceDecision.oldTimeTaken;
        }
        rethrow;
      }
    }
    if (moved != null) {
      final AppointmentEntity n = await AbsenceTxReads.appointment(tx, moved);
      if (n.status == AppointmentStatus.booked || n.status == AppointmentStatus.confirmed) {
        await booking.cancelIn(
          tx,
          CancelParams(member: p.member, appointment: n, reasonCode: kDoctorAbsentReason),
        );
      }
    }
    await _restore(tx, await AbsenceTxReads.appointment(tx, live.appointmentId), live.wasStatus);
    return null;
  }

  /// A cancelled booking is booked again (its status before the choice).
  Future<void> _restore(DbTransaction tx, AppointmentEntity a, String? wasStatus) async {
    if (a.status != AppointmentStatus.cancelled) {
      return;
    }
    await tx.update(Tables.appointments, a.id, <String, Object?>{
      AppointmentsCols.status: wasStatus == AppointmentStatus.confirmed.value
          ? AppointmentStatus.confirmed.value
          : AppointmentStatus.booked.value,
      AppointmentsCols.cancelReasonCode: null,
      AppointmentsCols.cancelReasonText: null,
    });
  }
}
