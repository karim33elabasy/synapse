import 'dart:convert';

import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/booking_policy_cols.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/region/booking_policy.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/region/policy_resolver.dart';
import 'package:synapse/core/usecases/combine_latest.dart';

/// SQL and row reading for `booking_policy_settings` (slice 010).
abstract class PolicySql {
  static const String rows =
      'SELECT id, level, branch_id, department_id, doctor_id, key, value, deleted_at '
      'FROM ${Tables.bookingPolicySettings} WHERE deleted_at IS NULL';

  static const String doctorDepartment = 'SELECT department_id FROM ${Tables.doctors} WHERE id = ?';

  /// The clinic's settings (its old `booking.mode` is the institution fallback).
  static const String clinicSettings = 'SELECT settings FROM ${Tables.organizations} LIMIT 1';

  /// The policy the clinic's old `settings.booking.mode` stands for; null when it has none.
  static BookingPolicy? clinicPolicy(List<DbRow> rows) {
    if (rows.isEmpty) {
      return null;
    }
    try {
      final Object? j = jsonDecode((rows.first['settings'] as String?) ?? 'null');
      final Object? booking = j is Map ? j['booking'] : null;
      return booking is Map ? BookingMode.tryParse(booking['mode'])?.policy : null;
    } on FormatException {
      return null;
    }
  }

  /// The settings in force for [doctorId] at [branchId], live: the one place every screen gets the
  /// booking policy from (doctor > department > branch > institution > the clinic's old mode).
  static Stream<BookingSettings> watchResolved(
    AppDatabase db, {
    required String? branchId,
    required String doctorId,
  }) {
    return combineLatest3(
      db.watch(rows),
      db.watch(doctorDepartment, parameters: <Object?>[doctorId]),
      db.watch(clinicSettings),
      (List<DbRow> stored, List<DbRow> dep, List<DbRow> clinic) => const PolicyResolver().resolve(
        rows: stored.map(row).toList(),
        branchId: branchId,
        doctorId: doctorId,
        departmentId: dep.isEmpty ? null : dep.first['department_id'] as String?,
        clinicPolicy: clinicPolicy(clinic),
      ),
    );
  }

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
