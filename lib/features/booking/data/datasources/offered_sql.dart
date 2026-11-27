import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/features/booking/domain/rules/entry_service.dart';
import 'package:synapse/features/booking/domain/rules/follow_up_policy.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_service_rule_entity.dart';
import 'package:synapse/features/doctors/domain/rules/offered_services.dart';

/// A doctor's services read inside a write (the walk-in, arrival): the same `OfferedServices` and
/// `EntryService` rules the screens use, so the data layer never picks a service its own way.
abstract final class OfferedSql {
  /// The doctor's specialty and services (null doctor: unknown id).
  static Future<({String? departmentId, List<ServiceEntity> offered})?> of(
    Future<List<DbRow>> Function(String sql, List<Object?> args) read,
    String doctorId,
  ) async {
    final List<DbRow> docs = await read(
      'SELECT id, name, department_id, offers_all_of_specialty, is_active FROM ${Tables.doctors} WHERE id = ?',
      <Object?>[doctorId],
    );
    if (docs.isEmpty) {
      return null;
    }
    final DbRow d = docs.first;
    final DoctorEntity doctor = DoctorEntity(
      id: doctorId,
      name: (d['name'] as String?) ?? '',
      departmentId: (d['department_id'] as String?) ?? '',
      offersAllOfSpecialty: ((d['offers_all_of_specialty'] as int?) ?? 1) == 1,
      isActive: ((d['is_active'] as int?) ?? 1) == 1,
    );
    final List<DoctorServiceRuleEntity> rules = <DoctorServiceRuleEntity>[
      for (final DbRow r in await read(
        'SELECT item_id, rule FROM ${Tables.doctorServices} WHERE doctor_id = ? AND deleted_at IS NULL',
        <Object?>[doctorId],
      ))
        if (OfferRule.fromValue(r['rule'] as String?) case final OfferRule rule)
          DoctorServiceRuleEntity(
            doctorId: doctorId,
            itemId: (r['item_id'] as String?) ?? '',
            rule: rule,
          ),
    ];
    final List<ServiceEntity> all = <ServiceEntity>[
      for (final DbRow r in await read(
        'SELECT id, department_id, service_type, name, duration_min, slots FROM ${Tables.catalogItems} '
        "WHERE kind = 'service' AND is_active = 1 AND deleted_at IS NULL ORDER BY created_at, id",
        const <Object?>[],
      ))
        ServiceEntity(
          id: r['id']! as String,
          departmentId: (r['department_id'] as String?) ?? '',
          serviceType: ServiceType.fromValue(r['service_type'] as String?),
          name: (r['name'] as String?) ?? '',
          nameI18n: const <String, String>{},
          durationMin: (r['duration_min'] as int?) ?? 0,
          slots: (r['slots'] as num?)?.toInt(),
          isActive: true,
        ),
    ];
    // OfferedServices sorts by name; the entry rule wants the oldest first among equals.
    final Set<String> offeredIds = <String>{
      for (final ServiceEntity s in OfferedServices.resolve(
        doctor: doctor,
        allServices: all,
        rules: rules,
      ))
        s.id,
    };
    return (
      departmentId: doctor.departmentId,
      offered: <ServiceEntity>[
        for (final ServiceEntity s in all)
          if (offeredIds.contains(s.id)) s,
      ],
    );
  }

  /// The service a visit of [doctorId] opens with (see [EntryService]).
  static Future<String?> entryServiceId(
    Future<List<DbRow>> Function(String sql, List<Object?> args) read,
    String doctorId, {
    required bool followUp,
    FollowUpFee? fee,
  }) async {
    final ({String? departmentId, List<ServiceEntity> offered})? o = await of(read, doctorId);
    if (o == null) {
      return null;
    }
    return EntryService.pick(
      offered: o.offered,
      departmentId: o.departmentId,
      followUp: followUp,
      fee: fee,
    )?.id;
  }
}
