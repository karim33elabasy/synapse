import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/utils/phone_util.dart';

void main() {
  // Same 12 rows as the SQL contact_search_text test (specs/009 SC §3).
  const List<(String, List<String>)> rows = <(String, List<String>)>[
    ('+201001234567', <String>['01001234567', '1001234567']),
    ('+201201234567', <String>['01201234567', '1201234567']),
    ('+966512345678', <String>['0512345678', '512345678']),
    ('+971501234567', <String>['0501234567', '501234567']),
    ('+96550123456', <String>['50123456']),
    ('+962791234567', <String>['0791234567', '791234567']),
    ('+442071838750', <String>[]),
    ('+20', <String>[]),
    ('', <String>[]),
    ('01001234567', <String>[]),
    (' +201001234567 ', <String>['01001234567', '1001234567']),
    ('+9665', <String>['05', '5']),
  ];

  for (final (String input, List<String> want) in rows) {
    test('localForms("$input")', () {
      expect(PhoneUtil.localForms(input), want);
    });
  }
}
