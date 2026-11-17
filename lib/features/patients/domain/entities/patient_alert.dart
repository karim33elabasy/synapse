import 'package:equatable/equatable.dart';
import 'package:synapse/features/patients/domain/entities/alert_kind.dart';

/// One medical alert (allergy, chronic disease, medication, pregnancy) on a patient.
class PatientAlert extends Equatable {
  const PatientAlert({
    required this.id,
    required this.contactId,
    required this.kind,
    required this.text,
    required this.recordedAt,
    this.recheckOn,
  });

  final String id;
  final String contactId;
  final AlertKind kind;

  /// 1 to 200 characters after trim.
  final String text;

  /// Clinic date it was written (date only, UTC midnight).
  final DateTime recordedAt;

  /// Pregnancy only: when someone should confirm it again.
  final DateTime? recheckOn;

  /// A pregnancy whose re-check date has passed shows as "check".
  bool needsRecheck(DateTime today) =>
      kind == AlertKind.pregnancy && recheckOn != null && !recheckOn!.isAfter(today);

  @override
  List<Object?> get props => <Object?>[id, contactId, kind, text, recordedAt, recheckOn];
}
