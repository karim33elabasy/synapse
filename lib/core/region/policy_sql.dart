import 'dart:convert';

import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/booking_policy_cols.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/region/booking_policy.dart';
import 'package:synapse/core/region/policy_resolver.dart';

/// SQL and row reading for `booking_policy_settings` (slice 010).
abstract class PolicySql {
  static const String rows =
      'SELECT id, level, branch_id, department_id, doctor_id, key, value, deleted_at '
      'FROM ${Tables.bookingPolicySettings} WHERE deleted_at IS NULL';

  static const String doctorDepartment = 'SELECT department_id FROM ${Tables.doctors} WHERE id = ?';

  /// Reads one stored row; the value is the `v` inside `{"v": ..}`.
  static PolicyRow row(DbRow r) {
    Object? v;
    try {
      final Object? j = jsonDecode((r[BookingPolicySettingsCols.value] as String?) ?? 'null');
      v = j is Map ? j['v'] : null;
    } on Object {
      v = null;
    }
    return PolicyRow(
      id: r['id'] as String?,
      level: PolicyLevel.fromWire(r[BookingPolicySettingsCols.level]) ?? PolicyLevel.institution,
      key: PolicyKey.fromWire(r[BookingPolicySettingsCols.key]) ?? PolicyKey.policy,
      value: v,
      branchId: r[BookingPolicySettingsCols.branchId] as String?,
      departmentId: r[BookingPolicySettingsCols.departmentId] as String?,
      doctorId: r[BookingPolicySettingsCols.doctorId] as String?,
      deletedAt: DateTime.tryParse((r[CommonCols.deletedAt] as String?) ?? ''),
    );
  }
}
