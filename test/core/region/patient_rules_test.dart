import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/region/clinic_rules.dart';
import 'package:synapse/core/region/national_id_check.dart';
import 'package:synapse/core/region/patient_rules.dart';

void main() {
  test('defaults follow the country profile', () {
    expect(PatientRules.defaultsFor('SA').hijri, isTrue);
    expect(PatientRules.defaultsFor('EG').hijri, isFalse);
    expect(PatientRules.defaultsFor('EG').nationalIdCheck, NationalIdMode.strict);
    expect(PatientRules.defaultsFor('JO').nationalIdCheck, NationalIdMode.loose);
    expect(PatientRules.defaultsFor('ZZ').nationalIdCheck, NationalIdMode.loose);
  });

  test('validate accepts the ranges and refuses outside them', () {
    expect(
      PatientRules.validate(<String, dynamic>{'adult_age': 15, 'pregnancy_recheck_months': 12}),
      isNull,
    );
    expect(PatientRules.validate(<String, dynamic>{'adult_age': 14}), 'adult_age');
    expect(PatientRules.validate(<String, dynamic>{'adult_age': 22}), 'adult_age');
    expect(
      PatientRules.validate(<String, dynamic>{'pregnancy_recheck_months': 5}),
      'pregnancy_recheck_months',
    );
    expect(
      PatientRules.validate(<String, dynamic>{'national_id_check': 'maybe'}),
      'national_id_check',
    );
    expect(PatientRules.validate(<String, dynamic>{'payer_kinds': <String>[]}), 'payer_kinds');
    expect(
      PatientRules.validate(<String, dynamic>{
        'payer_kinds': <String>['x'],
      }),
      'payer_kinds',
    );
    expect(
      PatientRules.validate(<String, dynamic>{
        'heard_from': <String>['ad', 'other'],
      }),
      isNull,
    );
    expect(
      PatientRules.validate(<String, dynamic>{
        'national_id_label': <String, String>{'ar': 'ا' * 41},
      }),
      'national_id_label',
    );
    expect(PatientRules.validate(<String, dynamic>{'bogus': 1}), 'bogus');
  });

  test('fromMap keeps order and ClinicRules reads the patients key', () {
    final ClinicRules r = ClinicRules.fromSettings(<String, dynamic>{
      'country': 'SA',
      'patients': <String, dynamic>{
        'heard_from': <String>['other', 'ad'],
        'adult_age': 21,
      },
    });
    expect(r.patients.heardFrom, <String>['other', 'ad']);
    expect(r.patients.adultAge, 21);
    expect(r.patients.hijri, isTrue);
    expect(PatientRules.fromMap(r.patients.toMap(), country: 'SA'), r.patients);
  });
}
