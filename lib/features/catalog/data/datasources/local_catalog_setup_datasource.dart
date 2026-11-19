import 'dart:convert';

import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/utils/search_normalizer.dart';
import 'package:synapse/features/catalog/data/datasources/preset_rows.dart';
import 'package:synapse/features/catalog/data/models/department_model.dart';
import 'package:synapse/features/catalog/domain/entities/preset.dart';
import 'package:synapse/features/catalog/domain/entities/preset_plan.dart';
import 'package:synapse/features/catalog/domain/entities/specialty_change.dart';
import 'package:synapse/features/catalog/domain/rules/preset_merge.dart';

/// The catalog writes of the setup guide (specs/012 T036): tick and untick a specialty, rename,
/// turn on or off and add items. Every write is a local row (uploaded through `merge_row`), so it
/// works offline; the plan itself is [PresetMerge], pure Dart.
class LocalCatalogSetupDatasource {
  const LocalCatalogSetupDatasource({
    required this.db,
    required this.identity,
    required this.clock,
  });

  final AppDatabase db;
  final CurrentIdentity identity;
  final ClockService clock;

  static const String _departmentsSql =
      'SELECT d.id AS id, d.name AS name, d.name_i18n AS name_i18n, d.preset_key AS preset_key, '
      'd.is_active AS is_active, (SELECT COUNT(*) FROM ${Tables.doctors} doc '
      'WHERE doc.department_id = d.id AND doc.is_active = 1 AND doc.deleted_at IS NULL) AS doctors '
      'FROM ${Tables.departments} d WHERE d.deleted_at IS NULL ORDER BY d.is_active DESC, d.name';

  static const String _itemsSql =
      'SELECT id, kind, department_id, name, name_i18n, preset_key, is_active '
      'FROM ${Tables.catalogItems} '
      "WHERE kind IN ('service', 'diagnosis') AND deleted_at IS NULL ORDER BY name";

  /// How often each item of one department was used: bookings, visit items and invoice lines.
  /// The largest of the three is the number of visits shown in the message.
  static const String _usesSql =
      'SELECT ci.id AS id, '
      '(SELECT COUNT(*) FROM ${Tables.appointments} a WHERE a.item_id = ci.id AND a.deleted_at IS NULL) AS booked, '
      '(SELECT COUNT(*) FROM ${Tables.visitItems} v WHERE v.item_id = ci.id AND v.deleted_at IS NULL) AS visited, '
      '(SELECT COUNT(*) FROM ${Tables.invoiceLines} l WHERE l.item_id = ci.id) AS billed '
      'FROM ${Tables.catalogItems} ci WHERE ci.department_id = ? AND ci.deleted_at IS NULL';

  /// Departments and items in one query, so the stream follows a change to either (and to doctors).
  static const String _setupSql =
      "SELECT 'd' AS t, d.id AS id, NULL AS kind, NULL AS department_id, d.name AS name, "
      'd.name_i18n AS name_i18n, d.preset_key AS preset_key, d.is_active AS is_active, '
      '(SELECT COUNT(*) FROM ${Tables.doctors} doc WHERE doc.department_id = d.id '
      'AND doc.is_active = 1 AND doc.deleted_at IS NULL) AS doctors '
      'FROM ${Tables.departments} d WHERE d.deleted_at IS NULL '
      "UNION ALL SELECT 'i' AS t, ci.id, ci.kind, ci.department_id, ci.name, ci.name_i18n, "
      'ci.preset_key, ci.is_active, 0 FROM ${Tables.catalogItems} ci '
      "WHERE ci.kind IN ('service', 'diagnosis') AND ci.deleted_at IS NULL "
      'ORDER BY t, is_active DESC, name';

  Stream<PresetExisting> watchSetup() {
    return db.watch(_setupSql).map((List<DbRow> rows) {
      return PresetExisting(
        departments: <ExistingDepartment>[
          for (final DbRow r in rows)
            if (r['t'] == 'd') _department(r),
        ],
        items: <ExistingItem>[
          for (final DbRow r in rows)
            if (r['t'] == 'i') ?_item(r),
        ],
      );
    });
  }

