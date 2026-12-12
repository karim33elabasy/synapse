import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/utils/dental_scope.dart';

import '../../helpers/test_database.dart';

void main() {
  test('teeth make sense only in a dental clinic or a dentistry specialty', () async {
    final TestDatabase t = await TestDatabase.open();
    addTearDown(t.dispose);
    expect((await DentalScope.load(t.db)).any, isFalse, reason: 'nothing dental yet');

    await t.db.writeTransaction((tx) async {
      await tx.insert(Tables.departments, <String, Object?>{
        'id': 'dent',
        'name': 'Dentistry',
        'preset_key': 'dentistry',
        'is_active': 1,
      });
      await tx.insert(Tables.departments, <String, Object?>{
        'id': 'derm',
        'name': 'Dermatology',
        'preset_key': 'dermatology',
        'is_active': 1,
      });
    });
    final DentalScope scope = await DentalScope.load(t.db);
    expect(scope.any, isTrue);
    expect(scope.covers('dent'), isTrue);
    expect(scope.covers('derm'), isFalse, reason: 'a dermatology service gets no tooth chart');
    expect(scope.covers(null), isFalse);
    expect(const DentalScope(clinicIsDental: true).covers('derm'), isTrue);
  });
}
