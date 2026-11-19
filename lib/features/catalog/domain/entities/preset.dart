import 'package:equatable/equatable.dart';

/// The bundled suggestion list of specialties with their services and diagnoses (`assets/presets`).
/// It is only read; the clinic keeps what it chooses. Version 1 files have no diagnoses.
class PresetCatalog extends Equatable {
  const PresetCatalog({required this.version, required this.specialties});

  factory PresetCatalog.fromJson(Map<String, dynamic> json) => PresetCatalog(
    version: (json['version'] as num?)?.toInt() ?? 1,
    specialties: <PresetSpecialty>[
      for (final dynamic s in (json['specialties'] as List<dynamic>? ?? <dynamic>[]))
        PresetSpecialty.fromJson(s as Map<String, dynamic>),
    ],
  );

  final int version;
  final List<PresetSpecialty> specialties;

  /// The specialty with [key], or null.
  PresetSpecialty? specialty(String key) {
    for (final PresetSpecialty s in specialties) {
      if (s.key == key) {
        return s;
      }
    }
    return null;
  }

  @override
  List<Object?> get props => <Object?>[version, specialties];
}

class PresetSpecialty extends Equatable {
  const PresetSpecialty({
    required this.key,
    required this.names,
    required this.colorIndex,
    required this.reviewed,
    required this.services,
    this.diagnoses = const <PresetDiagnosis>[],
    this.typedName = false,
  });

  factory PresetSpecialty.fromJson(Map<String, dynamic> json) => PresetSpecialty(
    key: json['key'] as String,
    names: _names(json['names']),
    colorIndex: (json['color_index'] as num?)?.toInt() ?? 0,
    reviewed: json['reviewed'] == true,
    services: <PresetService>[
      for (final dynamic s in (json['services'] as List<dynamic>? ?? <dynamic>[]))
        PresetService.fromJson(s as Map<String, dynamic>),
    ],
    diagnoses: <PresetDiagnosis>[
      for (final dynamic d in (json['diagnoses'] as List<dynamic>? ?? <dynamic>[]))
        PresetDiagnosis.fromJson(d as Map<String, dynamic>),
    ],
    typedName: json['typed_name'] == true,
  );

  final String key;
  final Map<String, String> names;
  final int colorIndex;
  final bool reviewed;
  final List<PresetService> services;
  final List<PresetDiagnosis> diagnoses;

  /// "Other": no services or diagnoses; the owner types the specialty's name.
  final bool typedName;

  String name(String languageCode) => names[languageCode] ?? names['ar'] ?? key;

  @override
  List<Object?> get props => <Object?>[
    key,
    names,
    colorIndex,
    reviewed,
    services,
    diagnoses,
    typedName,
  ];
}

class PresetService extends Equatable {
  const PresetService({
    required this.key,
    required this.names,
    required this.serviceType,
    required this.durationMin,
  });

  factory PresetService.fromJson(Map<String, dynamic> json) => PresetService(
    key: json['key'] as String,
    names: _names(json['names']),
    serviceType: json['service_type'] as String,
    durationMin: (json['duration_min'] as num).toInt(),
  );

  final String key;
  final Map<String, String> names;
  final String serviceType;
  final int durationMin;

  String name(String languageCode) => names[languageCode] ?? names['ar'] ?? key;

  @override
  List<Object?> get props => <Object?>[key, names, serviceType, durationMin];
}

/// A common diagnosis of a specialty (`<specialty>.<snake_name>`), written as a catalog item of
/// kind `diagnosis` in the specialty's department.
class PresetDiagnosis extends Equatable {
  const PresetDiagnosis({required this.key, required this.names});

  factory PresetDiagnosis.fromJson(Map<String, dynamic> json) =>
      PresetDiagnosis(key: json['key'] as String, names: _names(json['names']));

  final String key;
  final Map<String, String> names;

  String name(String languageCode) => names[languageCode] ?? names['ar'] ?? key;

  @override
  List<Object?> get props => <Object?>[key, names];
}

Map<String, String> _names(Object? raw) {
  if (raw is! Map) {
    return <String, String>{};
  }
  return <String, String>{
    for (final MapEntry<dynamic, dynamic> e in raw.entries) e.key.toString(): e.value.toString(),
  };
}