  Future<SpecialtyChange> tickSpecialty({
    required PresetCatalog preset,
    required String specialtyKey,
  }) {
    return db.writeTransaction((DbTransaction tx) async {
      final PresetExisting existing = await _existing(tx);
      final PresetPlan plan = PresetMerge.plan(
        preset,
        existing,
        selection: PresetSelection(tick: <String>{specialtyKey}),
      );
      final PresetSpecialty? spec = preset.specialty(specialtyKey);
      if (spec == null || plan.isEmpty) {
        return const SpecialtyChange();
      }
      final String deptId =
          PresetMerge.departmentFor(spec, existing.departments)?.id ??
          PresetRows.departmentId(identity.orgId, spec.key);
      for (final PresetSpecialty s in plan.departmentsToAdd) {
        await PresetRows.addDepartment(tx, deptId, s);
      }
      for (final String id in plan.departmentsToTurnOn) {
        await tx.update(Tables.departments, id, <String, Object?>{'is_active': 1});
      }
      int services = 0;
      for (final PlannedItem<PresetService> p in plan.servicesToAdd) {
        if (await PresetRows.addService(tx, identity.orgId, deptId, p.item)) {
          services++;
        }
      }
      int diagnoses = 0;
      for (final PlannedItem<PresetDiagnosis> p in plan.diagnosesToAdd) {
        if (await PresetRows.addDiagnosis(tx, identity.orgId, deptId, p.item)) {
          diagnoses++;
        }
      }
      for (final ExistingItem i in plan.toTurnOn) {
        await tx.update(Tables.catalogItems, i.id, <String, Object?>{'is_active': 1});
      }
      await _audit(tx, 'departments', 'department_changed', deptId, <String, Object?>{
        'preset': spec.key,
        'services': services,
        'diagnoses': diagnoses,
        'turned_on': plan.toTurnOn.length,
      });
      return SpecialtyChange(
        servicesAdded: services,
        diagnosesAdded: diagnoses,
        turnedOn: plan.toTurnOn.length,
      );
    });
  }

  Future<SpecialtyChange> untickSpecialty({
    required PresetCatalog preset,
    required String departmentId,
  }) {
    return db.writeTransaction((DbTransaction tx) async {
      final PresetExisting existing = await _existing(tx, usesOf: departmentId);
      final PresetPlan plan = PresetMerge.plan(
        preset,
        existing,
        selection: PresetSelection(untick: <String>{departmentId}),
      );
      if (plan.isEmpty && plan.departmentsKept.isEmpty) {
        return const SpecialtyChange();
      }
      for (final ExistingItem i in <ExistingItem>[...plan.toTurnOff, ...plan.usedKept]) {
        await tx.update(Tables.catalogItems, i.id, <String, Object?>{'is_active': 0});
      }
      for (final String id in plan.departmentsToTurnOff) {
        await tx.update(Tables.departments, id, <String, Object?>{'is_active': 0});
      }
      await _audit(tx, 'departments', 'department_changed', departmentId, <String, Object?>{
        'unticked': true,
        'turned_off': plan.toTurnOff.length,
        'used_kept': plan.usedKept.length,
        'is_active': plan.departmentsToTurnOff.isEmpty,
      });
      return SpecialtyChange(
        turnedOff: plan.toTurnOff.length,
        usedKept: plan.usedKept,
        keptForDoctors: plan.departmentsKept.isEmpty ? null : plan.departmentsKept.first,
      );
    });
  }

  /// Ticks a department the clinic named itself again: it and its items work again.
  Future<SpecialtyChange> turnOnDepartment(String departmentId) {
    return db.writeTransaction((DbTransaction tx) async {
      final List<DbRow> off = await tx.getAll(
        'SELECT id FROM ${Tables.catalogItems} WHERE department_id = ? AND is_active = 0 AND deleted_at IS NULL',
        <Object?>[departmentId],
      );
      await tx.update(Tables.departments, departmentId, <String, Object?>{'is_active': 1});
      for (final DbRow r in off) {
        await tx.update(Tables.catalogItems, r['id']! as String, <String, Object?>{'is_active': 1});
      }
      await _audit(tx, 'departments', 'department_changed', departmentId, <String, Object?>{
        'is_active': true,
        'turned_on': off.length,
      });
      return SpecialtyChange(turnedOn: off.length);
    });
  }

  /// Renames the item in [languageCode]; the stored fallback name follows the Arabic one.
  Future<void> renameItem({
    required String id,
    required String languageCode,
    required String name,
  }) {
    return db.writeTransaction((DbTransaction tx) async {
      final DbRow? row = await tx.getOptional(
        'SELECT name, name_i18n, code FROM ${Tables.catalogItems} WHERE id = ?',
        <Object?>[id],
      );
      if (row == null) {
        throw const NotFoundException();
      }
      final Map<String, String> names = DepartmentModel.decodeNames(row['name_i18n'] as String?)
        ..[languageCode] = name;
      final bool fallback = languageCode == 'ar' || !names.containsKey('ar');
      await tx.update(Tables.catalogItems, id, <String, Object?>{
        'name_i18n': jsonEncode(names),
        if (fallback) 'name': name,
        'search_text': SearchNormalizer.normalize(
          <String>[...names.values, (row['code'] as String?) ?? ''].join(' '),
        ),
      });
      await _audit(tx, 'catalog_items', 'item_changed', id, <String, Object?>{
        'changed': <String>['name_i18n', if (fallback) 'name'],
      });
    });
  }

