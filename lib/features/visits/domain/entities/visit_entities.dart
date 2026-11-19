import 'package:equatable/equatable.dart';
import 'package:synapse/features/patients/domain/entities/alert_kind.dart';

enum VisitItemKind { service, diagnosis }

class VisitItemEntity extends Equatable {
  const VisitItemEntity({
    required this.id,
    required this.visitId,
    required this.itemId,
    required this.kind,
    required this.qty,
    required this.site,
    required this.notes,
  });

  final String id;
  final String visitId;
  final String itemId;
  final VisitItemKind kind;
  final int qty;
  final String? site;
  final String? notes;

  @override
  List<Object?> get props => <Object?>[id, visitId, itemId, kind, qty, site, notes];
}

class VisitEntity extends Equatable {
  const VisitEntity({
    required this.id,
    required this.contactId,
    required this.branchId,
    required this.doctorId,
    required this.appointmentId,
    required this.visitedAt,
    required this.notes,
    this.items = const <VisitItemEntity>[],
  });

  final String id;
  final String contactId;
  final String branchId;
  final String doctorId;
  final String? appointmentId;
  final DateTime visitedAt;
  final String? notes;
  final List<VisitItemEntity> items;

  @override
  List<Object?> get props => <Object?>[
    id,
    contactId,
    branchId,
    doctorId,
    appointmentId,
    visitedAt,
    notes,
    items,
  ];
}

/// What the visit slip prints: who, with which doctor, and the doctor's usual services and diagnoses
/// as tick boxes (specs/005 FR-024).
class VisitSlipEntity extends Equatable {
  const VisitSlipEntity({
    required this.clinicName,
    required this.branchName,
    required this.patientName,
    required this.patientCode,
    required this.doctorName,
    required this.at,
    required this.ticketNo,
    required this.services,
    required this.diagnoses,
    this.alertKinds = const <AlertKind>[],
    this.coveredForName,
  });

  final String clinicName;
  final String branchName;
  final String patientName;
  final String patientCode;
  final String doctorName;
  final DateTime at;
  final String ticketNo;
  final List<String> services;
  final List<String> diagnoses;

  /// Kind words only: a printed slip can be left on a desk, so no alert text goes on it.
  final List<AlertKind> alertKinds;

  /// The absent doctor a substitute sees this patient for (specs/011 R5).
  final String? coveredForName;

  @override
  List<Object?> get props => <Object?>[
    coveredForName,
    clinicName,
    branchName,
    patientName,
    patientCode,
    doctorName,
    at,
    ticketNo,
    services,
    diagnoses,
    alertKinds,
  ];
}
