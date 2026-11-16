import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/currency/minor_units.dart';

void main() {
  test('two-digit and three-digit currencies', () {
    expect(minorUnitsFor('EGP'), 2);
    expect(minorUnitsFor('kwd'), 3);
    expect(formatMinor(1050, 'EGP'), '10.50');
    expect(formatMinor(1050, 'KWD'), '1.050');
    expect(formatMinor(-5, 'EGP'), '-0.05');
  });
}
