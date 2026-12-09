import 'dart:convert';

import 'package:equatable/equatable.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/catalog_cols.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/tables.dart';

/// Where teeth make sense (specs/031 W-11): a dental clinic (the clinic kind chosen in setup), or a service that
/// belongs to a dentistry specialty. A dermatology or physiotherapy clinic never sees a tooth chart.
class DentalScope extends Equatable {
  const DentalScope({this.clinicIsDental = false, this.departmentIds = const <String>{}});

  /// The clinic kind is "dental".
  final bool clinicIsDental;

  /// The clinic's specialties built from the `dentistry` preset.
  final Set<String> departmentIds;

  /// Whether a service of [departmentId] is dental work.
  bool covers(String? departmentId) =>
      clinicIsDental || (departmentId != null && departmentIds.contains(departmentId));

  /// Whether teeth belong anywhere in this clinic (patient files, plans).
  bool get any => clinicIsDental || departmentIds.isNotEmpty;

  /// Reads the clinic's kind and its dentistry specialties from this PC.
  static Future<DentalScope> load(AppDatabase db) async {
    bool dental = false;
    final DbRow? org = await db.getOptional('SELECT settings FROM ${Tables.organizations} LIMIT 1');
    final Object? raw = org?['settings'];
    if (raw is String && raw.isNotEmpty) {
      try {
        final Object? json = jsonDecode(raw);
        final Object? setup = json is Map<String, dynamic> ? json['setup'] : null;
        dental = setup is Map<String, dynamic> && setup['kind'] == 'dental';
      } on FormatException {
        // unreadable settings: not dental
      }
    }
    final List<DbRow> rows = await db.getAll(
      'SELECT ${CommonCols.id} FROM ${Tables.departments} '
      "WHERE ${DepartmentsCols.presetKey} = 'dentistry' AND ${CommonCols.deletedAt} IS NULL",
    );
    return DentalScope(
      clinicIsDental: dental,
      departmentIds: <String>{for (final DbRow r in rows) r[CommonCols.id]! as String},
    );
  }

  @override
  List<Object?> get props => <Object?>[clinicIsDental, departmentIds];
}
