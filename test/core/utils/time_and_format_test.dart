import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/money_format.dart';
import 'package:synapse/core/utils/time_input.dart';

void main() {
  group('time input (specs/003 research R3)', () {
    test('24-hour and 12-hour text read to minutes since midnight', () {
      expect(TimeInput.parse('17:00'), 17 * 60);
      expect(TimeInput.parse('5:00 pm'), 17 * 60);
      expect(TimeInput.parse('5:00 م'), 17 * 60);
      expect(TimeInput.parse('12:00 am'), 0);
      expect(TimeInput.parse('12:00 pm'), 12 * 60);
      expect(TimeInput.parse('٥:٠٠ م'), 17 * 60);
    });
    test('minutes round to the nearest five', () {
      expect(TimeInput.parse('17:02'), 17 * 60);
      expect(TimeInput.parse('17:03'), 17 * 60 + 5);
      expect(TimeInput.parse('23:58'), 0, reason: 'wraps past midnight');
    });
    test('text that is not a time is refused', () {
      expect(TimeInput.parse('25:00'), isNull);
      expect(TimeInput.parse('13:00 pm'), isNull);
      expect(TimeInput.parse('17:60'), isNull);
      expect(TimeInput.parse('abc'), isNull);
    });
    test('the clock text uses 12 hours and the marker', () {
      expect(TimeInput.clock(17 * 60, amLabel: 'am', pmLabel: 'pm'), '5:00 pm');
      expect(TimeInput.clock(0, amLabel: 'ص', pmLabel: 'م'), '12:00 ص');
      expect(TimeInput.clock(12 * 60 + 30, amLabel: 'am', pmLabel: 'pm'), '12:30 pm');
    });
  });

  group('money text (specs/003 T034)', () {
    test('amounts keep exactly the currency decimals and group thousands', () {
      expect(MoneyFormat.amount(Money(2500000, CurrencyCode.of('EGP'))), '25,000.00');
      expect(MoneyFormat.amount(Money(12250, CurrencyCode.of('KWD'))), '12.250');
      expect(MoneyFormat.amount(Money(5, CurrencyCode.of('EGP'))), '0.05');
    });
    test('the plain form is what a field shows for typing again', () {
      expect(MoneyFormat.plain(Money(25000, CurrencyCode.of('EGP'))), '250.00');
      expect(MoneyFormat.plain(Money(12250, CurrencyCode.of('KWD'))), '12.250');
    });
  });
}
