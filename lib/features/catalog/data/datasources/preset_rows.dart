import 'dart:convert';

import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/utils/deterministic_id.dart';
import 'package:synapse/core/utils/search_normalizer.dart';
import 'package:synapse/features/catalog/data/models/department_model.dart';
import 'package:synapse/features/catalog/domain/entities/preset.dart';

/// The rows a preset writes in the setup guide. Ids are derived from the preset keys, so two PCs that add the same specialty write the
/// same rows; a row whose derived id is there already (even deleted) is never written again.
abstract class PresetRows {
  static String departmentId(String orgId, String specialtyKey) =>
      DeterministicId.of(orgId, 'dept:$specialtyKey');

  static String serviceId(String orgId, String presetKey) =>
      DeterministicId.of(orgId, 'svc:$presetKey');

  static String diagnosisId(String orgId, String presetKey) =>
      DeterministicId.of(orgId, 'diag:$presetKey');

  /// Creates the specialty's department, or turns its deleted copy back on.
  static Future<void> addDepartment(DbTransaction tx, String id, PresetSpecialty s) async {
    final DbRow? row = await tx.getOptional(
      'SELECT id FROM ${Tables.departments} WHERE id = ?',
      <Object?>[id],
    );
    if (row != null) {
      await tx.update(Tables.departments, id, <String, Object?>{
        'is_active': 1,
        'deleted_at': null,
      });
      return;
    }
    await tx.insert(Tables.departments, <String, Object?>{
      'id': id,
      'name': s.name('ar'),
      'name_i18n': DepartmentModel.encodeNames(s.names),
      // The server allows the eight colours 0-7.
      'color_index': s.colorIndex % 8,
      'preset_key': s.key,
      'is_active': 1,
    });
  }

  /// Adds one preset service to [departmentId]. Returns false when its row exists already.
  static Future<bool> addService(
    DbTransaction tx,
    String orgId,
    String departmentId,
    PresetService p,
  ) async {
    final String id = serviceId(orgId, p.key);
    if (await _exists(tx, id)) {
      return false;
    }
    await tx.insert(Tables.catalogItems, <String, Object?>{
      'id': id,
      'department_id': departmentId,
      'kind': 'service',
      'service_type': p.serviceType,
      'name': p.name('ar'),
      'name_i18n': jsonEncode(p.names),
      'duration_min': p.durationMin,
      'preset_key': p.key,
      'search_text': SearchNormalizer.normalize(p.names.values.join(' ')),
      'is_active': 1,
    });
    return true;
  }

  /// Adds one preset diagnosis to [departmentId] (a catalog item of kind `diagnosis`, no price).
  /// Returns false when its row exists already.
  static Future<bool> addDiagnosis(
    DbTransaction tx,
    String orgId,
    String departmentId,
    PresetDiagnosis d,
  ) async {
    final String id = diagnosisId(orgId, d.key);
    if (await _exists(tx, id)) {
      return false;
    }
    await tx.insert(Tables.catalogItems, <String, Object?>{
      'id': id,
      'department_id': departmentId,
      'kind': 'diagnosis',
      'name': d.name('ar'),
      'name_i18n': jsonEncode(d.names),
      'preset_key': d.key,
      'search_text': SearchNormalizer.normalize(d.names.values.join(' ')),
      'is_active': 1,
    });
    return true;
  }

  static Future<bool> _exists(DbTransaction tx, String id) async =>
      await tx.getOptional('SELECT id FROM ${Tables.catalogItems} WHERE id = ?', <Object?>[id]) !=
      null;
}
