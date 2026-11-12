import 'dart:convert';

import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/utils/region_defaults.dart';
import 'package:synapse/features/doctors/domain/entities/clinic_calendar_entity.dart';

abstract class ClinicCalendarModel {
  static ClinicCalendarEntity fromRow(DbRow r) {
    final String? raw = r['settings'] as String?;
    Map<String, dynamic> settings = const <String, dynamic>{};
    if (raw != null && raw.isNotEmpty) {
      final Object? decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        settings = decoded;
      }
    }
    final String? tz = r['timezone'] as String?;
    return ClinicCalendarEntity(
      timezone: (tz == null || tz.isEmpty) ? ClinicCalendarEntity.defaultTimezone : tz,
      weekStart: RegionDefaults.weekStartFor(settings),
    );
  }
}
