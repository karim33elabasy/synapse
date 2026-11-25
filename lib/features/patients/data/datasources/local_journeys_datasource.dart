import 'dart:convert';

import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/catalog_cols.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/growth_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/patients/data/datasources/contact_roots_sql.dart';
import 'package:synapse/features/patients/domain/entities/journey.dart';
import 'package:synapse/features/patients/domain/entities/patient_filter.dart';
import 'package:synapse/features/patients/domain/params/journey_params.dart';
import 'package:synapse/features/patients/domain/repo/journeys_repo.dart';

/// Journeys (`opportunities`) on this PC. Each change is one transaction; the connector sends it
/// through `merge_row` (`patients.edit`).
class LocalJourneysDatasource {
  const LocalJourneysDatasource({required this.db, required this.clock});

  final AppDatabase db;
  final ClockService clock;

  static const String _o = 'o';

  /// The person's journeys (a merged-away file's too), open ones first, newest first.
  static const String _list =
      'SELECT $_o.*, d.${DepartmentsCols.name} AS dep_name, d.${DepartmentsCols.nameI18n} AS dep_i18n, '
      'i.${CatalogItemsCols.name} AS item_name, i.${CatalogItemsCols.nameI18n} AS item_i18n '
      'FROM ${Tables.opportunities} $_o '
      'LEFT JOIN ${Tables.departments} d ON $_o.${OpportunitiesCols.subjectKind} = \'department\' '
      'AND d.${CommonCols.id} = $_o.${OpportunitiesCols.subjectId} '
      'LEFT JOIN ${Tables.catalogItems} i ON $_o.${OpportunitiesCols.subjectKind} = \'item\' '
      'AND i.${CommonCols.id} = $_o.${OpportunitiesCols.subjectId} '
      'WHERE $_o.${OpportunitiesCols.contactId} IN (${ContactRoot.ids}) '
      'AND $_o.${CommonCols.deletedAt} IS NULL '
      "ORDER BY $_o.${OpportunitiesCols.stage} IN ('lost', 'completed'), "
      'datetime($_o.${OpportunitiesCols.openedAt}) DESC, $_o.${CommonCols.id}';

  static Map<String, String> _i18n(Object? v) {
    if (v is! String || v.isEmpty) {
      return const <String, String>{};
    }
    try {
      final Object? d = jsonDecode(v);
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

  static DateTime _at(Object? v) =>
      DateTime.tryParse((v as String?) ?? '') ??
      DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);

  static JourneyEntity _journey(DbRow r) {
    final JourneySubjectKind kind = JourneySubjectKind.fromValue(r[OpportunitiesCols.subjectKind]);
    return JourneyEntity(
      id: r[CommonCols.id]! as String,
      contactId: (r[OpportunitiesCols.contactId] as String?) ?? '',
      subjectKind: kind,
      subjectId: r[OpportunitiesCols.subjectId] as String?,
      subjectText: r[OpportunitiesCols.subjectText] as String?,
      subjectName: switch (kind) {
        JourneySubjectKind.department => r['dep_name'] as String?,
        JourneySubjectKind.item => r['item_name'] as String?,
        JourneySubjectKind.free => null,
      },
      subjectNameI18n: _i18n(switch (kind) {
        JourneySubjectKind.department => r['dep_i18n'],
        JourneySubjectKind.item => r['item_i18n'],
        JourneySubjectKind.free => null,
      }),
      stage: JourneyStage.fromValue(r[OpportunitiesCols.stage]),
      lostReason: r[OpportunitiesCols.lostReason] as String?,
      lostReasonCode: JourneyLostReason.fromValue(r[OpportunitiesCols.lostReasonCode]),
      openedAt: _at(r[OpportunitiesCols.openedAt]),
      stageAt: _at(r[OpportunitiesCols.stageAt]),
    );
  }

  Stream<List<JourneyEntity>> watchJourneys(String contactId) => db
      .watch(_list, parameters: <Object?>[contactId])
      .map((List<DbRow> rows) => rows.map(_journey).toList(growable: false));

  Future<List<FilterOption>> _options(String sql) async => <FilterOption>[
    for (final DbRow r in await db.getAll(sql))
      if (r['id'] is String && (r['name'] as String? ?? '').trim().isNotEmpty)
        FilterOption(
          id: r['id']! as String,
          name: (r['name']! as String).trim(),
          nameI18n: _i18n(r['name_i18n']),
        ),
  ];

  /// The clinic's own specialties and services in use (nothing assumes dentistry).
  Future<JourneySubjects> subjects() async => JourneySubjects(
    departments: await _options(
      'SELECT id, name, name_i18n FROM ${Tables.departments} '
      'WHERE deleted_at IS NULL AND COALESCE(is_active, 1) = 1 ORDER BY name',
    ),
    items: await _options(
      'SELECT id, name, name_i18n FROM ${Tables.catalogItems} '
      "WHERE kind = 'service' AND deleted_at IS NULL AND COALESCE(is_active, 1) = 1 ORDER BY name",
    ),
  );

  Future<void> open(OpenJourneyParams p) {
    final String now = clock.now().toUtc().toIso8601String();
    return db.writeTransaction((DbTransaction tx) async {
      await tx.insert(Tables.opportunities, <String, Object?>{
        OpportunitiesCols.contactId: p.contactId,
        OpportunitiesCols.subjectKind: p.subjectKind.value,
        OpportunitiesCols.subjectId: p.subjectId,
        OpportunitiesCols.subjectText: p.subjectText,
        OpportunitiesCols.stage: JourneyStage.lead.value,
        OpportunitiesCols.openedAt: now,
        OpportunitiesCols.stageAt: now,
      });
    });
  }

  Future<void> setStage(JourneyStageParams p) {
    return db.writeTransaction((DbTransaction tx) async {
      final DbRow? row = await tx.getOptional(
        'SELECT ${OpportunitiesCols.stage} AS s, ${OpportunitiesCols.lostReason} AS r, '
        '${OpportunitiesCols.lostReasonCode} AS c '
        'FROM ${Tables.opportunities} WHERE ${CommonCols.id} = ? AND ${CommonCols.deletedAt} IS NULL',
        <Object?>[p.journeyId],
      );
      if (row == null) {
        throw const NotFoundException();
      }
      if (row['s'] == p.stage.value &&
          row['r'] == p.lostReason &&
          row['c'] == p.lostReasonCode?.value) {
        return;
      }
      // The reason code goes to the server's journey route with the stage (merge_row, patients.edit), offline.
      await tx.update(Tables.opportunities, p.journeyId, <String, Object?>{
        OpportunitiesCols.stage: p.stage.value,
        OpportunitiesCols.lostReason: p.lostReason,
        OpportunitiesCols.lostReasonCode: p.lostReasonCode?.value,
        OpportunitiesCols.stageAt: clock.now().toUtc().toIso8601String(),
      });
    });
  }
}
