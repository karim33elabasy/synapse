import 'package:equatable/equatable.dart';

/// A specialty of the clinic (a department), with the names it has in each language.
class DepartmentEntity extends Equatable {
  const DepartmentEntity({
    required this.id,
    required this.name,
    required this.nameI18n,
    required this.colorIndex,
    required this.isActive,
    this.presetKey,
    this.followUp,
  });

  /// A department for tests and gallery samples.
  factory DepartmentEntity.fake({
    String id = 'dept-1',
    String name = 'Dentistry',
    int colorIndex = 0,
  }) => DepartmentEntity(
    id: id,
    name: name,
    nameI18n: <String, String>{'en': name},
    colorIndex: colorIndex,
    isActive: true,
  );

  final String id;
  final String name;
  final Map<String, String> nameI18n;

  /// 0 to 7: the design system's department hue.
  final int colorIndex;
  final bool isActive;

  /// The key in the bundled preset (`dentistry`); null for a specialty the clinic added itself.
  final String? presetKey;

  /// The specialty's own follow-up policy `{mode, days, fee, max_free}`; null = like the clinic.
  final Map<String, dynamic>? followUp;

  /// The name in [languageCode], or the stored name when that language has none.
  String displayName(String languageCode) => nameI18n[languageCode] ?? name;

  @override
  List<Object?> get props => <Object?>[
    id,
    name,
    nameI18n,
    colorIndex,
    isActive,
    presetKey,
    followUp,
  ];
}
