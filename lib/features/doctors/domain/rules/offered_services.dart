import 'package:synapse/features/catalog/domain/entities/service_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_service_rule_entity.dart';

/// The services a doctor offers (specs/003 T083): the active services of the doctor's specialty when the
/// doctor offers all of it, minus the excluded ones, plus the included ones (from any specialty). An
/// inactive service is never offered. Sorted by name.
abstract class OfferedServices {
  static List<ServiceEntity> resolve({
    required DoctorEntity doctor,
    required List<ServiceEntity> allServices,
    required List<DoctorServiceRuleEntity> rules,
  }) {
    final Set<String> excluded = <String>{
      for (final DoctorServiceRuleEntity r in rules)
        if (r.doctorId == doctor.id && r.rule == OfferRule.exclude) r.itemId,
    };
    final Set<String> included = <String>{
      for (final DoctorServiceRuleEntity r in rules)
        if (r.doctorId == doctor.id && r.rule == OfferRule.include) r.itemId,
    };
    final Map<String, ServiceEntity> out = <String, ServiceEntity>{};
    for (final ServiceEntity s in allServices) {
      if (!s.isActive) {
        continue;
      }
      final bool fromSpecialty =
          doctor.offersAllOfSpecialty && s.departmentId == doctor.departmentId;
      final bool extra = included.contains(s.id);
      if ((fromSpecialty && !excluded.contains(s.id)) || extra) {
        out[s.id] = s;
      }
    }
    final List<ServiceEntity> list = out.values.toList()
      ..sort((ServiceEntity a, ServiceEntity b) => a.name.compareTo(b.name));
    return list;
  }
}
