import 'dart:convert';

import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/branches_cols.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/devices_cols.dart';
import 'package:synapse/core/db/cols/doctors_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/features/setup/domain/branch_entities.dart';

/// The branches as this PC holds them (downloaded; written only by the server), with their PCs and
/// the doctors who work in each. Throws; the repository maps errors.
class LocalBranchDatasource {
  const LocalBranchDatasource({required this.db});

  final AppDatabase db;

  /// A doctor works in a branch when they are active and have a live period there in a schedule that
  /// has not ended.
  static final String _sql =
      '''
SELECT b.${CommonCols.id} AS id, b.${BranchesCols.name} AS name, b.${BranchesCols.code} AS code,
  b.${BranchesCols.isActive} AS is_active, b.${BranchesCols.address} AS address,
  b.${BranchesCols.phone} AS phone, b.${BranchesCols.codeLockedAt} AS locked_at,
  b.${BranchesCols.country} AS country,
  (SELECT json_group_array(json_object('id', d.${CommonCols.id}, 'code', d.${DevicesCols.code},
          'name', d.${DevicesCols.name}, 'seen', d.${DevicesCols.lastSeenAt}))
     FROM ${Tables.devices} d WHERE d.${DevicesCols.branchId} = b.${CommonCols.id}) AS pcs,
  (SELECT json_group_array(doc.${DoctorsCols.name})
     FROM ${Tables.doctors} doc
    WHERE doc.${DoctorsCols.isActive} = 1 AND doc.${CommonCols.deletedAt} IS NULL
      AND EXISTS (
        SELECT 1 FROM ${Tables.doctorPeriods} p
          JOIN ${Tables.doctorSchedules} s ON s.${CommonCols.id} = p.${DoctorPeriodsCols.scheduleId}
         WHERE p.${DoctorPeriodsCols.doctorId} = doc.${CommonCols.id}
           AND p.${DoctorPeriodsCols.branchId} = b.${CommonCols.id}
           AND p.${CommonCols.deletedAt} IS NULL AND s.${CommonCols.deletedAt} IS NULL
           AND (s.${DoctorSchedulesCols.validTo} IS NULL
                OR s.${DoctorSchedulesCols.validTo} >= date('now')))) AS doctors
FROM ${Tables.branches} b
ORDER BY b.${BranchesCols.isActive} DESC, b.${BranchesCols.name} COLLATE NOCASE
''';

  Stream<List<BranchInfo>> watch() =>
      db.watch(_sql).map((List<DbRow> rows) => rows.map(_branch).toList(growable: false));

  static BranchInfo _branch(DbRow r) {
    final List<BranchDevice> pcs = _list(r['pcs']).whereType<Map<String, dynamic>>().map((
      Map<String, dynamic> m,
    ) {
      return BranchDevice(
        id: m['id'] as String? ?? '',
        code: m['code'] as String? ?? '',
        name: m['name'] as String? ?? '',
        lastSeenAt: _time(m['seen']),
      );
    }).toList()..sort((BranchDevice a, BranchDevice b) => _byCode(a.code, b.code));
    final List<String> doctors = _list(r['doctors']).whereType<String>().toList()..sort();
    return BranchInfo(
      id: r['id']! as String,
      name: (r['name'] as String?) ?? '',
      code: (r['code'] as String?) ?? '',
      isActive: r['is_active'] == 1,
      address: (r['address'] as String?) ?? '',
      phone: (r['phone'] as String?) ?? '',
      country: r['country'] as String?,
      codeLockedAt: _time(r['locked_at']),
      devices: pcs,
      doctorNames: doctors,
    );
  }

  /// PC letters in spreadsheet order: A … Z, then AA, AB, ….
  static int _byCode(String a, String b) =>
      a.length != b.length ? a.length.compareTo(b.length) : a.compareTo(b);

  static List<dynamic> _list(Object? raw) {
    if (raw is! String || raw.isEmpty) {
      return const <dynamic>[];
    }
    try {
      final Object? v = jsonDecode(raw);
      return v is List<dynamic> ? v : const <dynamic>[];
    } on FormatException {
      return const <dynamic>[];
    }
  }

  static DateTime? _time(Object? raw) =>
      raw is String && raw.isNotEmpty ? DateTime.tryParse(raw)?.toUtc() : null;
}
