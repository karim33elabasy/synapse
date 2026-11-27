import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/booking/domain/rules/visit_charges.dart';
import 'package:synapse/features/catalog/domain/entities/visit_charge_rule.dart';

void main() {
  const List<VisitChargeRule> rules = <VisitChargeRule>[
    VisitChargeRule(id: '1', departmentId: 'dep', itemId: 'file', appliesOn: AutoCharge.firstVisit),
    VisitChargeRule(id: '2', departmentId: 'dep', itemId: 'ecg', appliesOn: AutoCharge.newVisit),
    VisitChargeRule(id: '3', departmentId: 'dep', itemId: 'gown', appliesOn: AutoCharge.everyVisit),
    VisitChargeRule(
      id: '4',
      doctorId: 'hany',
      itemId: 'ecg',
      appliesOn: AutoCharge.newVisit,
      isActive: false,
    ),
    VisitChargeRule(id: '5', doctorId: 'hany', itemId: 'echo', appliesOn: AutoCharge.everyVisit),
  ];

  List<String> of(String doctor, {bool followUp = false, bool first = false, bool free = false}) =>
      List<String>.of(
        VisitCharges.extras(
          rules: rules,
          doctorId: doctor,
          departmentId: 'dep',
          isFollowUp: followUp,
          isFirstVisit: first,
          freeFollowUp: free,
        ),
      )..sort();

  test('the specialty\'s rules by visit kind', () {
    expect(of('sara', first: true), <String>['ecg', 'file', 'gown']);
    expect(of('sara'), <String>['ecg', 'gown']);
    expect(of('sara', followUp: true), <String>['gown']);
  });

  test('a doctor switches a specialty rule off and adds his own', () {
    expect(of('hany'), <String>['echo', 'gown']);
  });

  test('a free follow-up is charged nothing', () {
    expect(of('sara', followUp: true, free: true), isEmpty);
  });

  test(
    'a service the doctor does not offer is skipped; the entry service is never added twice',
    () {
      expect(
        VisitCharges.extras(
          rules: rules,
          doctorId: 'sara',
          departmentId: 'dep',
          isFollowUp: false,
          isFirstVisit: true,
          entryItemId: 'gown',
          offeredIds: <String>{'file', 'gown'},
        ),
        <String>['file'],
      );
    },
  );
}
