import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/strings/catalog_strings.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/money_input.dart';

void main() {
  final CurrencyCode egp = CurrencyCode.of('EGP');
  final CurrencyCode kwd = CurrencyCode.of('KWD');

  String left(Either<String, Money> e) => e.fold((String k) => k, (_) => 'RIGHT');
  int minor(Either<String, Money> e) => e.fold((_) => -1, (Money m) => m.minor);

  group('money input (T006, T007)', () {
    test('a currency symbol before or after the number is ignored, its dots too', () {
      expect(minor(MoneyInput.parse('12.250 د.ك', kwd)), 12250);
      expect(minor(MoneyInput.parse('د.ك 12.250', kwd)), 12250);
      expect(minor(MoneyInput.parse('ج.م 250', egp)), 25000);
      expect(minor(MoneyInput.parse('250 ج.م', egp)), 25000);
    });

    test('one number only; a minus before it is negative', () {
      String? error(Either<String, Money> e) => e.fold((String k) => k, (_) => null);
      expect(error(MoneyInput.parse('EGP -5', egp)), CatalogStrings.priceNegative);
      expect(error(MoneyInput.parse('5-3', egp)), CatalogStrings.priceInvalid);
      expect(error(MoneyInput.parse('12 abc 5', egp)), CatalogStrings.priceInvalid);
      expect(error(MoneyInput.parse('1.250.5', egp)), CatalogStrings.priceInvalid);
      expect(minor(MoneyInput.parse('1.250.000', egp)), -1, reason: 'above the 1,000,000 ceiling');
      expect(minor(MoneyInput.parse('250.000.5', egp)), -1);
    });

    test('whole and decimal amounts in EGP', () {
      expect(minor(MoneyInput.parse('250', egp)), 25000);
      expect(minor(MoneyInput.parse('250.5', egp)), 25050);
      expect(minor(MoneyInput.parse('1,250.50', egp)), 125050);
    });
    test('Arabic-Indic digits and the Arabic decimal separator', () {
      expect(minor(MoneyInput.parse('٢٥٠', egp)), 25000);
      expect(minor(MoneyInput.parse('٢٥٠٫٥', egp)), 25050);
    });
    test('a currency word after the number is ignored', () {
      expect(minor(MoneyInput.parse('250 جنيه', egp)), 25000);
    });
    test('dinars keep three decimals', () {
      expect(minor(MoneyInput.parse('12.250', kwd)), 12250);
      expect(left(MoneyInput.parse('12.2505', kwd)), CatalogStrings.priceDecimals);
    });
    test('negative, not a number, and too high are refused with their keys', () {
      expect(left(MoneyInput.parse('-5', egp)), CatalogStrings.priceNegative);
      expect(left(MoneyInput.parse('abc', egp)), CatalogStrings.priceInvalid);
      expect(left(MoneyInput.parse('', egp)), CatalogStrings.priceInvalid);
      expect(left(MoneyInput.parse('1000001', egp)), CatalogStrings.priceTooHigh);
      expect(minor(MoneyInput.parse('1000000', egp)), 100000000, reason: 'the ceiling itself');
    });
  });

  group('money arithmetic (T004, T005, T007)', () {
    test('percent rounds half up to five', () {
      expect(Money(23300, egp).percent(10, RoundingStep.five).minor, 25500);
    });
    test('percent without rounding keeps the exact minor unit', () {
      expect(Money(23300, egp).percent(10, RoundingStep.none).minor, 25630);
    });
    test('dinars with no rounding keep three decimals', () {
      final Money k = Money(12250, kwd).percent(10, RoundingStep.none);
      expect(k.minor, 13475);
      expect(k.currency, kwd);
    });
    test('addition and subtraction need one currency', () {
      expect((Money(100, egp) + Money(50, egp)).minor, 150);
      expect((Money(100, egp) - Money(30, egp)).minor, 70);
      expect(() => Money(1, egp) + Money(1, kwd), throwsArgumentError);
    });
    test('zero check', () {
      expect(const Money(0, CurrencyCode('EGP', 2)).isZero, isTrue);
    });
  });
}
