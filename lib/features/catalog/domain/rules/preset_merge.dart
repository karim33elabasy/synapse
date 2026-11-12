import 'package:synapse/core/utils/search_normalizer.dart';
import 'package:synapse/features/catalog/domain/entities/preset.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';

/// Which services of a preset specialty are still to be added (specs/003 T050). A service is not
/// added twice: not when the same preset key is there already, and not when a service of the same
/// name (in either language, however the hamza or ya was typed) is in the department.
abstract class PresetMerge {
  /// [existing] are services of the clinic. A preset key counts wherever it is; a same-name match
  /// counts only inside [departmentId], the department the preset maps to (null: there is none yet,
  /// so no name can clash).
  static List<PresetService> newServices(
    PresetSpecialty specialty,
    List<ServiceEntity> existing,
    String? departmentId,
  ) {
    final Set<String> keys = <String>{
      for (final ServiceEntity e in existing)
        if (e.presetKey != null) e.presetKey!,
    };
    final Set<String> names = <String>{
      for (final ServiceEntity e in existing)
        if (departmentId != null && e.departmentId == departmentId) ...<String>[
          SearchNormalizer.normalize(e.name),
          for (final String v in e.nameI18n.values) SearchNormalizer.normalize(v),
        ],
    };
    return <PresetService>[
      for (final PresetService s in specialty.services)
        if (!keys.contains(s.key) &&
            !s.names.values.any((String n) => names.contains(SearchNormalizer.normalize(n))))
          s,
    ];
  }
}
