import 'package:equatable/equatable.dart';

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
