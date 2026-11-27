import 'package:equatable/equatable.dart';
import 'package:synapse/features/patients/domain/entities/patient_gender.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';

/// What the call bar needs to name a patient sent in: read from the local data at the call.
class CallInfo extends Equatable {
  const CallInfo({
    required this.ticketId,
    required this.ticketNo,
    required this.doctorId,
    required this.patientName,
    required this.doctorName,
    this.gender,
    this.birthDate,
    this.room,
    this.patientSpoken,
    this.doctorSpoken,
    this.doctorGender,
  });

  final String ticketId;
  final String ticketNo;
  final String doctorId;
  final String patientName;

  /// The doctor as every screen names them, with the title ("Dr. Hala Ali").
  final String doctorName;
  final PatientGender? gender;
  final DateTime? birthDate;

  /// The doctor's room today (the first period's room), when set.
  final String? room;

  /// How the voice says the patient's / doctor's name (review A item 10), when set in their form; the doctor's
  /// with the title. Null: the written name.
  final String? patientSpoken;
  final String? doctorSpoken;

  /// The doctor's gender from the doctor's form (review A item 12); null: guessed from the name.
  final PatientGender? doctorGender;

  @override
  List<Object?> get props => <Object?>[
    ticketId,
    ticketNo,
    doctorId,
    patientName,
    doctorName,
    gender,
    birthDate,
    room,
    patientSpoken,
    doctorSpoken,
    doctorGender,
  ];
}

/// One call on the call bar: who, when, how many times, and the room change's Undo when the call
/// came from "Next in" / "Send in" (so "Not here" can put the room back within the Undo time).
class PatientCall extends Equatable {
  const PatientCall({
    required this.id,
    required this.info,
    required this.calledAt,
    this.undoToken,
    this.count = 1,
    this.pinned = false,
  });

  /// Local id on this PC (bumps with every new call).
  final int id;
  final CallInfo info;
  final DateTime calledAt;
  final String? undoToken;

  /// How many times reception called the patient.
  final int count;

  /// A pinned call stays until it is closed.
  final bool pinned;

  PatientCall copyWith({int? count, bool? pinned, DateTime? calledAt}) => PatientCall(
    id: id,
    info: info,
    calledAt: calledAt ?? this.calledAt,
    undoToken: undoToken,
    count: count ?? this.count,
    pinned: pinned ?? this.pinned,
  );

  @override
  List<Object?> get props => <Object?>[id, info, calledAt, undoToken, count, pinned];
}

/// A patient a screen has just sent in or called, for the call bar; [undoToken] is the room
/// change's 5-second Undo (null for a plain call).
class SentIn extends Equatable {
  const SentIn(this.ticket, {this.undoToken});

  final TicketEntity ticket;
  final String? undoToken;

  @override
  List<Object?> get props => <Object?>[ticket, undoToken];
}
