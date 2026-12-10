import 'dart:convert';

import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/catalog_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/deterministic_id.dart';
import 'package:synapse/core/utils/search_normalizer.dart';
import 'package:synapse/features/catalog/data/datasources/catalog_sql.dart';
import 'package:synapse/features/catalog/data/models/department_model.dart';
import 'package:synapse/features/catalog/data/models/price_change_model.dart';
import 'package:synapse/features/catalog/data/models/service_model.dart';
import 'package:synapse/features/catalog/domain/entities/department_entity.dart';
import 'package:synapse/features/catalog/domain/entities/item_price_overrides_entity.dart';
import 'package:synapse/features/catalog/domain/entities/preset.dart';
import 'package:synapse/features/catalog/domain/entities/price_change_entity.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';
import 'package:synapse/features/catalog/domain/params/manage_params.dart';
import 'package:synapse/features/catalog/domain/rules/bulk_plan.dart';
import 'package:synapse/features/catalog/domain/rules/preset_merge.dart';
import 'package:uuid/uuid.dart';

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
        final DbRow? existingDept = await _presetDepartment(tx, s);
        final String deptId =
            (existingDept?['id'] as String?) ?? DeterministicId.of(identity.orgId, 'dept:${s.key}');
        if (existingDept == null) {
          await tx.insert(Tables.departments, <String, Object?>{
            'id': deptId,
            'name': s.name('ar'),
            'name_i18n': DepartmentModel.encodeNames(s.names),
            // The server allows the eight colours 0-7.
            'color_index': s.colorIndex % 8,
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
        bool addedHere = false;
        for (final PresetService p in PresetMerge.newServices(s, existing, deptId)) {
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
          addedHere = true;
        }
        if (addedHere) {
          firstDepartment ??= deptId;
          // Services were added on purpose: a turned-off specialty they went into works again.
          if (existingDept != null && existingDept['is_active'] != 1) {
            await tx.update(Tables.departments, deptId, <String, Object?>{'is_active': 1});
          }
        }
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

  /// The clinic's department a preset specialty maps to: the one made from the preset (its id is
  /// derived from the key), or else one the clinic made by hand with the same name in either
  /// language (however the hamza or ya was typed). Null when there is none.
  Future<DbRow?> _presetDepartment(DbTransaction tx, PresetSpecialty s) async {
    final DbRow? byId = await tx.getOptional(
      'SELECT id, is_active FROM ${Tables.departments} WHERE id = ?',
      <Object?>[DeterministicId.of(identity.orgId, 'dept:${s.key}')],
    );
    if (byId != null) {
      return byId;
    }
    final Set<String> wanted = <String>{
      for (final String n in s.names.values) SearchNormalizer.normalize(n),
    }..remove('');
    final List<DbRow> rows = await tx.getAll(
      'SELECT id, name, name_i18n, is_active FROM ${Tables.departments} WHERE deleted_at IS NULL ORDER BY is_active DESC, name',
    );
    for (final DbRow r in rows) {
      final Iterable<String> names = <String>[
        (r['name'] as String?) ?? '',
        ...DepartmentModel.decodeNames(r['name_i18n'] as String?).values,
      ].map(SearchNormalizer.normalize);
      if (names.any(wanted.contains)) {
        return r;
      }
    }
    return null;
  }

  static const String _currencySql =
      "COALESCE((SELECT currency FROM organizations LIMIT 1), 'EGP')";

  Stream<CurrencyCode> watchClinicCurrency() {
    return db
        .watch('SELECT $_currencySql AS currency')
        .map((List<DbRow> rows) => CurrencyCode.of((rows.first['currency'] as String?) ?? 'EGP'))
        .distinct();
  }

  /// Sets the clinic's price of one service ([newMinor] null removes it) and records the change.
  Future<void> setClinicPrice({required String itemId, required int? newMinor, String? note}) {
    return db.writeTransaction((DbTransaction tx) async {
      final DbRow? row = await tx.getOptional(
        'SELECT default_price_minor FROM ${Tables.catalogItems} WHERE id = ?',
        <Object?>[itemId],
      );
      if (row == null) {
        throw const NotFoundException();
      }
      final DbRow currencyRow = (await tx.getOptional('SELECT $_currencySql AS currency'))!;
      await _changePrice(
        tx,
        itemId: itemId,
        oldMinor: row['default_price_minor'] as int?,
        newMinor: newMinor,
        currency: currencyRow['currency'] as String,
        scope: 'clinic',
        bulkId: null,
        note: note,
      );
    });
  }

  /// Sets one doctor's own price of a service (null removes it) and records the change (`scope` doctor).
  Future<void> setDoctorPrice({
    required String itemId,
    required String doctorId,
    required int? newMinor,
  }) {
    return _setOverride(
      itemId: itemId,
      ownerColumn: 'doctor_id',
      ownerId: doctorId,
      scope: 'doctor',
      derivedKey: 'doctor:$itemId:$doctorId',
      newMinor: newMinor,
    );
  }

  /// Sets a branch's own price of a service (null removes it) and records the change (`scope` branch).
  Future<void> setBranchPrice({
    required String itemId,
    required String branchId,
    required int? newMinor,
  }) {
    return _setOverride(
      itemId: itemId,
      ownerColumn: 'branch_id',
      ownerId: branchId,
      scope: 'branch',
      derivedKey: 'branch:$itemId:$branchId',
      newMinor: newMinor,
    );
  }

  /// One override row per (service, owner): the id is derived, so setting it again changes the same row.
  Future<void> _setOverride({
    required String itemId,
    required String ownerColumn,
    required String ownerId,
    required String scope,
    required String derivedKey,
    required int? newMinor,
  }) {
    final String id = DeterministicId.of(identity.orgId, derivedKey);
    return db.writeTransaction((DbTransaction tx) async {
      final DbRow? row = await tx.getOptional(
        'SELECT price_minor, deleted_at FROM ${Tables.itemPrices} WHERE id = ?',
        <Object?>[id],
      );
      final int? oldMinor = (row == null || row['deleted_at'] != null)
          ? null
          : row['price_minor'] as int?;
      if (oldMinor == newMinor) {
        return;
      }
      final String now = clock.now().toUtc().toIso8601String();
      if (newMinor == null) {
        await tx.update(Tables.itemPrices, id, <String, Object?>{'deleted_at': now});
      } else if (row == null) {
        await tx.insert(Tables.itemPrices, <String, Object?>{
          'id': id,
          'item_id': itemId,
          ownerColumn: ownerId,
          'price_minor': newMinor,
        });
      } else {
        await tx.update(Tables.itemPrices, id, <String, Object?>{
          'price_minor': newMinor,
          'deleted_at': null,
        });
      }
      final DbRow currencyRow = (await tx.getOptional('SELECT $_currencySql AS currency'))!;
      await tx.insert(Tables.priceChanges, <String, Object?>{
        'item_id': itemId,
        'scope': scope,
        ownerColumn: ownerId,
        'old_minor': oldMinor,
        'new_minor': newMinor,
        'currency': currencyRow['currency'] as String,
        'note': null,
        'changed_at': now,
      });
    });
  }

  /// The overrides of one service: branch prices and doctor prices, live (specs/003 T112).
  Stream<ItemPriceOverrides> watchItemPrices(String itemId) {
    return db
        .watch(
          'SELECT branch_id, doctor_id, price_minor FROM ${Tables.itemPrices} WHERE item_id = ? AND deleted_at IS NULL',
          parameters: <Object?>[itemId],
        )
        .map((List<DbRow> rows) {
          final Map<String, int> branch = <String, int>{};
          final Map<String, int> doctor = <String, int>{};
          for (final DbRow r in rows) {
            final int minor = r['price_minor']! as int;
            if (r['branch_id'] != null) {
              branch[r['branch_id']! as String] = minor;
            }
            if (r['doctor_id'] != null) {
              doctor[r['doctor_id']! as String] = minor;
            }
          }
          return ItemPriceOverrides(branchMinor: branch, doctorMinor: doctor);
        });
  }

  /// Applies the rows of a bulk change in one transaction, each with its history row and one bulk id.
  Future<void> applyBulkChange({required List<BulkRow> rows, required String note}) {
    final String bulkId = const Uuid().v4();
    return db.writeTransaction((DbTransaction tx) async {
      final DbRow currencyRow = (await tx.getOptional('SELECT $_currencySql AS currency'))!;
      final String currency = currencyRow['currency'] as String;
      final String? cleanNote = note.trim().isEmpty ? null : note.trim();
      final List<BulkRow> applied = rows.where((BulkRow r) => r.applies).toList();
      final Map<String, DbRow> prices = <String, DbRow>{
        for (final BulkRow r in applied)
          r.service.id: <String, Object?>{'default_price_minor': r.newPrice!.minor},
      };
      // One prepared statement per table, run for all rows in one call (not a round trip per row).
      await tx.updateMany(Tables.catalogItems, prices);
      final String changedAt = clock.now().toUtc().toIso8601String();
      await tx.insertMany(Tables.priceChanges, <DbRow>[
        for (final BulkRow r in applied)
          <String, Object?>{
            'item_id': r.service.id,
            'scope': 'clinic',
            'old_minor': r.oldPrice?.minor,
            'new_minor': r.newPrice!.minor,
            'currency': currency,
            'bulk_id': bulkId,
            'note': cleanNote,
            'changed_at': changedAt,
          },
      ]);
    });
  }

  Future<void> _changePrice(
    DbTransaction tx, {
    required String itemId,
    required int? oldMinor,
    required int? newMinor,
    required String currency,
    required String scope,
    required String? bulkId,
    required String? note,
  }) async {
    await tx.update(Tables.catalogItems, itemId, <String, Object?>{
      'default_price_minor': newMinor,
    });
    await tx.insert(Tables.priceChanges, <String, Object?>{
      'item_id': itemId,
      'scope': scope,
      'old_minor': oldMinor,
      'new_minor': newMinor,
      'currency': currency,
      'bulk_id': bulkId,
      'note': (note == null || note.trim().isEmpty) ? null : note.trim(),
      'changed_at': clock.now().toUtc().toIso8601String(),
    });
  }

  /// The price history of one service, newest first. Named members come from the synced copy.
  Stream<List<PriceChangeEntity>> watchPriceHistory(String itemId) {
    return db
        .watch(PriceChangeModel.historySql, parameters: <Object?>[itemId])
        .map((List<DbRow> rows) => rows.map(PriceChangeModel.fromRow).toList());
  }

  /// Writes an `audit_log` row (insert-only: queued for upload, not readable on the PC).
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

  static String? _code(String? raw) {
    final String t = (raw ?? '').trim().toUpperCase();
    return t.isEmpty ? null : t;
  }

  /// Creates a service, or changes its name, type, minutes, code or specialty. Returns its id, or the
  /// [NameExistsWarning] when another service of the specialty has the same name and it is not confirmed.
  Future<Object> saveService({required SaveServiceParams params}) {
    final String? id = params.id;
    return db.writeTransaction((DbTransaction tx) async {
      final String wanted = SearchNormalizer.normalize(params.name);
      final List<DbRow> same = await tx.getAll(
        'SELECT id, name, name_i18n FROM ${Tables.catalogItems} WHERE department_id = ? AND kind = ? AND deleted_at IS NULL',
        <Object?>[params.departmentId, 'service'],
      );
      final bool taken = same.any((DbRow r) {
        if (r['id'] == id) {
          return false;
        }
        final Set<String> names = <String>{
          SearchNormalizer.normalize((r['name'] as String?) ?? ''),
          for (final String v in DepartmentModel.decodeNames(r['name_i18n'] as String?).values)
            SearchNormalizer.normalize(v),
        };
        return names.contains(wanted);
      });
      if (taken && !params.confirmedDuplicate) {
        return const NameExistsWarning();
      }

      final String searchable = SearchNormalizer.normalize(
        <String>[params.name, ...params.nameI18n.values, _code(params.code) ?? ''].join(' '),
      );
      final Map<String, Object?> values = <String, Object?>{
        'department_id': params.departmentId,
        'service_type': params.serviceType.value,
        'name': params.name.trim(),
        'name_i18n': jsonEncode(params.nameI18n),
        'code': _code(params.code),
        'duration_min': params.durationMin,
        CatalogItemsCols.slots: params.slots,
        'search_text': searchable,
        if (params.costKind != null) CatalogItemsCols.costKind: params.costKind,
        if (params.costKind != null)
          CatalogItemsCols.costValue: params.costKind == 'none' ? 0 : params.costValue,
        if (params.shownOnline != null) CatalogItemsCols.shownOnline: params.shownOnline! ? 1 : 0,
      };

      if (id == null) {
        final String newId = await tx.insert(Tables.catalogItems, <String, Object?>{
          ...values,
          'kind': 'service',
          'is_active': 1,
        });
        final int? price = params.price?.minor;
        if (price != null) {
          // The first price is history too (FR-020): it goes in through the same path as a change.
          final DbRow currencyRow = (await tx.getOptional('SELECT $_currencySql AS currency'))!;
          await _changePrice(
            tx,
            itemId: newId,
            oldMinor: null,
            newMinor: price,
            currency: currencyRow['currency'] as String,
            scope: 'clinic',
            bulkId: null,
            note: null,
          );
        }
        await _audit(tx, 'catalog_items', 'item_changed', newId, <String, Object?>{
          'created': true,
        });
        return newId;
      }

      final DbRow? before = await tx.getOptional(
        'SELECT department_id, service_type, name, name_i18n, code, duration_min, slots, shown_online FROM ${Tables.catalogItems} WHERE id = ?',
        <Object?>[id],
      );
      if (before == null) {
        throw const NotFoundException();
      }
      final List<String> changed = <String>[
        for (final String k in <String>[
          'department_id',
          'service_type',
          'name',
          'name_i18n',
          'code',
          'duration_min',
          CatalogItemsCols.slots,
          CatalogItemsCols.shownOnline,
        ])
          if (values.containsKey(k) &&
              '${before[k] ?? (k == CatalogItemsCols.shownOnline ? 1 : null)}' != '${values[k]}')
            k,
      ];
      await tx.update(Tables.catalogItems, id, values);
      if (changed.isNotEmpty) {
        await _audit(tx, 'catalog_items', 'item_changed', id, <String, Object?>{
          'changed': changed,
        });
      }
      return id;
    });
  }

  Future<void> setServiceActive({required String id, required bool active}) {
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

  /// Two stored name maps are the same names, whatever order their keys were written in.
  static bool _sameNames(String? a, String? b) {
    final Map<String, String> x = DepartmentModel.decodeNames(a);
    final Map<String, String> y = DepartmentModel.decodeNames(b);
    return x.length == y.length &&
        x.entries.every((MapEntry<String, String> e) => y[e.key] == e.value);
  }

  Future<String> saveDepartment({required SaveDepartmentParams params}) {
    return db.writeTransaction((DbTransaction tx) async {
      final Map<String, Object?> values = <String, Object?>{
        'name': params.name.trim(),
        'name_i18n': jsonEncode(params.nameI18n),
        'color_index': params.colorIndex % 8,
      };
      if (params.id == null) {
        final String newId = await tx.insert(Tables.departments, <String, Object?>{
          ...values,
          'is_active': 1,
        });
        await _audit(tx, 'departments', 'department_changed', newId, <String, Object?>{
          'created': true,
        });
        return newId;
      }
      final DbRow? before = await tx.getOptional(
        'SELECT name, name_i18n, color_index FROM ${Tables.departments} WHERE id = ?',
        <Object?>[params.id],
      );
      if (before == null) {
        throw const NotFoundException();
      }
      final List<String> changed = <String>[
        for (final String k in values.keys)
          if (k == 'name_i18n'
              ? !_sameNames(before[k] as String?, values[k] as String?)
              : '${before[k]}' != '${values[k]}')
            k,
      ];
      if (changed.isEmpty) {
        return params.id!;
      }
      await tx.update(Tables.departments, params.id!, values);
      await _audit(tx, 'departments', 'department_changed', params.id!, <String, Object?>{
        'changed': changed,
      });
      return params.id!;
    });
  }

  /// Turns a specialty off. Returns the counts of doctors and services still working in it; nothing is
  /// changed when either is above zero.
  Future<({int doctors, int services})> setDepartmentActive({
    required String id,
    required bool active,
  }) {
    return db.writeTransaction((DbTransaction tx) async {
      if (!active) {
        final DbRow doctors = (await tx.getOptional(
          'SELECT COUNT(*) AS n FROM ${Tables.doctors} WHERE department_id = ? AND is_active = 1 AND deleted_at IS NULL',
          <Object?>[id],
        ))!;
        final DbRow services = (await tx.getOptional(
          'SELECT COUNT(*) AS n FROM ${Tables.catalogItems} WHERE department_id = ? AND kind = ? AND is_active = 1 AND deleted_at IS NULL',
          <Object?>[id, 'service'],
        ))!;
        final int d = (doctors['n'] as int?) ?? 0;
        final int sv = (services['n'] as int?) ?? 0;
        if (d > 0 || sv > 0) {
          return (doctors: d, services: sv);
        }
      }
      await tx.update(Tables.departments, id, <String, Object?>{'is_active': active ? 1 : 0});
      await _audit(tx, 'departments', 'department_changed', id, <String, Object?>{
        'is_active': active,
      });
      return (doctors: 0, services: 0);
    });
  }

  /// The specialty's own follow-up policy; null = like the clinic (specs/visit-flow §3.3).
  Future<void> setDepartmentFollowUp({required String id, Map<String, Object?>? policy}) {
    return db.writeTransaction((DbTransaction tx) async {
      await tx.update(Tables.departments, id, <String, Object?>{
        'follow_up': policy == null ? null : jsonEncode(policy),
      });
      await _audit(tx, 'departments', 'department_changed', id, <String, Object?>{
        'follow_up': policy,
      });
    });
  }
}
