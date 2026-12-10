import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/patients/data/datasources/person_crm_datasource.dart';
import 'package:synapse/features/patients/domain/entities/follow_up_list.dart';
import 'package:synapse/features/patients/domain/entities/patient_filter.dart';
import 'package:synapse/features/patients/domain/entities/person_stage.dart';
import 'package:synapse/features/patients/domain/entities/phone_person.dart';

// specs/031: the person model on the PC (stage fallback, the shared-number view, possible duplicates).
void main() {
  Map<String, Object?> row(
    String id,
    String name, {
    String phone = '+201007770001',
    String? phone2,
    String? relation,
    String? owner,
    String? stage,
    String lifecycle = 'active',
  }) => <String, Object?>{
    'id': id,
    'code': 'C-$id',
    'full_name': name,
    'phone_e164': phone,
    'phone2': phone2,
    'phone_relation': relation,
    'owner_id': owner,
    'stage': stage,
    'lifecycle': lifecycle,
    'updated_at': '2026-12-01T10:00:00Z',
  };

  test('a row synced before the server worked its stage out reads from its lifecycle', () {
    expect(PersonStage.fromRow(stage: null, lifecycle: 'lead'), PersonStage.newLead);
    expect(PersonStage.fromRow(stage: null, lifecycle: 'merged'), PersonStage.archived);
    expect(PersonStage.fromRow(stage: null, lifecycle: 'active'), PersonStage.patient);
    expect(PersonStage.fromRow(stage: 'in_treatment', lifecycle: 'lead'), PersonStage.inTreatment);
  });

  test('names on one number: same person or family', () {
    expect(PersonNameRule.sameName('Mona Ali', 'Mona'), isTrue);
    expect(PersonNameRule.sameName('Mona Ali', 'Youssef Karim'), isFalse);
    expect(PersonNameRule.sameName('+201007770001', 'Youssef'), isTrue);
    expect(PersonNameRule.sameName('WhatsApp', 'Youssef'), isTrue);
    expect(PersonNameRule.sameName('Hany Mahmoud', 'Mahmoud Hany'), isFalse);
    expect(PersonNameRule.sameName('محمد علي', 'محمد حسن'), isFalse);
    expect(PersonNameRule.sameName('احمد', 'أحمد محمود'), isTrue);
    expect(PersonNameRule.sameName('عبدالله سعيد', 'عبد الله سعيد'), isTrue);
    expect(PersonNameRule.sameName('منى', 'مني'), isTrue);
    expect(PersonNameRule.sameName('د. منى علي', 'منى علي حسن'), isTrue);
  });

  test(
    'people on a number: the owner first, then those reached through it, then second numbers',
    () {
      final List<PhonePerson> people = PersonCrmDatasource.peopleOn(
        '+201007770001',
        <Map<String, Object?>>[
          row('y', 'Youssef', relation: 'son', owner: 'm'),
          row('m', 'Mona', owner: 'm'),
          row('h', 'Hany', phone: '+201007770009', phone2: '+201007770001', owner: 'm'),
        ],
      );
      expect(people.map((PhonePerson p) => p.id), <String>['m', 'y', 'h']);
      expect(people.first.isOwner, isTrue);
      expect(people[1].relation, PhoneRelation.son);
      expect(people[2].isSecondNumber, isTrue);
    },
  );

  test('before the owner row syncs, the oldest holder of the number is its owner', () {
    final List<PhonePerson> people = PersonCrmDatasource.peopleOn(
      '+201007770001',
      <Map<String, Object?>>[row('y', 'Youssef', relation: 'son'), row('m', 'Mona')],
    );
    expect(people.first.id, 'm');
  });

  test('possible duplicates: compatible names on one number, family left out by the query', () {
    final List<DuplicatePair> pairs = PersonCrmDatasource.pairsOf(<Map<String, Object?>>[
      row('a', 'Mona Ali'),
      row('b', 'Mona', lifecycle: 'lead'),
      row('c', 'Youssef Karim'),
    ]);
    expect(pairs.length, 1);
    expect(pairs.single.a.id, 'a');
    expect(pairs.single.b.id, 'b');
  });

  test('the stage filter is kept in saved views', () {
    const PatientFilter f = PatientFilter(
      stages: <PersonStage>{PersonStage.newLead, PersonStage.dormant},
    );
    final PatientFilter back = PatientFilter.fromJson(f.toJson());
    expect(back, f);
    expect(back.activeCount, 1);
  });

  test('a follow-up list is recognised from the filter it applies', () {
    final DateTime today = DateTime(2026, 12, 9);
    for (final FollowUpList l in FollowUpList.values) {
      expect(FollowUpList.of(l.filter(today), today), l);
    }
    expect(FollowUpList.of(PatientFilter.none, today), isNull);
  });
}
