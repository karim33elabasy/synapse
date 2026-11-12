import 'dart:convert';

import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/utils/deterministic_id.dart';
import 'package:synapse/core/utils/search_normalizer.dart';
import 'package:synapse/features/catalog/data/datasources/catalog_sql.dart';
import 'package:synapse/features/catalog/data/models/department_model.dart';
import 'package:synapse/features/catalog/data/models/service_model.dart';
import 'package:synapse/features/catalog/domain/entities/department_entity.dart';
import 'package:synapse/features/catalog/domain/entities/preset.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';
import 'package:synapse/features/catalog/domain/rules/preset_merge.dart';

/// The catalog on this PC: reads for the screens and the one write that adds a preset (specs/003
/// T056). Every row it writes is synced to the clinic; ids are derived from the preset keys so two
/// PCs that add the same specialty make the same rows.
class LocalCatalogDatasource {
  const LocalCatalogDatasource({required this.db, required this.identity, required this.clock});

  final AppDatabase db;
  final CurrentIdentity identity;
  final ClockService clock;

  Stream<List<DepartmentEntity>> watchDepartments() {
    return db
        .watch(CatalogSql.departments)
        .map((List<DbRow> rows) => rows.map(DepartmentModel.fromRow).toList());
  }

  Stream<List<ServiceEntity>> watchServices({
    String query = '',
    String? departmentId,
    bool onlyNeedingPrice = false,
    bool includeInactive = false,
  }) {
    final ({String sql, List<Object?> args}) q = CatalogSql.services(
      query: query,
      departmentId: departmentId,
      onlyNeedingPrice: onlyNeedingPrice,
      includeInactive: includeInactive,
    );
    return db
        .watch(q.sql, parameters: q.args)
        .map((List<DbRow> rows) => rows.map(ServiceModel.fromRow).toList());
  }

  Stream<int> watchNeedingPriceCount() {
    return db
        .watch(CatalogSql.needingPriceCount)
        .map((List<DbRow> rows) => (rows.first['n'] as int?) ?? 0)
        .distinct();
  }

  /// Adds the chosen services of each chosen specialty. A specialty that is not in the clinic yet is
  /// created; a service already there (same preset key, or the same name) is not added again. One
  /// `audit_log` row records what was added.
  Future<void> applyPreset({
    required List<PresetSpecialty> specialties,
    required Map<String, Set<String>> chosenServiceKeys,
    required String languageCode,
  }) {
    return db.writeTransaction((DbTransaction tx) async {
      final List<String> added = <String>[];
      String? firstDepartment;
      for (final PresetSpecialty s in specialties) {
        final Set<String> wanted = chosenServiceKeys[s.key] ?? <String>{};
        if (wanted.isEmpty) {
          continue;
        }
        final String deptId = DeterministicId.of(identity.orgId, 'dept:${s.key}');
        final DbRow? existingDept = await tx.getOptional(
          'SELECT id FROM ${Tables.departments} WHERE id = ?',
          <Object?>[deptId],
        );
        if (existingDept == null) {
          await tx.insert(Tables.departments, <String, Object?>{
            'id': deptId,
            'name': s.name('ar'),
            'name_i18n': DepartmentModel.encodeNames(s.names),
            'color_index': s.colorIndex,
            'preset_key': s.key,
            'is_active': 1,
          });
        }
        final ({String sql, List<Object?> args}) q = CatalogSql.services(
          departmentId: deptId,
          includeInactive: true,
        );
        final List<DbRow> rows = await tx.getAll(q.sql, q.args);
        final List<ServiceEntity> existing = rows.map(ServiceModel.fromRow).toList();
        for (final PresetService p in PresetMerge.newServices(s, existing)) {
          if (!wanted.contains(p.key)) {
            continue;
          }
          final String svcId = DeterministicId.of(identity.orgId, 'svc:${p.key}');
          final DbRow? anyRow = await tx.getOptional(
            'SELECT id FROM ${Tables.catalogItems} WHERE id = ?',
            <Object?>[svcId],
          );
          if (anyRow != null) {
            continue;
          }
          final String searchable = <String>[...p.names.values].join(' ');
          await tx.insert(Tables.catalogItems, <String, Object?>{
            'id': svcId,
            'department_id': deptId,
            'kind': 'service',
            'service_type': p.serviceType,
            'name': p.name('ar'),
            'name_i18n': jsonEncode(p.names),
            'duration_min': p.durationMin,
            'preset_key': p.key,
            'search_text': SearchNormalizer.normalize(searchable),
            'is_active': 1,
          });
          added.add(p.key);
        }
        firstDepartment ??= deptId;
      }
      if (added.isNotEmpty) {
        await tx.insert(Tables.auditLog, <String, Object?>{
          'actor_member_id': identity.memberId,
          'entity': 'departments',
          'entity_id': firstDepartment,
          'action': 'department_changed',
          'diff': jsonEncode(<String, Object?>{'preset': added}),
          'at': clock.now().toUtc().toIso8601String(),
        });
      }
    });
  }
}
