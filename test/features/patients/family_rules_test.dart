import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/patients/domain/entities/family_member.dart';
import 'package:synapse/features/patients/domain/entities/patient_entity.dart';
import 'package:synapse/features/patients/domain/entities/patient_summary_entity.dart';
import 'package:synapse/features/patients/domain/rules/family_rules.dart';

PatientEntity _p(String id, {String? family, DateTime? born, String? gName, String? gPhone}) {
  return PatientEntity(
    id: id,
    code: 'C-$id',
    fullName: 'Test $id',
    phone: '+201012345678',
    createdAt: DateTime.utc(2026),
    updatedAt: DateTime.utc(2026),
    familyId: family,
    birthDate: born,
    guardianName: gName,
    guardianPhone: gPhone,
  );
}

PatientSummaryEntity _s(String id) => PatientSummaryEntity(
  id: id,
  code: 'C-$id',
  fullName: 'Test $id',
  phone: '+201012345678',
  updatedAt: DateTime.utc(2026),
);

void main() {
  final DateTime now = DateTime.utc(2026, 11, 17);

  test('child is under the adult age', () {
    expect(AgeRule.isChild(DateTime.utc(2015, 1, 1), now), isTrue);
    expect(AgeRule.isChild(DateTime.utc(2008, 11, 17), now), isFalse);
    expect(AgeRule.isChild(null, now), isFalse);
  });

  test('guardian missing only for a child with no link or typed guardian', () {
    final DateTime kid = DateTime.utc(2018, 5, 1);
    expect(GuardianRule.missing(_p('a', born: kid), now), isTrue);
    expect(GuardianRule.missing(_p('a', born: kid, gName: 'Mona', gPhone: '0100'), now), isFalse);
    expect(GuardianRule.missing(_p('a', born: DateTime.utc(1990)), now), isFalse);
  });

  test('join keeps a family id, else uses the first patient id, else conflicts', () {
    expect(FamilyRule.join(_p('a'), _p('b')), 'a');
    expect(FamilyRule.join(_p('a'), _p('b', family: 'f')), 'f');
    expect(FamilyRule.join(_p('a', family: 'f'), _p('b')), 'f');
    expect(FamilyRule.join(_p('a', family: 'f'), _p('b', family: 'f')), 'f');
    expect(FamilyRule.join(_p('a', family: 'f'), _p('b', family: 'g')), isA<FamilyConflict>());
  });

  test('totals add what each member owes', () {
    final FamilyTotals t = FamilyTotals.of(<FamilyMember>[
      FamilyMember(patient: _s('a'), balanceMinor: 5000),
      FamilyMember(patient: _s('b'), balanceMinor: 2500),
    ]);
    expect(t.owedMinor, 7500);
    expect(t.members, 2);
  });
}
