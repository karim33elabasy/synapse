import 'dart:convert';

import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/device_settings_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/patients/data/datasources/patient_filter_sql.dart';
import 'package:synapse/features/patients/data/models/patient_model.dart';
import 'package:synapse/features/patients/domain/entities/patient_filter.dart';
import 'package:synapse/features/patients/domain/entities/patient_summary_entity.dart';
import 'package:synapse/features/tags/data/local_tags_datasource.dart';

abstract class MainPatientFilterDatasource {
  Stream<FilteredPatients> watchFiltered({
    required PatientFilter filter,
    required String query,
    required PatientSort sort,
    required int limit,
  });

  Future<PatientFilterOptions> loadOptions();

  Stream<List<SavedPatientView>> watchSavedViews();

  Future<void> saveViews(List<SavedPatientView> views);
}

/// The filtered patient list, the filter sheet's choices and this PC's saved views.
class LocalPatientFilterDatasource implements MainPatientFilterDatasource {
  const LocalPatientFilterDatasource({required this.db, required this.clock, required this.tags});

  final AppDatabase db;
  final ClockService clock;

  /// The clinic's tags, for the tag filter.
  final LocalTagsDatasource tags;

  /// `device_settings` key of the saved views (this PC only, never synced).
  static const String viewsKey = 'patients.saved_views';

  @override
  Stream<FilteredPatients> watchFiltered({
    required PatientFilter filter,
    required String query,
    required PatientSort sort,
    required int limit,
  }) {
    final DateTime now = clock.now().toLocal();
    final BuiltQuery q = PatientFilterSql.build(
      filter: filter,
      normalizedQuery: query,
      sort: sort,
      limit: limit,
      today: DateTime(now.year, now.month, now.day),
      now: now,
    );
    return db.watch(q.sql, parameters: q.params).map((List<DbRow> rows) {
      final Map<String, DateTime> last = <String, DateTime>{};
      final Map<String, int> owed = <String, int>{};
      final List<PatientSummaryEntity> list = <PatientSummaryEntity>[];
      for (final DbRow r in rows) {
        final PatientSummaryModel p = PatientSummaryModel.fromRow(r);
        list.add(p);
        final Object? at = r['last_visit_at'];
        if (at is String) {
          final DateTime? t = DateTime.tryParse('${at.replaceFirst(' ', 'T')}Z');
          if (t != null) {
            last[p.id] = t;
          }
        }
        final Object? o = r['owed'];
        if (o is num) {
          owed[p.id] = o.toInt();
        }
      }
      final Object? total = rows.isEmpty ? 0 : rows.first['total'];
      return FilteredPatients(
        patients: list,
        total: total is num ? total.toInt() : list.length,
        lastVisits: last,
        balances: owed,
      );
    });
  }

  static Map<String, String> _i18n(Object? v) {
    final String s = v as String? ?? '';
    if (s.isEmpty) {
      return const <String, String>{};
    }
    try {
      final Object? d = jsonDecode(s);
      if (d is Map) {
        return <String, String>{
          for (final MapEntry<dynamic, dynamic> e in d.entries)
            if (e.value is String) e.key.toString(): e.value as String,
        };
      }
    } on FormatException {
      // Bad text reads as no translations.
    }
    return const <String, String>{};
  }

  Future<List<FilterOption>> _options(String sql, {bool i18n = true, bool colour = false}) async {
    final List<DbRow> rows = await db.getAll(sql);
    return <FilterOption>[
      for (final DbRow r in rows)
        if (r['id'] is String && (r['name'] as String? ?? '').trim().isNotEmpty)
          FilterOption(
            id: r['id']! as String,
            name: (r['name']! as String).trim(),
            nameI18n: i18n ? _i18n(r['name_i18n']) : const <String, String>{},
            colorIndex: colour ? (r['color_index'] as num?)?.toInt() : null,
          ),
    ];
  }

  static const String _livePatients = 'deleted_at IS NULL AND merged_into_id IS NULL';

  @override
  Future<PatientFilterOptions> loadOptions() async {
    final List<DbRow> areas = await db.getAll(
      'SELECT TRIM(area) AS a FROM ${Tables.contacts} WHERE $_livePatients '
      "AND TRIM(COALESCE(area, '')) != '' GROUP BY TRIM(area) COLLATE NOCASE "
      'ORDER BY COUNT(*) DESC, a LIMIT 300',
    );
    final List<DbRow> sources = await db.getAll(
      'SELECT source AS s FROM ${Tables.contacts} WHERE $_livePatients '
      "AND COALESCE(source, '') != '' GROUP BY source ORDER BY COUNT(*) DESC",
    );
    final DbRow? org = await db.getOptional('SELECT currency FROM ${Tables.organizations} LIMIT 1');
    return PatientFilterOptions(
      areas: <String>[for (final DbRow r in areas) r['a']! as String],
      sources: <String>[for (final DbRow r in sources) r['s']! as String],
      branches: await _options(
        'SELECT id, name FROM ${Tables.branches} ORDER BY is_active DESC, name',
        i18n: false,
      ),
      tags: await tags.watchCatalogue(includeArchived: true).first,
      payers: await _options(
        'SELECT id, name, name_i18n FROM ${Tables.payers} '
        'WHERE deleted_at IS NULL ORDER BY is_active DESC, name',
      ),
      doctors: await _options(
        'SELECT id, name FROM ${Tables.doctors} WHERE deleted_at IS NULL '
        'ORDER BY is_active DESC, name',
        i18n: false,
      ),
      departments: await _options(
        'SELECT id, name, name_i18n FROM ${Tables.departments} WHERE deleted_at IS NULL '
        'ORDER BY is_active DESC, name',
      ),
      diagnoses: await _options(
        'SELECT id, name, name_i18n FROM ${Tables.catalogItems} '
        "WHERE kind = 'diagnosis' AND deleted_at IS NULL ORDER BY is_active DESC, name",
      ),
      currency: (org?['currency'] as String?) ?? 'EGP',
    );
  }

  static List<SavedPatientView> _decodeViews(String? text) {
    if (text == null || text.isEmpty) {
      return const <SavedPatientView>[];
    }
    try {
      final Object? d = jsonDecode(text);
      if (d is List) {
        return <SavedPatientView>[
          for (final Object? e in d)
            if (SavedPatientView.fromJson(e) case final SavedPatientView v) v,
        ];
      }
    } on FormatException {
      // A broken value reads as no saved views; the next save replaces it.
    }
    return const <SavedPatientView>[];
  }

  @override
  Stream<List<SavedPatientView>> watchSavedViews() {
    return db
        .watch(
          'SELECT ${DeviceSettingsCols.value} FROM ${Tables.deviceSettings} '
          'WHERE ${CommonCols.id} = ?',
          parameters: <Object?>[viewsKey],
        )
        .map(
          (List<DbRow> rows) =>
              _decodeViews(rows.isEmpty ? null : rows.first[DeviceSettingsCols.value] as String?),
        );
  }

  @override
  Future<void> saveViews(List<SavedPatientView> views) {
    final String value = jsonEncode(<Object?>[for (final SavedPatientView v in views) v.toJson()]);
    return db.writeTransaction((DbTransaction tx) async {
      await tx.executeLocal(
        'DELETE FROM ${Tables.deviceSettings} WHERE ${CommonCols.id} = ?',
        <Object?>[viewsKey],
      );
      await tx.executeLocal(
        'INSERT INTO ${Tables.deviceSettings} (${CommonCols.id}, ${DeviceSettingsCols.value}) '
        'VALUES (?, ?)',
        <Object?>[viewsKey, value],
      );
    });
  }
}
