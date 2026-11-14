import 'dart:convert';

import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/events_cols.dart';
import 'package:synapse/core/db/event_keys.dart';
import 'package:synapse/features/patients/domain/entities/patient_history_entry_entity.dart';

class PatientHistoryEntryModel extends PatientHistoryEntryEntity {
  const PatientHistoryEntryModel({
    required super.id,
    required super.type,
    required super.occurredAt,
    super.changedFields,
  });

  factory PatientHistoryEntryModel.fromRow(DbRow row) {
    Map<String, dynamic> data = const <String, dynamic>{};
    try {
      final Object? decoded = jsonDecode(row[EventsCols.data] as String? ?? '{}');
      if (decoded is Map<String, dynamic>) {
        data = decoded;
      }
    } catch (_) {}
    final Object? changes = data['changes'];
    final String key = row[EventsCols.eventTypeKey] as String? ?? '';
    final PatientHistoryType type = key == EventKeys.contactCreated
        ? PatientHistoryType.registered
        : key == EventKeys.balanceReminded
        ? PatientHistoryType.balanceReminded
        : (data['reason'] == 'family_link' && changes == null
              ? PatientHistoryType.familyLinked
              : PatientHistoryType.detailsChanged);
    return PatientHistoryEntryModel(
      id: row[CommonCols.id] as String? ?? '',
      type: type,
      occurredAt:
          DateTime.tryParse(row[EventsCols.occurredAt] as String? ?? '')?.toUtc() ??
          DateTime.utc(1970),
      changedFields: changes is Map<String, dynamic> ? changes.keys.toList() : const <String>[],
    );
  }
}
