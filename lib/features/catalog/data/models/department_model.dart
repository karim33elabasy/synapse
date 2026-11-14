import 'dart:convert';

import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/features/catalog/domain/entities/department_entity.dart';

/// A row of the local `departments` table as the catalog reads it.
abstract class DepartmentModel {
  static DepartmentEntity fromRow(DbRow r) => DepartmentEntity(
    id: r['id']! as String,
    name: (r['name'] as String?) ?? '',
    nameI18n: decodeNames(r['name_i18n'] as String?),
    colorIndex: (r['color_index'] as int?) ?? 0,
    isActive: ((r['is_active'] as int?) ?? 1) == 1,
    presetKey: r['preset_key'] as String?,
    followUp: _policy(r['follow_up'] as String?),
  );

  static Map<String, dynamic>? _policy(String? raw) {
    if (raw == null || raw.isEmpty) {
      return null;
    }
    try {
      final Object? v = jsonDecode(raw);
      return v is Map<String, dynamic> ? v : null;
    } on FormatException {
      return null;
    }
  }

  /// The `name_i18n` JSON text as a map; anything unreadable is empty (the name still shows).
  static Map<String, String> decodeNames(String? raw) {
    if (raw == null || raw.isEmpty) {
      return <String, String>{};
    }
    try {
      final Object? v = jsonDecode(raw);
      if (v is! Map) {
        return <String, String>{};
      }
      return <String, String>{
        for (final MapEntry<dynamic, dynamic> e in v.entries) '${e.key}': '${e.value}',
      };
    } on FormatException {
      return <String, String>{};
    }
  }

  static String encodeNames(Map<String, String> names) => jsonEncode(names);
}
