import 'dart:convert';

import 'package:synapse/core/auth/system_member.dart';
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
    super.changes,
    super.actorName,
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
      changes: changes is Map<String, dynamic>
          ? <PatientFieldChange>[
              for (final MapEntry<String, dynamic> c in changes.entries)
                PatientFieldChange(
                  field: c.key,
                  from: c.value is Map ? _text((c.value as Map<dynamic, dynamic>)['from']) : null,
                  to: c.value is Map
                      ? _text((c.value as Map<dynamic, dynamic>)['to'])
                      : _text(c.value),
                ),
            ]
          : const <PatientFieldChange>[],
      actorName: _name(row['actor_name'] as String?),
    );
  }

  static String? _text(Object? v) {
    final String t = v == null ? '' : '$v'.trim();
    return t.isEmpty ? null : t;
  }

  static String? _name(String? v) =>
      v == null || v.trim().isEmpty ? null : memberNameLabel(v.trim());
}
