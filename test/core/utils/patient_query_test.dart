import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/utils/patient_query.dart';
import 'package:synapse/core/utils/phone_util.dart';

// Review A item 1: the search text prefills "New patient" the same way everywhere, and the phone
// example follows the clinic's country.
void main() {
  test('digits are a phone, with Arabic-Indic digits converted and spaces dropped', () {
    expect(PatientQuery.of('0100 123 4567').phone, '01001234567');
    expect(PatientQuery.of('٠١٠٠١٢٣٤٥٦٧').phone, '01001234567');
    expect(PatientQuery.of('+966 5 1234 5678').phone, '+966512345678');
    expect(PatientQuery.of('0100').phone, '0100');
    expect(PatientQuery.of('0100').name, isNull);
  });

  test('words are a name', () {
    const String name = 'منى أحمد';
    expect(PatientQuery.of(name).name, name);
    expect(PatientQuery.of(name).phone, isNull);
  });

  test('a name followed by a phone fills both', () {
    final PatientQuery q = PatientQuery.of('Mona 01001234567');
    expect(q.name, 'Mona');
    expect(q.phone, '01001234567');
  });

  test('invisible direction marks are dropped; empty text prefills nothing', () {
    expect(PatientQuery.of('‏01001234567').phone, '01001234567');
    expect(PatientQuery.of('  ').isEmpty, isTrue);
  });

  test('the phone example comes from the clinic country', () {
    expect(PhoneUtil.example(region: 'EG'), '010 0123 4567');
    expect(PhoneUtil.example(region: 'SA'), '0512345678');
    expect(PhoneUtil.example(region: 'ZZ'), '');
    expect(PhoneUtil.parse(PhoneUtil.example(region: 'SA'), defaultRegion: 'SA'), isNotNull);
  });
}
