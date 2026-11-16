import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/licence/domain/licence_text.dart';

void main() {
  test('English', () {
    expect(LicenceText.days(1, 'en'), '1 day');
    expect(LicenceText.days(2, 'en'), '2 days');
    expect(LicenceText.days(0, 'en'), '0 days');
  });

  test('Arabic CLDR plurals with Western digits', () {
    const Map<int, String> want = <int, String>{
      0: '0 يوم',
      1: 'يوم واحد',
      2: 'يومان',
      3: '3 أيام',
      10: '10 أيام',
      11: '11 يومًا',
      99: '99 يومًا',
      100: '100 يوم',
      101: '101 يوم',
      102: '102 يوم',
      103: '103 أيام',
      111: '111 يومًا',
    };
    want.forEach((int n, String text) => expect(LicenceText.days(n, 'ar'), text, reason: '$n'));
    expect(LicenceText.days(5, 'ar-EG'), '5 أيام');
  });
}
