import 'package:equatable/equatable.dart';

enum PatientHistoryType { registered, detailsChanged, familyLinked, balanceReminded }

/// One line of a patient's history (from the append-only `events` table).
class PatientHistoryEntryEntity extends Equatable {
  const PatientHistoryEntryEntity({
    required this.id,
    required this.type,
    required this.occurredAt,
    this.changedFields = const <String>[],
  });

  final String id;
  final PatientHistoryType type;
  final DateTime occurredAt;

  /// Column names that changed, for `detailsChanged`.
  final List<String> changedFields;

  @override
  List<Object?> get props => <Object?>[id, type, occurredAt, changedFields];
}
