import 'package:equatable/equatable.dart';
import 'package:synapse/features/patients/domain/entities/alert_kind.dart';

/// One booked patient or walk-in of today, as the Today screen lists them.
class TodayAppointment extends Equatable {
  const TodayAppointment({
    required this.id,
    required this.contactId,
    required this.patientName,
    required this.doctorId,
    required this.doctorName,
    required this.starts,
    required this.status,
    required this.isWalkIn,
    this.alertKinds = const <AlertKind>[],
  });

  final String id;
  final String contactId;
  final String patientName;
  final String doctorId;
  final String doctorName;

  /// `HH:MM`, null for a walk-in.
  final String? starts;

  /// `booked`, `confirmed`, `arrived`, `in_room`, `done`, `no_show` (cancelled ones are not listed).
  final String status;
  final bool isWalkIn;

  /// Kind words only; the text needs the profile.
  final List<AlertKind> alertKinds;

  bool get notArrived => status == 'booked' || status == 'confirmed';

  @override
  List<Object?> get props => <Object?>[
    id,
    contactId,
    patientName,
    doctorId,
    doctorName,
    starts,
    status,
    isWalkIn,
    alertKinds,
  ];
}

/// A doctor's waiting list today.
class TodayDoctorQueue extends Equatable {
  const TodayDoctorQueue({
    required this.doctorId,
    required this.doctorName,
    required this.waiting,
    required this.inRoomPatient,
    required this.done,
  });

  final String doctorId;
  final String doctorName;
  final int waiting;
  final String? inRoomPatient;
  final int done;

  @override
  List<Object?> get props => <Object?>[doctorId, doctorName, waiting, inRoomPatient, done];
}

/// A ticket marked done today and what is known about its visit; the colleague panel reads these.
class TodayTicket extends Equatable {
  const TodayTicket({
    required this.id,
    required this.appointmentId,
    required this.contactId,
    required this.patientName,
    required this.doctorId,
    required this.doctorName,
    required this.ticketNo,
    required this.status,
    required this.arrivedAt,
    required this.doneAt,
    required this.hasVisit,
    required this.owedMinor,
    required this.nextBooked,
  });

  final String id;
  final String? appointmentId;
  final String contactId;
  final String patientName;
  final String doctorId;
  final String doctorName;

  /// The ticket as printed, e.g. `A-12`.
  final String ticketNo;
  final String status;
  final DateTime? arrivedAt;
  final DateTime? doneAt;

  /// A visit was recorded for this appointment.
  final bool hasVisit;

  /// What the patient still owes (all invoices), in minor units.
  final int owedMinor;

  /// The patient has a later appointment booked.
  final bool nextBooked;

  @override
  List<Object?> get props => <Object?>[
    id,
    appointmentId,
    contactId,
    patientName,
    doctorId,
    doctorName,
    ticketNo,
    status,
    arrivedAt,
    doneAt,
    hasVisit,
    owedMinor,
    nextBooked,
  ];
}

class TodayData extends Equatable {
  const TodayData({
    this.appointments = const <TodayAppointment>[],
    this.queues = const <TodayDoctorQueue>[],
    this.tickets = const <TodayTicket>[],
    this.lastWorkingEndMinutes,
    this.nowMinutes = 0,
  });

  final List<TodayAppointment> appointments;
  final List<TodayDoctorQueue> queues;
  final List<TodayTicket> tickets;

  /// The end of today's last working period in minutes since midnight; null when none.
  final int? lastWorkingEndMinutes;

  /// The clinic's minute of the day now.
  final int nowMinutes;

  int get waitingTotal => queues.fold<int>(0, (int a, TodayDoctorQueue q) => a + q.waiting);

  @override
  List<Object?> get props => <Object?>[
    appointments,
    queues,
    tickets,
    lastWorkingEndMinutes,
    nowMinutes,
  ];
}
