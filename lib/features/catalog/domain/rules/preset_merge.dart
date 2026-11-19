import 'package:synapse/core/utils/search_normalizer.dart';
import 'package:synapse/features/catalog/domain/entities/preset.dart';
import 'package:synapse/features/catalog/domain/entities/preset_plan.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';

/// What a preset adds and what an untick turns off (specs/003 T050, specs/012 T036).
///
/// An item is never added twice: not when the same preset key is anywhere in the clinic, and not
/// when an item of the same kind and the same name (in either language, however the hamza or ya
/// was typed) is in the department. Unticking never deletes: unused items are turned off, used
/// items are kept and turned off, and the department is turned off only without a working doctor.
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
        if (!keys.contains(s.key) && !_clashes(s.names, names)) s,
    ];
  }

  /// The department a preset specialty maps to: the one made from it (same preset key), else one
  /// the clinic made by hand with the same name in either language. Null when there is none.
  static ExistingDepartment? departmentFor(
    PresetSpecialty specialty,
    List<ExistingDepartment> departments,
  ) {
    for (final ExistingDepartment d in departments) {
      if (d.presetKey == specialty.key) {
        return d;
      }
    }
    final Set<String> wanted = <String>{
      for (final String n in specialty.names.values) SearchNormalizer.normalize(n),
    }..remove('');
    final List<ExistingDepartment> sorted = List<ExistingDepartment>.of(departments)
      ..sort(
        (ExistingDepartment a, ExistingDepartment b) =>
            a.isActive == b.isActive ? 0 : (a.isActive ? -1 : 1),
      );
    for (final ExistingDepartment d in sorted) {
      if (d.presetKey == null && _namesOf(d.name, d.nameI18n).any(wanted.contains)) {
        return d;
      }
    }
    return null;
  }

  /// The plan for [selection] against what the clinic has. A specialty both ticked and unticked is
  /// only ticked; "Other" (typed name) brings nothing here.
  static PresetPlan plan(
    PresetCatalog preset,
    PresetExisting existing, {
    required PresetSelection selection,
  }) {
    final List<PresetSpecialty> deptsToAdd = <PresetSpecialty>[];
    final List<String> deptsOn = <String>[];
    final List<PlannedItem<PresetService>> services = <PlannedItem<PresetService>>[];
    final List<PlannedItem<PresetDiagnosis>> diagnoses = <PlannedItem<PresetDiagnosis>>[];
    final List<ExistingItem> itemsOn = <ExistingItem>[];
    final Map<String, ExistingItem> byKey = <String, ExistingItem>{
      for (final ExistingItem i in existing.items)
        if (i.presetKey != null) i.presetKey!: i,
    };
    final Set<String> tickedDepts = <String>{};

    for (final String key in selection.tick) {
      final PresetSpecialty? spec = preset.specialty(key);
      if (spec == null || spec.typedName) {
        continue;
      }
      final ExistingDepartment? dept = departmentFor(spec, existing.departments);
      if (dept == null) {
        deptsToAdd.add(spec);
      } else {
        tickedDepts.add(dept.id);
        if (!dept.isActive) {
          deptsOn.add(dept.id);
        }
      }
      final Set<String> serviceNames = _namesIn(existing, dept?.id, PresetItemKind.service);
      final Set<String> diagnosisNames = _namesIn(existing, dept?.id, PresetItemKind.diagnosis);
      final Set<String>? wantedServices = selection.services[key];
      for (final PresetService s in spec.services) {
        if (wantedServices != null && !wantedServices.contains(s.key)) {
          continue;
        }
        final ExistingItem? had = byKey[s.key];
        if (had != null) {
          if (!had.isActive && dept != null && had.departmentId == dept.id) {
            itemsOn.add(had);
          }
        } else if (!_clashes(s.names, serviceNames)) {
          services.add(PlannedItem<PresetService>(key, s));
        }
      }
      final Set<String>? wantedDiagnoses = selection.diagnoses[key];
      for (final PresetDiagnosis d in spec.diagnoses) {
        if (wantedDiagnoses != null && !wantedDiagnoses.contains(d.key)) {
          continue;
        }
        final ExistingItem? had = byKey[d.key];
        if (had != null) {
          if (!had.isActive && dept != null && had.departmentId == dept.id) {
            itemsOn.add(had);
          }
        } else if (!_clashes(d.names, diagnosisNames)) {
          diagnoses.add(PlannedItem<PresetDiagnosis>(key, d));
        }
      }
    }

    final List<ExistingItem> off = <ExistingItem>[];
    final List<ExistingItem> kept = <ExistingItem>[];
    final List<String> deptsOff = <String>[];
    final List<ExistingDepartment> deptsKept = <ExistingDepartment>[];
    for (final ExistingDepartment dept in existing.departments) {
      if (!selection.untick.contains(dept.id) || tickedDepts.contains(dept.id)) {
        continue;
      }
      for (final ExistingItem i in existing.items) {
        if (i.departmentId == dept.id && i.isActive) {
          (i.used ? kept : off).add(i);
        }
      }
      if (dept.isActive) {
        if (dept.activeDoctors == 0) {
          deptsOff.add(dept.id);
        } else {
          deptsKept.add(dept);
        }
      }
    }

    return PresetPlan(
      departmentsToAdd: deptsToAdd,
      departmentsToTurnOn: deptsOn,
      servicesToAdd: services,
      diagnosesToAdd: diagnoses,
      toTurnOn: itemsOn,
      toTurnOff: off,
      usedKept: kept,
      departmentsToTurnOff: deptsOff,
      departmentsKept: deptsKept,
    );
  }

  static Set<String> _namesIn(PresetExisting existing, String? departmentId, PresetItemKind kind) {
    if (departmentId == null) {
      return const <String>{};
    }
    return <String>{
      for (final ExistingItem i in existing.items)
        if (i.departmentId == departmentId && i.kind == kind) ..._namesOf(i.name, i.nameI18n),
    };
  }

  static Iterable<String> _namesOf(String name, Map<String, String> i18n) => <String>[
    SearchNormalizer.normalize(name),
    for (final String v in i18n.values) SearchNormalizer.normalize(v),
  ].where((String n) => n.isNotEmpty);

  static bool _clashes(Map<String, String> names, Set<String> taken) =>
      names.values.any((String n) => taken.contains(SearchNormalizer.normalize(n)));
}
