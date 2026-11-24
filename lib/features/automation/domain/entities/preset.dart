import 'package:equatable/equatable.dart';

/// A preset of the Synapse library (specs/017 US7, FR-045): a blueprint of flows, messages, rules and tags by key,
/// applied to a clinic by the Synapse team. Read online from `platform-admin preset_list`.
class Preset extends Equatable {
  const Preset({
    required this.id,
    required this.key,
    required this.nameEn,
    this.nameAr,
    this.descriptionEn,
    this.descriptionAr,
    this.departmentHint,
    this.version = 1,
    this.draftWording = false,
    this.flows = 0,
    this.rules = 0,
    this.templates = 0,
    this.tags = 0,
  });

  factory Preset.fromJson(Map<String, dynamic> j) => Preset(
    id: j['id'] as String,
    key: (j['key'] as String?) ?? '',
    nameEn: (j['name_en'] as String?) ?? '',
    nameAr: j['name_ar'] as String?,
    descriptionEn: j['description_en'] as String?,
    descriptionAr: j['description_ar'] as String?,
    departmentHint: j['department_hint'] as String?,
    version: (j['version'] as num?)?.toInt() ?? 1,
    draftWording: j['wording_status'] == 'draft',
    flows: (j['flows'] as num?)?.toInt() ?? 0,
    rules: (j['rules'] as num?)?.toInt() ?? 0,
    templates: (j['templates'] as num?)?.toInt() ?? 0,
    tags: (j['tags'] as num?)?.toInt() ?? 0,
  );

  final String id;
  final String key;
  final String nameEn;
  final String? nameAr;
  final String? descriptionEn;
  final String? descriptionAr;

  /// Specialty words matched to the clinic's departments when applied; null fits any clinic.
  final String? departmentHint;
  final int version;

  /// The messages are still a draft waiting for the owner's corrections.
  final bool draftWording;
  final int flows;
  final int rules;
  final int templates;
  final int tags;

  String nameIn(String lang) {
    final String ar = nameAr?.trim() ?? '';
    return lang == 'ar' && ar.isNotEmpty ? ar : (nameEn.trim().isNotEmpty ? nameEn.trim() : key);
  }

  String? descriptionIn(String lang) {
    final String ar = descriptionAr?.trim() ?? '';
    final String en = descriptionEn?.trim() ?? '';
    final String pick = lang == 'ar' && ar.isNotEmpty ? ar : en;
    return pick.isEmpty ? (ar.isEmpty ? null : ar) : pick;
  }

  @override
  List<Object?> get props => <Object?>[
    id,
    key,
    nameEn,
    nameAr,
    descriptionEn,
    descriptionAr,
    departmentHint,
    version,
    draftWording,
    flows,
    rules,
    templates,
    tags,
  ];
}

/// What applying a preset to this clinic would make ("what will be created"), from `preset_get` with the clinic.
class PresetPreview extends Equatable {
  const PresetPreview({
    this.flows = const <String>[],
    this.rules = const <String>[],
    this.templates = const <String>[],
    this.newTags = const <String>[],
    this.reusedTags = const <String>[],
    this.keysTaken = const <String>[],
    this.itemsMissing = const <String>[],
  });

  /// Names (English, else the key) of each part of the blueprint, with this clinic's existing tags and keys.
  factory PresetPreview.fromJson(Map<String, dynamic> j) {
    final Map<String, dynamic> content =
        (j['content'] as Map<String, dynamic>?) ?? <String, dynamic>{};
    List<Map<String, dynamic>> part(String k) =>
        ((content[k] as List<dynamic>?) ?? const <dynamic>[])
            .whereType<Map<String, dynamic>>()
            .toList();
    String nameOf(Map<String, dynamic> x) {
      final String n = (x['name_en'] as String?)?.trim() ?? '';
      return n.isNotEmpty ? n : (x['key'] as String? ?? '');
    }

    List<String> strings(Object? v) =>
        ((v as List<dynamic>?) ?? const <dynamic>[]).whereType<String>().toList();
    final List<String> existing = strings(j['tags_existing']);
    final List<Map<String, dynamic>> tags = part('tags');
    return PresetPreview(
      flows: part('flows').map(nameOf).toList(),
      rules: part('rules').map(nameOf).toList(),
      templates: part('templates').map(nameOf).toList(),
      newTags: tags
          .where((Map<String, dynamic> t) => !existing.contains(t['key']))
          .map(nameOf)
          .toList(),
      reusedTags: tags
          .where((Map<String, dynamic> t) => existing.contains(t['key']))
          .map(nameOf)
          .toList(),
      keysTaken: strings(j['keys_taken']),
      itemsMissing: strings(j['items_missing']),
    );
  }

  final List<String> flows;
  final List<String> rules;
  final List<String> templates;
  final List<String> newTags;
  final List<String> reusedTags;
  final List<String> keysTaken;
  final List<String> itemsMissing;

  @override
  List<Object?> get props => <Object?>[
    flows,
    rules,
    templates,
    newTags,
    reusedTags,
    keysTaken,
    itemsMissing,
  ];
}

/// What `preset_apply` made in the clinic.
class PresetApplied extends Equatable {
  const PresetApplied({
    this.flowIds = const <String>[],
    this.rules = 0,
    this.templates = 0,
    this.unmatched = 0,
  });

  factory PresetApplied.fromJson(Map<String, dynamic> j) {
    List<dynamic> list(String k) => (j[k] as List<dynamic>?) ?? const <dynamic>[];
    return PresetApplied(
      flowIds: list('flows')
          .whereType<Map<String, dynamic>>()
          .map((Map<String, dynamic> f) => f['id'] as String)
          .toList(),
      rules: list('rules').length,
      templates: list('templates').length,
      unmatched: list('unmatched').length,
    );
  }

  final List<String> flowIds;
  final int rules;
  final int templates;
  final int unmatched;

  @override
  List<Object?> get props => <Object?>[flowIds, rules, templates, unmatched];
}
