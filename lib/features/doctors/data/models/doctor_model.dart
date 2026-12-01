import 'dart:convert';

import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_service_rule_entity.dart';
import 'package:synapse/features/patients/domain/entities/patient_gender.dart';

/// A doctor row joined with its specialty. `branch_ids` is JSON text here; null means every branch.
abstract class DoctorModel {
  static DoctorEntity fromRow(DbRow r) => DoctorEntity(
    id: r['id']! as String,
    name: (r['name'] as String?) ?? '',
    title: r['title'] as String?,
    departmentId: r['department_id']! as String,
    phone: r['phone_e164'] as String?,
    notes: r['notes'] as String?,
    branchIds: decodeBranches(r['branch_ids'] as String?),
    offersAllOfSpecialty: ((r['offers_all_of_specialty'] as int?) ?? 1) == 1,
    isActive: ((r['is_active'] as int?) ?? 1) == 1,
    departmentName: r['department_name'] as String?,
    departmentColorIndex: (r['department_color'] as int?) ?? 0,
    searchText: (r['search_text'] as String?) ?? '',
    followUp: decodeFollowUp(r['follow_up'] as String?),
    gender: PatientGender.fromValue(r['gender'] as String?),
    spokenName: r['spoken_name'] as String?,
    shownOnline: ((r['shown_online'] as num?)?.toInt() ?? 1) == 1,
  );

  /// The follow-up rule JSON; null when empty or not an object.
  static Map<String, dynamic>? decodeFollowUp(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      return null;
    }
    try {
      final Object? decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } on FormatException {
      return null;
    }
  }

  static List<String>? decodeBranches(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      return null;
    }
    final Object? decoded = jsonDecode(raw);
    if (decoded is! List) {
      return null;
    }
    return decoded.map((Object? e) => e.toString()).toList();
  }

  /// Empty or null list is stored as null: the doctor works in every branch.
  static String? encodeBranches(List<String>? ids) =>
      (ids == null || ids.isEmpty) ? null : jsonEncode(ids);
}

abstract class DoctorServiceRuleModel {
  static DoctorServiceRuleEntity fromRow(DbRow r) => DoctorServiceRuleEntity(
    doctorId: r['doctor_id']! as String,
    itemId: r['item_id']! as String,
    rule: OfferRule.fromValue(r['rule'] as String?) ?? OfferRule.include,
  );
}
