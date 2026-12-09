import 'package:equatable/equatable.dart';
import 'package:synapse/core/utils/search_normalizer.dart';
import 'package:synapse/features/patients/domain/entities/patient_summary_entity.dart';
import 'package:synapse/features/patients/domain/entities/person_stage.dart';

/// One person on a phone number (specs/031 shared numbers): the number's primary owner first, then the people
/// reached through it, then people who have it as their second number.
class PhonePerson extends Equatable {
  const PhonePerson({
    required this.id,
    required this.name,
    required this.code,
    required this.isOwner,
    required this.stage,
    this.relation,
    this.isSecondNumber = false,
  });

  final String id;
  final String name;
  final String code;

  /// The primary owner (`phone_owners`): the person who holds the phone.
  final bool isOwner;
  final PersonStage stage;

  /// How they are related to the owner (null for the owner and for their own second number).
  final PhoneRelation? relation;

  /// The number is this person's second number (`phone2`).
  final bool isSecondNumber;

  @override
  List<Object?> get props => <Object?>[id, name, code, isOwner, stage, relation, isSecondNumber];
}

/// Two records on one number whose names can be the same person ("possible duplicates").
class DuplicatePair extends Equatable {
  const DuplicatePair({required this.a, required this.b});

  /// The older record (kept by default when merging).
  final PatientSummaryEntity a;
  final PatientSummaryEntity b;

  @override
  List<Object?> get props => <Object?>[a.id, b.id];
}

/// The server's `person_same_name`, on the PC: one name missing or a placeholder, the same first word, or one
/// inside the other (4 letters or more). "Sara" and "Ahmed" on one number are two people.
abstract class PersonNameRule {
  static const Set<String> _placeholders = <String>{
    'whatsapp',
    'messenger',
    'instagram',
    'website',
    'phone',
    'facebook',
  };

  static final RegExp _phoneLike = RegExp(r'^[+0-9 ]+$');

  static bool sameName(String? a, String? b) {
    final String x = SearchNormalizer.normalize(a ?? '').trim();
    final String y = SearchNormalizer.normalize(b ?? '').trim();
    if (x.isEmpty ||
        y.isEmpty ||
        _phoneLike.hasMatch(x) ||
        _phoneLike.hasMatch(y) ||
        _placeholders.contains(x) ||
        _placeholders.contains(y)) {
      return true;
    }
    if (x == y || x.split(' ').first == y.split(' ').first) {
      return true;
    }
    return x.length >= 4 && y.length >= 4 && (x.contains(y) || y.contains(x));
  }
}
