import 'package:synapse/core/region/not_here_rule.dart';
import 'package:synapse/core/region/when_closed.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/conflicts/domain/booking_conflict.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_day_status_entity.dart';
import 'package:synapse/features/doctors/domain/rules/day_status_rules.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';

/// A doctor working now, as the desk card needs them.
class DoctorLite {
  const DoctorLite({
    required this.id,
    required this.name,
    this.room,
    this.workMode = 'reception_all',
    this.startMin,
    this.endMin,
  });

  final String id;
  final String name;
  final String? room;

  /// The doctor's hours today at the branch (first period's start, last period's end); null: none today.
  final int? startMin;
  final int? endMin;

  /// `reception_all` or `doctor_records` (slice 010 work_mode).
  final String workMode;
}

/// A patient who left the room today and still has something to settle at the desk: the visit is not
/// recorded yet, or its invoice is missing or has a balance.
class UnpaidVisit {
  const UnpaidVisit({
    required this.visitId,
    required this.contactId,
    required this.doctorId,
    required this.patientName,
    required this.total,
    this.paid = 0,
    this.hasInvoice = false,
    this.endedAt,
    this.appointmentId,
    this.recorded = true,
  });

  /// The visit row; empty while nothing was recorded for the appointment yet.
  final String visitId;
  final String contactId;
  final String doctorId;
  final String patientName;
  final num total;
  final num paid;
  final bool hasInvoice;

  /// When the patient left the room (or when the visit was recorded).
  final DateTime? endedAt;
  final String? appointmentId;

  /// False while the visit (diagnosis, services, prices) still has to be entered.
  final bool recorded;

  num get balance => total - paid;

  /// Stable id of the row: the visit, or the appointment while there is no visit.
  String get key => visitId.isNotEmpty ? visitId : (appointmentId ?? contactId);
}

/// The doctor's "ready for the next patient" signal.
class RoomSignalLite {
  const RoomSignalLite({required this.doctorId, required this.readyAt, this.clearedAt});

  final String doctorId;
  final DateTime readyAt;
  final DateTime? clearedAt;

  bool get isReady => clearedAt == null || clearedAt!.isBefore(readyAt);
}

/// A request waiting for this user.
class ApprovalLite {
  const ApprovalLite({required this.id, required this.createdAt, this.subject});

  final String id;
  final DateTime createdAt;
  final String? subject;
}

/// Everything the Desk derives its lists from, read from local SQLite (research R11).
class DeskSnapshot {
  const DeskSnapshot({
    required this.now,
    required this.clinicMinute,
    this.doctors = const <DoctorLite>[],
    this.tickets = const <TicketEntity>[],
    this.appts = const <AppointmentEntity>[],
    this.unpaidVisits = const <UnpaidVisit>[],
    this.roomSignals = const <RoomSignalLite>[],
    this.conflicts = const <BookingConflict>[],
    this.approvals = const <ApprovalLite>[],
    this.reviewOpen = 0,
    this.reviewOldest,
    this.needsCompletion = const <String>{},
    this.unconfirmedTomorrow = const <String>[],
    this.tomorrowAppts = const <AppointmentEntity>[],
    this.cashNotOpened = false,
    this.feeDue = false,
    this.dayStatuses = const <String, DoctorDayStatus>{},
    this.whenClosed = WhenClosed.recommended,
    this.notHereAfter = NotHereRule.recommended,
  });

  /// "Not here ✗" puts the called patient back after this many patients (`settings.not_here_after`).
  final int notHereAfter;

  /// Today's override per doctor id (closed, a maximum, leaves at, absent: specs/011).
  final Map<String, DoctorDayStatus> dayStatuses;

  /// The clinic's rule for a doctor whose bookings are closed for today (`settings.when_closed`).
  final WhenClosed whenClosed;

  /// [doctorId] takes the next patient in today (not absent, nor closed with "stop completely").
  bool canTakeNext(String doctorId) =>
      DayStatusRules.canTakeNext(dayStatuses[doctorId], whenClosed, nowMin: clinicMinute);

  /// [doctorId]'s bookings are closed and the clinic stops such a doctor completely.
  bool closedAndStopped(String doctorId) =>
      DayStatusRules.closedAndStopped(dayStatuses[doctorId], whenClosed);

  final DateTime now;

  /// Minutes since the clinic's midnight.
  final int clinicMinute;
  final List<DoctorLite> doctors;
  final List<TicketEntity> tickets;
  final List<AppointmentEntity> appts;
  final List<UnpaidVisit> unpaidVisits;
  final List<RoomSignalLite> roomSignals;
  final List<BookingConflict> conflicts;
  final List<ApprovalLite> approvals;

  /// How many "To review" entries are open on this PC, and when the oldest was raised (QA fix B, F31).
  final int reviewOpen;
  final DateTime? reviewOldest;

  /// Contact ids whose profile is still incomplete (phone bookings).
  final Set<String> needsCompletion;

  /// Appointment ids of tomorrow that nobody confirmed.
  final List<String> unconfirmedTomorrow;

  /// The rows behind [unconfirmedTomorrow] (name, phone, time) for the call dialog.
  final List<AppointmentEntity> tomorrowAppts;
  final bool cashNotOpened;

  /// A fee is due today (walk-in or arrival) while the drawer is closed.
  final bool feeDue;

  List<TicketEntity> ticketsOf(String doctorId, TicketStatus s) =>
      tickets.where((TicketEntity t) => t.doctorId == doctorId && t.status == s).toList();

  TicketEntity? inRoomOf(String doctorId) {
    final List<TicketEntity> l = ticketsOf(doctorId, TicketStatus.inRoom);
    return l.isEmpty ? null : l.first;
  }

  RoomSignalLite? signalOf(String doctorId) {
    for (final RoomSignalLite s in roomSignals) {
      if (s.doctorId == doctorId && s.isReady) {
        return s;
      }
    }
    return null;
  }
}
