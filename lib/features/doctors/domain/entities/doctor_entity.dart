import 'package:equatable/equatable.dart';
import 'package:synapse/features/patients/domain/entities/patient_gender.dart';

/// A doctor of the clinic. [branchIds] null means every branch of the clinic.
class DoctorEntity extends Equatable {
  const DoctorEntity({
    required this.id,
    required this.name,
    required this.departmentId,
    required this.offersAllOfSpecialty,
    required this.isActive,
    this.title,
    this.phone,
    this.notes,
    this.branchIds,
    this.departmentName,
    this.departmentColorIndex = 0,
    this.searchText = '',
    this.followUp,
    this.gender,
    this.spokenName,
    this.shownOnline = true,
  });

  /// A doctor for tests and gallery samples.
  factory DoctorEntity.fake({
    String id = 'doc-1',
    String name = 'Hala Samir',
    String departmentId = 'dept-1',
    bool offersAllOfSpecialty = true,
    List<String>? branchIds,
  }) => DoctorEntity(
    id: id,
    name: name,
    departmentId: departmentId,
    offersAllOfSpecialty: offersAllOfSpecialty,
    isActive: true,
    branchIds: branchIds,
  );

  final String id;
  final String name;

  /// "Dr.", "Prof." (up to 20 characters); shown before the name.
  final String? title;
  final String departmentId;

  /// E.164 form; null when none was given.
  final String? phone;
  final String? notes;

  /// Null means the doctor works in every branch.
  final List<String>? branchIds;

  /// When true the doctor offers every active service of the specialty (research R7).
  final bool offersAllOfSpecialty;
  final bool isActive;
  final String? departmentName;
  final int departmentColorIndex;
  final String searchText;

  /// The doctor's own follow-up rule `{mode, days, fee, max_free}`; null = like the specialty.
  final Map<String, dynamic>? followUp;

  /// male / female from the doctor form (review A item 12); null: «دكتور/ة» guessed from the name.
  final PatientGender? gender;

  /// How the caller voice says the name; null = the name itself (review A item 10).
  final String? spokenName;

  /// Shown on the clinic's website (specs/024).
  final bool shownOnline;

  String get displayName => (title == null || title!.isEmpty) ? name : '$title $name';

  bool worksIn(String branchId) => branchIds == null || branchIds!.contains(branchId);

  @override
  List<Object?> get props => <Object?>[
    id,
    name,
    title,
    departmentId,
    phone,
    notes,
    branchIds,
    offersAllOfSpecialty,
    isActive,
    departmentName,
    departmentColorIndex,
    followUp,
    gender,
    spokenName,
    shownOnline,
  ];
}
