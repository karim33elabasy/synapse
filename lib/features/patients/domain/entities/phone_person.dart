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

/// The server's `person_same_name` on the PC (specs/031): names are compared as tokens after normalising (titles
/// such as د. / أ. / الحاج / Dr dropped; "عبد X", "أبو X", "أم X" read as one token). Two names can be one person
/// only when one is a token-prefix of the other: "احمد" / "أحمد محمود" yes, "محمد علي" / "محمد حسن" no (brothers).
/// A missing name or a placeholder (a phone, a channel word) fits anyone.
abstract class PersonNameRule {
  static const Set<String> _placeholders = <String>{
    'whatsapp',
    'messenger',
    'instagram',
    'website',
    'phone',
    'facebook',
  };

  static const Set<String> _titles = <String>{
    'د',
    'دكتور',
    'دكتوره',
    'ا',
    'استاذ',
    'استاذه',
    'الاستاذ',
    'الاستاذه',
    'م',
    'مهندس',
    'مهندسه',
    'الحاج', //
    'الحاجه',
    'حاج',
    'حاجه',
    'السيد',
    'السيده',
    'سيد',
    'مدام',
    'dr',
    'mr',
    'mrs',
    'ms',
    'miss',
    'eng',
  };

  static const Set<String> _joiners = <String>{'عبد', 'ابو', 'ام', 'ابن', 'بنت'};

  static final RegExp _phoneLike = RegExp(r'^[+0-9 ]+$');
  static final RegExp _marks = RegExp(r'[.,_()\-/]+');

  static List<String> tokens(String? name) {
    final String v = SearchNormalizer.normalize(
      SearchNormalizer.normalize(name ?? '').replaceAll(_marks, ' '),
    );
    if (v.isEmpty) {
      return const <String>[];
    }
    final List<String> t = v.split(' ');
    int i = 0;
    while (i < t.length && _titles.contains(t[i])) {
      i++;
    }
    final List<String> out = <String>[];
    while (i < t.length) {
      if (_joiners.contains(t[i]) && i + 1 < t.length) {
        out.add('${t[i]}${t[i + 1]}');
        i += 2;
      } else {
        out.add(t[i]);
        i++;
      }
    }
    return out;
  }

  static bool sameName(String? a, String? b) {
    final List<String> x = tokens(a);
    final List<String> y = tokens(b);
    final String xs = x.join(' ');
    final String ys = y.join(' ');
    if (x.isEmpty ||
        y.isEmpty ||
        _phoneLike.hasMatch(xs) ||
        _phoneLike.hasMatch(ys) ||
        _placeholders.contains(xs) ||
        _placeholders.contains(ys)) {
      return true;
    }
    final int n = x.length < y.length ? x.length : y.length;
    for (int i = 0; i < n; i++) {
      if (x[i] != y[i]) {
        return false;
      }
    }
    return true;
  }
}
