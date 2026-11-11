import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/utils/phone_util.dart';

void main() {
  for (final String input in <String>[
    '01012345678',
    '+20 101 234 5678',
    '0020 1012345678',
    '٠١٠١٢٣٤٥٦٧٨',
    ' 010-1234-5678 ',
  ]) {
    test('"$input" is the same Egyptian number', () {
      expect(PhoneUtil.parse(input)?.e164, '+201012345678');
    });
  }

  test('a Saudi mobile typed with its country code is accepted', () {
    expect(PhoneUtil.parse('+966 50 123 4567')?.e164, '+966501234567');
  });

  test('an Egyptian landline is accepted', () {
    expect(PhoneUtil.parse('0223456789'), isNotNull);
  });

  for (final String input in <String>[
    '12345',
    'abc',
    '',
    '   ',
    '0101234',
    '010123456789012345',
  ]) {
    test('"$input" is refused', () => expect(PhoneUtil.parse(input), isNull));
  }

  test(
    'Egyptian numbers display in national form, others in international form',
    () {
      expect(PhoneUtil.parse('+201012345678')!.national, startsWith('010'));
      expect(PhoneUtil.parse('+966501234567')!.national, startsWith('+966'));
    },
  );
}
