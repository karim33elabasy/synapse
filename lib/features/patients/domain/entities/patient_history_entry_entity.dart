import 'package:equatable/equatable.dart';

enum PatientHistoryType { registered, detailsChanged, familyLinked, balanceReminded }

/// One column of a details change: what it was and what it became (null: empty).
class PatientFieldChange extends Equatable {
  const PatientFieldChange({required this.field, this.from, this.to});

  /// The contact column (`full_name`, `area`...).
  final String field;
  final String? from;
  final String? to;

  @override
  List<Object?> get props => <Object?>[field, from, to];
}

/// One line of a patient's history (from the append-only `events` table).
class PatientHistoryEntryEntity extends Equatable {
  const PatientHistoryEntryEntity({
    required this.id,
    required this.type,
    required this.occurredAt,
    this.changedFields = const <String>[],
    this.changes = const <PatientFieldChange>[],
    this.actorName,
  });

  final String id;
  final PatientHistoryType type;
  final DateTime occurredAt;

  /// Column names that changed, for `detailsChanged`.
  final List<String> changedFields;

  /// The same columns with their old and new values, where the event stored them.
  final List<PatientFieldChange> changes;

  /// The member who made the change (null when unknown).
  final String? actorName;

  @override
  List<Object?> get props => <Object?>[id, type, occurredAt, changedFields, changes, actorName];
}
