import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/patients/domain/validators/patient_validators.dart';

void main() {
  final DateTime now = DateTime.utc(2026, 11, 11);

  group('name', () {
    test('empty after trimming', () {
      expect(
        PatientValidators.name('   ')?.messageKey,
        'patients.validation.name_required',
      );
    });
    test('at least 2 characters', () {
      expect(
        PatientValidators.name('a')?.messageKey,
        'patients.validation.name_too_short',
      );
      expect(PatientValidators.name('ab'), isNull);
    });
    test('at most 120 characters', () {
      expect(PatientValidators.name('a' * 120), isNull);
      expect(
        PatientValidators.name('a' * 121)?.messageKey,
        'patients.validation.name_too_long',
      );
    });
    test('extra spaces are collapsed', () {
      expect(PatientValidators.tidyName('  Mona   Ali '), 'Mona Ali');
    });
    test(
      'failure names the field',
      () => expect(PatientValidators.name('')?.field, 'name'),
    );
  });

  test('phone must parse', () {
    expect(PatientValidators.phone('01012345678'), isNull);
    expect(
      PatientValidators.phone('123')?.messageKey,
      'patients.validation.phone_invalid',
    );
  });

  test('second phone: optional, valid, different from the first', () {
    expect(PatientValidators.phone2(null, '01012345678'), isNull);
    expect(PatientValidators.phone2(' ', '01012345678'), isNull);
    expect(
      PatientValidators.phone2('12', '01012345678')?.messageKey,
      'patients.validation.phone2_invalid',
    );
    expect(
      PatientValidators.phone2('+201012345678', '01012345678')?.messageKey,
      'patients.validation.phone2_same',
    );
    expect(PatientValidators.phone2('01112345678', '01012345678'), isNull);
  });

  test('birth date: not in the future, not more than 120 years ago', () {
    expect(PatientValidators.birthDate(null, now), isNull);
    expect(
      PatientValidators.birthDate(DateTime.utc(2026, 11, 11), now),
      isNull,
    );
    expect(
      PatientValidators.birthDate(DateTime.utc(2026, 11, 12), now)?.messageKey,
      'patients.validation.birth_date_future',
    );
    expect(
      PatientValidators.birthDate(DateTime.utc(1906, 11, 10), now)?.messageKey,
      'patients.validation.birth_date_too_old',
    );
  });

  test('age: whole number 0 to 120', () {
    expect(PatientValidators.age(0), isNull);
    expect(PatientValidators.age(120), isNull);
    expect(
      PatientValidators.age(-1)?.messageKey,
      'patients.validation.age_invalid',
    );
    expect(
      PatientValidators.age(121)?.messageKey,
      'patients.validation.age_invalid',
    );
  });

  test('area up to 80, notes up to 2,000', () {
    expect(PatientValidators.area('a' * 80), isNull);
    expect(PatientValidators.area('a' * 81), isNotNull);
    expect(PatientValidators.notes('a' * 2000), isNull);
    expect(PatientValidators.notes('a' * 2001), isNotNull);
  });
}
