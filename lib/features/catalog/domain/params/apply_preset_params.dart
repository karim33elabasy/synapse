import 'package:equatable/equatable.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/features/catalog/domain/entities/preset.dart';

/// The specialties a person ticked and, for each, the services they kept. [member] is the person
/// working now; the use case refuses unless that member may manage the catalog.
class ApplyPresetParams extends Equatable {
  const ApplyPresetParams({
    required this.specialties,
    required this.chosenServiceKeys,
    required this.languageCode,
    this.member,
  });

  final List<PresetSpecialty> specialties;

  /// Specialty key → the preset service keys chosen in it.
  final Map<String, Set<String>> chosenServiceKeys;
  final String languageCode;
  final CurrentMember? member;

  int get chosenCount =>
      chosenServiceKeys.values.fold<int>(0, (int n, Set<String> s) => n + s.length);

  @override
  List<Object?> get props => <Object?>[specialties, chosenServiceKeys, languageCode, member];
}
