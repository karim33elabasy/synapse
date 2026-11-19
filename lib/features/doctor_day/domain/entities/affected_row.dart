import 'package:equatable/equatable.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_decision.dart';

/// Where an affected booking stands (specs/011 R4): no choice yet, a choice saved, or the patient
/// told about it.
enum AffectedState { needsDecision, decided, told }

/// One booking (or walk-in) an absence touches, with what reception needs to phone and decide:
/// the patient, the phones, the service, the day, the time or the period and number, the branch and
/// what was already paid. Built by `AffectedFinder` from local rows.
class AffectedRow extends Equatable {
  const AffectedRow({
    required this.appointmentId,
    required this.doctorId,
    required this.branchId,
    required this.date,
    required this.status,
    required this.contactId,
    this.coveredForDoctorId,
    this.startsMin,
    this.endsMin,
    this.periodId,
    this.bookingNo,
    this.isWalkIn = false,
    this.ticketId,
    this.ticketStatus,
    this.ticketNo,
    this.patientName = '',
    this.phones = const <String>[],
    this.serviceName,
    this.branchName,
    this.paidMinor = 0,
    this.currency = '',
    this.itemId,
    this.decision,
    this.oldTimeTaken = false,
    this.told = false,
  });

  factory AffectedRow.fake({
    String id = 'ap-1',
    String date = '2026-11-25',
    int? startsMin = 600,
    String status = 'booked',
    String? ticketStatus,
  }) => AffectedRow(
    appointmentId: id,
    doctorId: 'doc-1',
    branchId: 'br-1',
    date: date,
    status: status,
    contactId: 'c-1',
    startsMin: startsMin,
    ticketStatus: ticketStatus,
    patientName: 'Mona Adel',
    phones: const <String>['+201001234567'],
    serviceName: 'Consultation',
    paidMinor: 30000,
    currency: 'EGP',
  );

  final String appointmentId;

  /// The doctor seeing the booking now; [coveredForDoctorId] is the absent doctor a substitute
  /// covers for (US2). The booking belongs to `coveredFor ?? doctorId`.
  final String doctorId;
  final String? coveredForDoctorId;
  final String branchId;

  /// `yyyy-MM-dd`.
  final String date;

  /// The booking's status (`booked`, `confirmed`, `arrived`, …).
  final String status;
  final String contactId;
  final int? startsMin;
  final int? endsMin;
  final String? periodId;
  final int? bookingNo;
  final bool isWalkIn;
  final String? ticketId;

  /// `waiting`, `called`, `in_room`, … or null without a ticket.
  final String? ticketStatus;
  final String? ticketNo;
  final String patientName;
  final List<String> phones;
  final String? serviceName;
  final String? branchName;

  /// What the patient already paid for this visit, net of refunds (piastres).
  final int paidMinor;
  final String currency;

  /// The booked service (catalog item); null when none.
  final String? itemId;

  /// The live decision (US2); null while none.
  final AbsenceDecision? decision;

  /// The last choice was taken back but the booking could not go back to its old place.
  final bool oldTimeTaken;

  /// The live decision's kind (`substitute`, `new_time`, …); null while none.
  String? get liveDecision => decision?.kind.value;

  /// A told call item exists (US3).
  final bool told;

  String get ownerDoctorId => coveredForDoctorId ?? doctorId;

  /// Waiting or called today: here now.
  bool get hereNow => ticketStatus == 'waiting' || ticketStatus == 'called';
  bool get inRoom => ticketStatus == 'in_room';

  AffectedState get state => told
      ? AffectedState.told
      : (liveDecision == null ? AffectedState.needsDecision : AffectedState.decided);

  AffectedRow copyWith({
    AbsenceDecision? decision,
    bool clearDecision = false,
    bool? oldTimeTaken,
    bool? told,
    String? date,
    int? startsMin,
  }) => AffectedRow(
    appointmentId: appointmentId,
    doctorId: doctorId,
    coveredForDoctorId: coveredForDoctorId,
    branchId: branchId,
    date: date ?? this.date,
    status: status,
    contactId: contactId,
    startsMin: startsMin ?? this.startsMin,
    endsMin: endsMin,
    periodId: periodId,
    bookingNo: bookingNo,
    isWalkIn: isWalkIn,
    ticketId: ticketId,
    ticketStatus: ticketStatus,
    ticketNo: ticketNo,
    patientName: patientName,
    phones: phones,
    serviceName: serviceName,
    branchName: branchName,
    paidMinor: paidMinor,
    currency: currency,
    itemId: itemId,
    decision: clearDecision ? null : (decision ?? this.decision),
    oldTimeTaken: oldTimeTaken ?? this.oldTimeTaken,
    told: told ?? this.told,
  );

  @override
  List<Object?> get props => <Object?>[
    appointmentId,
    doctorId,
    coveredForDoctorId,
    branchId,
    date,
    status,
    contactId,
    startsMin,
    endsMin,
    periodId,
    bookingNo,
    isWalkIn,
    ticketId,
    ticketStatus,
    ticketNo,
    patientName,
    phones,
    serviceName,
    branchName,
    paidMinor,
    currency,
    itemId,
    decision,
    oldTimeTaken,
    told,
  ];
}
