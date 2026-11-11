import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/utils/age_util.dart';

void main() {
  final DateTime now = DateTime.utc(2026, 11, 11);

  test('an age becomes 1 July of (year - age)', () {
    expect(AgeUtil.birthDateFromAge(34, now), DateTime.utc(1992, 7));
    expect(AgeUtil.birthDateFromAge(0, now), DateTime.utc(2026, 7));
  });

  test('age is correct before and after the birthday', () {
    expect(AgeUtil.ageFrom(DateTime.utc(1990, 11, 11), now), 36);
    expect(AgeUtil.ageFrom(DateTime.utc(1990, 11, 12), now), 35);
    expect(AgeUtil.ageFrom(DateTime.utc(1992, 7), now), 34);
  });

  test('date text round-trips', () {
    expect(AgeUtil.toDateText(DateTime.utc(1992, 7)), '1992-07-01');
    expect(AgeUtil.parseDateText('1992-07-01'), DateTime.utc(1992, 7));
    expect(AgeUtil.parseDateText(null), isNull);
    expect(AgeUtil.parseDateText('nonsense'), isNull);
  });
}
