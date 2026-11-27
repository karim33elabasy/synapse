import 'package:equatable/equatable.dart';

/// What kind of tag it is (`tags.kind`, data-model.md).
enum TagKind {
  normal('normal'),
  system('system'),
  temporary('temporary'),

  /// "While a lead": leaves by itself when the lead becomes a patient.
  stage('stage'),

  /// Worked out from the clinic's data when needed; never stored per person.
  computed('computed');

  const TagKind(this.value);

  final String value;

  static TagKind fromValue(Object? v) =>
      TagKind.values.firstWhere((TagKind k) => k.value == v, orElse: () => TagKind.normal);
}

/// Who made the tag (`tags.owner`); the clinic's come first everywhere (FR-035).
enum TagOwner {
  clinic('clinic'),
  synapse('synapse'),
  system('system');

  const TagOwner(this.value);

  final String value;

  static TagOwner fromValue(Object? v) =>
      TagOwner.values.firstWhere((TagOwner o) => o.value == v, orElse: () => TagOwner.clinic);
}

/// One tag of the clinic's catalogue, or one of the shipped computed tags (no row; its id is
/// `rule:<key>`, see `ComputedTags`).
class TagEntity extends Equatable {
  const TagEntity({
    required this.id,
    required this.nameEn,
    this.key = '',
    this.nameAr,
    this.descriptionEn,
    this.descriptionAr,
    this.colorIndex,
    this.departmentId,
    this.departmentName,
    this.departmentNameI18n = const <String, String>{},
    this.subSpecialty,
    this.kind = TagKind.normal,
    this.defaultDays,
    this.stage,
    this.ruleKey,
    this.owner = TagOwner.clinic,
    this.sort = 0,
    this.archivedAt,
    this.exclusiveGroup,
    this.peopleCount = 0,
    this.recent = false,
    this.builtIn,
  });

  final String id;
  final String key;
  final String nameEn;
  final String? nameAr;
  final String? descriptionEn;
  final String? descriptionAr;

  /// 0 to 7, an index into the eight tag hues; null for the neutral look.
  final int? colorIndex;
  final String? departmentId;
  final String? departmentName;
  final Map<String, String> departmentNameI18n;
  final String? subSpecialty;
  final TagKind kind;

  /// Days a temporary tag lasts unless the member picks other days.
  final int? defaultDays;
  final String? stage;
  final String? ruleKey;
  final TagOwner owner;
  final int sort;
  final DateTime? archivedAt;

  /// Tags sharing a group never sit on one person together: adding one takes the other off (review A item 14).
  final String? exclusiveGroup;

  /// People who carry it on this PC (stored tags only).
  final int peopleCount;

  /// Added from this PC in the last 30 days (the picker lists these first).
  final bool recent;

  /// The key of a tag every clinic has from the start (`check_phone`); null for others.
  final String? builtIn;

  bool get isComputed => kind == TagKind.computed;

  bool get isArchived => archivedAt != null;

  /// Added and removed by the app itself: never edited in the catalogue, never picked by hand.
  bool get isAutomatic => kind == TagKind.system || isComputed || owner == TagOwner.system;

  /// A member may put it on a person.
  bool get isPickable => !isAutomatic && !isArchived;

  bool get ownerSynapse => owner == TagOwner.synapse;

  /// Days a temporary tag lasts by default; null for any other kind.
  int? get temporaryDays => kind == TagKind.temporary ? (defaultDays ?? 30) : null;

  /// The name in [languageCode]; the English name when there is no Arabic one.
  String nameIn(String languageCode) =>
      languageCode == 'ar' && (nameAr ?? '').trim().isNotEmpty ? nameAr!.trim() : nameEn;

  String? descriptionIn(String languageCode) {
    final String? ar = descriptionAr?.trim();
    final String? en = descriptionEn?.trim();
    if (languageCode == 'ar' && (ar ?? '').isNotEmpty) {
      return ar;
    }
    return (en ?? '').isNotEmpty ? en : ((ar ?? '').isNotEmpty ? ar : null);
  }

  /// The specialty in [languageCode], or null for "All specialties".
  String? specialtyIn(String languageCode) {
    final String? t = departmentNameI18n[languageCode];
    return (t ?? '').trim().isNotEmpty ? t!.trim() : departmentName;
  }

  /// Clinic tags, then Synapse tags, then automatic ones; by `sort`, then by name.
  static int compare(TagEntity a, TagEntity b) {
    int rank(TagEntity t) => t.isAutomatic ? 2 : (t.ownerSynapse ? 1 : 0);
    final int r = rank(a).compareTo(rank(b));
    if (r != 0) {
      return r;
    }
    final int s = a.sort.compareTo(b.sort);
    return s != 0 ? s : a.nameEn.toLowerCase().compareTo(b.nameEn.toLowerCase());
  }

  @override
  List<Object?> get props => <Object?>[
    id,
    key,
    nameEn,
    nameAr,
    descriptionEn,
    descriptionAr,
    colorIndex,
    departmentId,
    departmentName,
    departmentNameI18n,
    subSpecialty,
    kind,
    defaultDays,
    stage,
    ruleKey,
    owner,
    sort,
    archivedAt,
    peopleCount,
    recent,
    builtIn,
  ];
}

/// A tag a person carries now: a stored one (who added it, when it ends) or a computed one that
/// applies to them today.
class PersonTagEntity extends Equatable {
  const PersonTagEntity({
    required this.tag,
    this.addedByKind,
    this.addedBy,
    this.addedAt,
    this.expiresAt,
  });

  final TagEntity tag;

  /// `member`, `synapse` or `function`; null for a computed tag.
  final String? addedByKind;
  final String? addedBy;
  final DateTime? addedAt;

  /// A temporary tag ends then.
  final DateTime? expiresAt;

  String get tagId => tag.id;

  int? get colorIndex => tag.isAutomatic ? null : tag.colorIndex;

  bool get isComputed => tag.isComputed;

  /// A member may take it off (not a system or computed tag).
  bool get isRemovable => !tag.isAutomatic;

  String nameIn(String languageCode) => tag.nameIn(languageCode);

  @override
  List<Object?> get props => <Object?>[tag, addedByKind, addedBy, addedAt, expiresAt];
}

/// A clinic department a tag can belong to (its specialty).
class TagSpecialty extends Equatable {
  const TagSpecialty({
    required this.id,
    required this.name,
    this.nameI18n = const <String, String>{},
  });

  final String id;
  final String name;
  final Map<String, String> nameI18n;

  String nameIn(String languageCode) {
    final String? t = nameI18n[languageCode];
    return (t ?? '').trim().isNotEmpty ? t!.trim() : name;
  }

  @override
  List<Object?> get props => <Object?>[id, name, nameI18n];
}
