import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/region/denominations.dart';

void main() {
  test('an Egyptian drawer: 3 x 200 + 1 x 50 + 2 x 0.25 = 650.50', () {
    expect(Denominations.total(<int, int>{20000: 3, 5000: 1, 25: 2}), 65050);
    expect(Denominations.forCurrency('EGP').first, 20000);
  });

  test('Kuwaiti coins keep three decimals: 0.005 is 5 minor units', () {
    expect(Denominations.forCurrency('KWD'), contains(5));
    expect(Denominations.total(<int, int>{5: 7, 250: 2}), 535);
    expect(Denominations.forCurrency('KWD', hidden: <int>{5}), isNot(contains(5)));
  });
}
