import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';

class ArriveParams {
  const ArriveParams({required this.member, required this.appointment, required this.settings});

  final CurrentMember? member;
  final AppointmentEntity appointment;
  final BookingSettings settings;
}

class WalkInParams {
  const WalkInParams({
    required this.member,
    required this.contactId,
    required this.doctorId,
    required this.branchId,
    required this.settings,
    this.overConfirmed = false,
    this.isFollowUp = false,
    this.followUpOf,
    this.kindSuggested,
    this.freeFollowUp = false,
  });

  final CurrentMember? member;
  final String contactId;
  final String doctorId;
  final String branchId;
  final BookingSettings settings;

  /// Reception marked the walk-in as a follow-up of [followUpOf] (suggested by the clinic's rules).
  final bool isFollowUp;
  final String? followUpOf;

  /// The follow-up costs nothing by the clinic's rule: no service is put on the visit, so no fee
  /// is asked when the patient is added.
  final bool freeFollowUp;

  /// What the system suggested; an audit row is kept when reception chose otherwise.
  final AppointmentKind? kindSuggested;

  /// "Add anyway" was chosen after "The period is full".
  final bool overConfirmed;
}

enum TicketStage { inRoom, done, left, calledLater }

class TicketActionParams {
  const TicketActionParams({
    required this.member,
    required this.ticket,
    this.reasonCode,
    this.reasonText,
  });

  final CurrentMember? member;
  final TicketEntity ticket;
  final String? reasonCode;
  final String? reasonText;
}

class StageParams {
  const StageParams({
    required this.member,
    required this.ticket,
    required this.stage,
    this.ordered = const <TicketEntity>[],
    this.rule = QueueRule.firstDue,
    this.clinicMinute = 0,
  });

  final CurrentMember? member;
  final TicketEntity ticket;
  final TicketStage stage;

  /// The doctor's waiting list in order (for "called again later").
  final List<TicketEntity> ordered;

  /// The doctor's queue rule and the clinic minute the list was ordered at.
  final QueueRule rule;
  final int clinicMinute;
}

class MoveParams {
  const MoveParams({
    required this.member,
    required this.ticket,
    required this.before,
    required this.after,
    required this.reasonCode,
    this.reasonText,
    this.rule = QueueRule.firstDue,
    this.clinicMinute = 0,
  });

  final CurrentMember? member;
  final TicketEntity ticket;
  final QueueRule rule;
  final int clinicMinute;

  /// The neighbours at the new place (null at an end).
  final TicketEntity? before;
  final TicketEntity? after;
  final String? reasonCode;
  final String? reasonText;
}

class UrgentParams {
  const UrgentParams({
    required this.member,
    required this.ticket,
    required this.urgent,
    this.reasonCode,
    this.reasonText,
  });

  final CurrentMember? member;
  final TicketEntity ticket;
  final bool urgent;
  final String? reasonCode;
  final String? reasonText;
}

class CallNextParams {
  const CallNextParams({required this.member, required this.ordered});

  final CurrentMember? member;

  /// The doctor's waiting list in order; the first is called.
  final List<TicketEntity> ordered;
}
