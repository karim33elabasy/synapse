import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/utils/app_format.dart';

void main() {
  group('AppFormat.withHijri', () {
    test('one line when hijri is off', () {
      expect(AppFormat.withHijri(DateTime(2026, 11, 11), 'en', hijri: false), <String>[
        '11 Nov 2026',
      ]);
    });
    test('two lines with Western digits when hijri is on', () {
      final List<String> l = AppFormat.withHijri(DateTime(2026, 11, 11), 'ar', hijri: true);
      expect(l, hasLength(2));
      expect(RegExp('[٠-٩]').hasMatch(l.join()), isFalse);
      expect(l[1], matches(RegExp(r'^\d{1,2} .+ 14\d\d$')));
    });
  });
}
