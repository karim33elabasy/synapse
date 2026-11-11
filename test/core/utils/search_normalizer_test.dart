import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/utils/search_normalizer.dart';

void main() {
  const Map<String, String> cases = <String, String>{
    'أحمد': 'احمد',
    'إحمد': 'احمد',
    'آحمد': 'احمد',
    'ٱحمد': 'احمد',
    'فاطمة': 'فاطمه',
    'مصطفى': 'مصطفي',
    'مؤمن': 'مومن',
    'رائد': 'رايد',
    'مُحَمَّد': 'محمد',
    'محـــمد': 'محمد',
    '  Ahmed   ALI ': 'ahmed ali',
    '٠١٠': '010',
    '۰۱۰': '010',
  };

  cases.forEach((String input, String expected) {
    test('"$input" -> "$expected"', () {
      expect(SearchNormalizer.normalize(input), expected);
    });
  });

  test('search text holds name, phone digits in both forms, and code', () {
    final String s = SearchNormalizer.buildSearchText(
      fullName: 'أحمد مصطفى',
      code: 'LOC-A-000012',
      phones: <String?>['+201012345678', null],
    );
    expect(s, 'احمد مصطفي 201012345678 01012345678 loc-a-000012');
  });
}
