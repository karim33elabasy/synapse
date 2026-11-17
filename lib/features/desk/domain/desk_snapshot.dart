import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/conflicts/domain/booking_conflict.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';

/// A doctor working now, as the desk card needs them.
class DoctorLite {
  const DoctorLite({
    required this.id,
    required this.name,
    this.room,
    this.workMode = 'reception_all',
  });

  final String id;
  final String name;
  final String? room;

  /// `reception_all` or `doctor_records` (slice 010 work_mode).
  final String workMode;
}

/// A finished visit with services whose invoice is missing or has a balance.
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
  });

  final String visitId;
  final String contactId;
  final String doctorId;
  final String patientName;
  final num total;
  final num paid;
  final bool hasInvoice;
  final DateTime? endedAt;

  num get balance => total - paid;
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
    this.needsCompletion = const <String>{},
    this.unconfirmedTomorrow = const <String>[],
    this.syncIssueIds = const <String>[],
    this.cashNotOpened = false,
    this.feeDue = false,
  });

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

  /// Contact ids whose profile is still incomplete (phone bookings).
  final Set<String> needsCompletion;

  /// Appointment ids of tomorrow that nobody confirmed.
  final List<String> unconfirmedTomorrow;
  final List<String> syncIssueIds;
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
