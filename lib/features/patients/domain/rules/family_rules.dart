import 'package:equatable/equatable.dart';
import 'package:synapse/features/patients/domain/entities/family_member.dart';
import 'package:synapse/features/patients/domain/entities/patient_entity.dart';

/// Whether a patient counts as a child (younger than the clinic's adult age).
abstract class AgeRule {
  static bool isChild(DateTime? birthDate, DateTime now, {int adultAge = 18}) {
    if (birthDate == null) {
      return false;
    }
    int age = now.year - birthDate.year;
    if (now.month < birthDate.month || (now.month == birthDate.month && now.day < birthDate.day)) {
      age--;
    }
    return age < adultAge;
  }
}

/// A child with no guardian on file (a warning chip only; it never blocks saving).
abstract class GuardianRule {
  static bool missing(PatientEntity p, DateTime now, {int adultAge = 18}) {
    if (!AgeRule.isChild(p.birthDate, now, adultAge: adultAge)) {
      return false;
    }
    final bool linked = (p.guardianContactId ?? '').isNotEmpty;
    final bool typed =
        (p.guardianName ?? '').trim().isNotEmpty && (p.guardianPhone ?? '').trim().isNotEmpty;
    return !linked && !typed;
  }
}

/// Two patients already sit in different families; the receptionist must choose.
class FamilyConflict extends Equatable {
  const FamilyConflict({required this.familyA, required this.familyB});

  final String familyA;
  final String familyB;

  @override
  List<Object?> get props => <Object?>[familyA, familyB];
}

/// The family id two patients share once joined: `a.familyId ?? b.familyId ?? a.id`.
abstract class FamilyRule {
  /// Returns the shared id as a `String`, or a [FamilyConflict] when both
  /// already belong to different families.
  static Object join(PatientEntity a, PatientEntity b) {
    final String? fa = a.familyId;
    final String? fb = b.familyId;
    if (fa != null && fb != null && fa != fb) {
      return FamilyConflict(familyA: fa, familyB: fb);
    }
    return fa ?? fb ?? a.id;
  }
}

/// What the whole family owes, summed live (minor units).
class FamilyTotals extends Equatable {
  const FamilyTotals({required this.owedMinor, required this.members});

  final int owedMinor;
  final int members;

  static FamilyTotals of(Iterable<FamilyMember> list) {
    int sum = 0;
    int n = 0;
    for (final FamilyMember m in list) {
      sum += m.balanceMinor < 0 ? 0 : m.balanceMinor;
      n++;
    }
    return FamilyTotals(owedMinor: sum, members: n);
  }

  @override
  List<Object?> get props => <Object?>[owedMinor, members];
}
