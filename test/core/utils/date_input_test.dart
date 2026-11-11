import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/utils/date_input.dart';

void main() {
  test('accepts day/month/year with several separators and Arabic-Indic digits', () {
    expect(DateInput.parse('5/3/1992'), DateTime.utc(1992, 3, 5));
    expect(DateInput.parse('05-03-1992'), DateTime.utc(1992, 3, 5));
    expect(DateInput.parse('5.3.1992'), DateTime.utc(1992, 3, 5));
    expect(DateInput.parse('٥/٣/١٩٩٢'), DateTime.utc(1992, 3, 5));
  });

  test('refuses impossible or unfinished dates', () {
    expect(DateInput.parse('31/2/1992'), isNull);
    expect(DateInput.parse('5/13/1992'), isNull);
    expect(DateInput.parse('5/3/92'), isNull);
    expect(DateInput.parse('hello'), isNull);
    expect(DateInput.parse(''), isNull);
  });

  test('format round-trips', () {
    expect(DateInput.parse(DateInput.format(DateTime.utc(1992, 3, 5))), DateTime.utc(1992, 3, 5));
  });
}
