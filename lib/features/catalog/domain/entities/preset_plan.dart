import 'package:equatable/equatable.dart';
import 'package:synapse/features/catalog/domain/entities/preset.dart';

/// The two kinds of catalog item a preset brings, stored as their value in `catalog_items.kind`.
enum PresetItemKind {
  service('service'),
  diagnosis('diagnosis');

  const PresetItemKind(this.value);

  final String value;

  static PresetItemKind? fromValue(String? value) {
    for (final PresetItemKind k in PresetItemKind.values) {
      if (k.value == value) {
        return k;
      }
    }
    return null;
  }
}

/// A department of the clinic as the preset merge sees it.
class ExistingDepartment extends Equatable {
  const ExistingDepartment({
    required this.id,
    required this.name,
    required this.isActive,
    this.nameI18n = const <String, String>{},
    this.presetKey,
    this.activeDoctors = 0,
  });

  final String id;
  final String name;
  final Map<String, String> nameI18n;
  final String? presetKey;
  final bool isActive;

  /// Working doctors of this department: while there is one, unticking keeps the department on.
  final int activeDoctors;

  String displayName(String languageCode) => nameI18n[languageCode] ?? name;

  @override
  List<Object?> get props => <Object?>[id, name, nameI18n, presetKey, isActive, activeDoctors];
}

/// A service or diagnosis of the clinic as the preset merge sees it.
class ExistingItem extends Equatable {
  const ExistingItem({
    required this.id,
    required this.kind,
    required this.departmentId,
    required this.name,
    required this.isActive,
    this.nameI18n = const <String, String>{},
    this.presetKey,
    this.uses = 0,
  });

  final String id;
  final PresetItemKind kind;
  final String? departmentId;
  final String name;
  final Map<String, String> nameI18n;
  final String? presetKey;
  final bool isActive;

  /// How many bookings, visits or invoice lines use it (0 when not counted). Used items are only
  /// ever turned off, never deleted.
  final int uses;

  bool get used => uses > 0;

  String displayName(String languageCode) => nameI18n[languageCode] ?? name;

  @override
  List<Object?> get props => <Object?>[
    id,
    kind,
    departmentId,
    name,
    nameI18n,
    presetKey,
    isActive,
    uses,
  ];
}

/// Everything the clinic has that a preset merge compares against.
class PresetExisting extends Equatable {
  const PresetExisting({
    this.departments = const <ExistingDepartment>[],
    this.items = const <ExistingItem>[],
  });

  final List<ExistingDepartment> departments;
  final List<ExistingItem> items;

  @override
  List<Object?> get props => <Object?>[departments, items];
}

/// What the owner did: specialties ticked (preset keys) and departments unticked (ids).
/// [services] and [diagnoses] narrow a ticked specialty to some preset keys; a specialty missing
/// from them brings all of its items.
class PresetSelection extends Equatable {
  const PresetSelection({
    this.tick = const <String>{},
    this.untick = const <String>{},
    this.services = const <String, Set<String>>{},
    this.diagnoses = const <String, Set<String>>{},
  });

  final Set<String> tick;
  final Set<String> untick;
  final Map<String, Set<String>> services;
  final Map<String, Set<String>> diagnoses;

  @override
  List<Object?> get props => <Object?>[tick, untick, services, diagnoses];
}

/// One preset item to add, with the specialty it comes from (its department).
class PlannedItem<T> extends Equatable {
  const PlannedItem(this.specialtyKey, this.item);

  final String specialtyKey;
  final T item;

  @override
  List<Object?> get props => <Object?>[specialtyKey, item];
}

/// What a preset merge writes. Re-running the same selection gives an empty plan.
class PresetPlan extends Equatable {
  const PresetPlan({
    this.departmentsToAdd = const <PresetSpecialty>[],
    this.departmentsToTurnOn = const <String>[],
    this.servicesToAdd = const <PlannedItem<PresetService>>[],
    this.diagnosesToAdd = const <PlannedItem<PresetDiagnosis>>[],
    this.toTurnOn = const <ExistingItem>[],
    this.toTurnOff = const <ExistingItem>[],
    this.usedKept = const <ExistingItem>[],
    this.departmentsToTurnOff = const <String>[],
    this.departmentsKept = const <ExistingDepartment>[],
  });

  /// Ticked specialties that have no department yet.
  final List<PresetSpecialty> departmentsToAdd;

  /// Ids of turned-off departments that a tick turns on again.
  final List<String> departmentsToTurnOn;
  final List<PlannedItem<PresetService>> servicesToAdd;
  final List<PlannedItem<PresetDiagnosis>> diagnosesToAdd;

  /// Turned-off preset items of a ticked specialty that work again.
  final List<ExistingItem> toTurnOn;

  /// Unticked items nobody used: turned off.
  final List<ExistingItem> toTurnOff;

  /// Unticked items that were used: kept and turned off, with their counts for the message.
  final List<ExistingItem> usedKept;

  /// Unticked departments without a working doctor: turned off.
  final List<String> departmentsToTurnOff;

  /// Unticked departments that stay on because doctors still work in them.
  final List<ExistingDepartment> departmentsKept;

  bool get isEmpty =>
      departmentsToAdd.isEmpty &&
      departmentsToTurnOn.isEmpty &&
      servicesToAdd.isEmpty &&
      diagnosesToAdd.isEmpty &&
      toTurnOn.isEmpty &&
      toTurnOff.isEmpty &&
      usedKept.isEmpty &&
      departmentsToTurnOff.isEmpty;

  @override
  List<Object?> get props => <Object?>[
    departmentsToAdd,
    departmentsToTurnOn,
    servicesToAdd,
    diagnosesToAdd,
    toTurnOn,
    toTurnOff,
    usedKept,
    departmentsToTurnOff,
    departmentsKept,
  ];
}
