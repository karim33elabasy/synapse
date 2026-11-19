import 'package:equatable/equatable.dart';
import 'package:synapse/features/patients/domain/entities/alert_kind.dart';

enum TicketStatus {
  waiting('waiting'),
  called('called'),
  inRoom('in_room'),
  done('done'),
  left('left'),
  undone('undone');

  const TicketStatus(this.value);
  final String value;

  static TicketStatus fromValue(Object? v) =>
      TicketStatus.values.firstWhere((TicketStatus s) => s.value == v, orElse: () => waiting);
}

/// A patient's place in a doctor's queue for one day (specs/004 data-model §4).
class TicketEntity extends Equatable {
  const TicketEntity({
    required this.id,
    required this.appointmentId,
    required this.branchId,
    required this.doctorId,
    required this.contactId,
    required this.date,
    required this.ticketNo,
    required this.dueKey,
    required this.status,
    this.urgent = false,
    this.bookedOnTime = false,
    this.pinned = false,
    this.arrivedAt,
    this.calledAt,
    this.inRoomAt,
    this.doneAt,
    this.patientName,
    this.alertKinds = const <AlertKind>[],
    this.bookedStartsMin,
    this.lateReason,
    this.bookingNo,
    this.missCount = 0,
    this.coveredForDoctorId,
    this.coveredForName,
  });

  final String id;
  final String appointmentId;
  final String branchId;
  final String doctorId;
  final String contactId;
  final String date;
  final String ticketNo;

  /// Minutes since the clinic day's midnight; lower is served first (research R3).
  final double dueKey;
  final bool urgent;
  final bool bookedOnTime;

  /// Placed by hand: its key alone decides its place.
  final bool pinned;
  final TicketStatus status;
  final DateTime? arrivedAt;
  final DateTime? calledAt;
  final DateTime? inRoomAt;
  final DateTime? doneAt;
  final String? patientName;

  /// Kind words of the patient's alerts (no text), for the queue card.
  final List<AlertKind> alertKinds;
  final int? bookedStartsMin;

  /// Why the patient arrived late (slice 010); null when on time.
  final String? lateReason;

  /// The booking number the patient holds, shown on the Desk and in the room.
  final int? bookingNo;

  /// How many times today the patient was called and was not there ("Not here ✗").
  final int missCount;

  /// The absent doctor a substitute ([doctorId]) sees this patient for (specs/011 R5).
  final String? coveredForDoctorId;
  final String? coveredForName;

  TicketEntity copyWith({double? dueKey, bool? urgent, bool? pinned, TicketStatus? status}) =>
      TicketEntity(
        id: id,
        appointmentId: appointmentId,
        branchId: branchId,
        doctorId: doctorId,
        contactId: contactId,
        date: date,
        ticketNo: ticketNo,
        dueKey: dueKey ?? this.dueKey,
        status: status ?? this.status,
        urgent: urgent ?? this.urgent,
        bookedOnTime: bookedOnTime,
        pinned: pinned ?? this.pinned,
        arrivedAt: arrivedAt,
        calledAt: calledAt,
        inRoomAt: inRoomAt,
        doneAt: doneAt,
        patientName: patientName,
        alertKinds: alertKinds,
        bookedStartsMin: bookedStartsMin,
        lateReason: lateReason,
        bookingNo: bookingNo,
        missCount: missCount,
        coveredForDoctorId: coveredForDoctorId,
        coveredForName: coveredForName,
      );

  @override
  List<Object?> get props => <Object?>[
    id,
    appointmentId,
    branchId,
    doctorId,
    contactId,
    date,
    ticketNo,
    dueKey,
    urgent,
    bookedOnTime,
    pinned,
    status,
    arrivedAt,
    calledAt,
    inRoomAt,
    doneAt,
    patientName,
    alertKinds,
    bookedStartsMin,
    lateReason,
    bookingNo,
    missCount,
    coveredForDoctorId,
    coveredForName,
  ];
}