  Future<void> setItemActive({required String id, required bool active}) {
    return db.writeTransaction((DbTransaction tx) async {
      final DbRow? row = await tx.getOptional(
        'SELECT is_active FROM ${Tables.catalogItems} WHERE id = ?',
        <Object?>[id],
      );
      if (row == null) {
        throw const NotFoundException();
      }
      await tx.update(Tables.catalogItems, id, <String, Object?>{'is_active': active ? 1 : 0});
      await _audit(tx, 'catalog_items', 'item_changed', id, <String, Object?>{'is_active': active});
    });
  }

  Future<String> addDiagnosis({
    required String departmentId,
    required String languageCode,
    required String name,
  }) {
    return db.writeTransaction((DbTransaction tx) async {
      final String id = await tx.insert(Tables.catalogItems, <String, Object?>{
        'department_id': departmentId,
        'kind': 'diagnosis',
        'name': name,
        'name_i18n': jsonEncode(<String, String>{languageCode: name}),
        'search_text': SearchNormalizer.normalize(name),
        'is_active': 1,
      });
      await _audit(tx, 'catalog_items', 'diagnosis_changed', id, <String, Object?>{'active': true});
      return id;
    });
  }

  /// Service id → its live branch and doctor prices.
  Stream<Map<String, int>> watchExceptionCounts() {
    return db
        .watch(
          'SELECT item_id, COUNT(*) AS n FROM ${Tables.itemPrices} '
          'WHERE deleted_at IS NULL GROUP BY item_id',
        )
        .map(
          (List<DbRow> rows) => <String, int>{
            for (final DbRow r in rows) r['item_id']! as String: (r['n'] as int?) ?? 0,
          },
        );
  }

  Future<PresetExisting> _existing(DbTransaction tx, {String? usesOf}) async {
    final List<DbRow> depts = await tx.getAll(_departmentsSql);
    final List<DbRow> items = await tx.getAll(_itemsSql);
    final Map<String, int> uses = <String, int>{};
    if (usesOf != null) {
      for (final DbRow r in await tx.getAll(_usesSql, <Object?>[usesOf])) {
        final List<int> n = <int>[
          (r['booked'] as int?) ?? 0,
          (r['visited'] as int?) ?? 0,
          (r['billed'] as int?) ?? 0,
        ];
        uses[r['id']! as String] = n.reduce((int a, int b) => a > b ? a : b);
      }
    }
    return PresetExisting(
      departments: depts.map(_department).toList(),
      items: <ExistingItem>[for (final DbRow r in items) ?_item(r, uses: uses[r['id']] ?? 0)],
    );
  }

  static ExistingDepartment _department(DbRow r) => ExistingDepartment(
    id: r['id']! as String,
    name: (r['name'] as String?) ?? '',
    nameI18n: DepartmentModel.decodeNames(r['name_i18n'] as String?),
    presetKey: r['preset_key'] as String?,
    isActive: r['is_active'] == 1,
    activeDoctors: (r['doctors'] as int?) ?? 0,
  );

  static ExistingItem? _item(DbRow r, {int uses = 0}) {
    final PresetItemKind? kind = PresetItemKind.fromValue(r['kind'] as String?);
    if (kind == null) {
      return null;
    }
    return ExistingItem(
      id: r['id']! as String,
      kind: kind,
      departmentId: r['department_id'] as String?,
      name: (r['name'] as String?) ?? '',
      nameI18n: DepartmentModel.decodeNames(r['name_i18n'] as String?),
      presetKey: r['preset_key'] as String?,
      isActive: r['is_active'] == 1,
      uses: uses,
    );
  }

  Future<void> _audit(
    DbTransaction tx,
    String entity,
    String action,
    String entityId,
    Map<String, Object?> diff,
  ) {
    return tx.insert(Tables.auditLog, <String, Object?>{
      'actor_member_id': identity.memberId,
      'entity': entity,
      'entity_id': entityId,
      'action': action,
      'diff': jsonEncode(diff),
      'at': clock.now().toUtc().toIso8601String(),
    });
  }
}
