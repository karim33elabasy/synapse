import 'package:dartz/dartz.dart';
import 'package:synapse/core/strings/catalog_strings.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';

/// Reads a price typed by a person (specs/003 T006). Left = a translation key.
///
/// Accepts Western and Arabic-Indic digits, a decimal point `.` or `٫` (or a comma when it is the
/// only separator and not followed by three digits), spaces and thousands separators, and a
/// currency word or symbol before or after the number (`ج.م 250`, `12.250 د.ك`). Exactly one
/// number must be present; a minus sign right before it makes it negative.
abstract class MoneyInput {
  static final RegExp _number = RegExp(r'\d[\d.,]*');

  static Either<String, Money> parse(String text, CurrencyCode currency) {
    final String cleaned = _digitsOnly(text);
    final List<RegExpMatch> runs = _number.allMatches(cleaned).toList();
    if (runs.length != 1) {
      return const Left<String, Money>(CatalogStrings.priceInvalid);
    }
    final RegExpMatch run = runs.single;
    final bool negative = cleaned.substring(0, run.start).endsWith('-');
    // A separator left dangling at the end (`250.`) is not a decimal part.
    final String numeric = run.group(0)!.replaceFirst(RegExp(r'[.,]+$'), '');
    final String? normalised = _splitNumber(numeric);
    if (normalised == null || !RegExp(r'^\d+(\.\d*)?$').hasMatch(normalised)) {
      return const Left<String, Money>(CatalogStrings.priceInvalid);
    }
    final List<String> parts = normalised.split('.');
    final String whole = parts[0];
    final String fraction = parts.length == 2 ? parts[1] : '';
    if (fraction.length > currency.exponent) {
      return const Left<String, Money>(CatalogStrings.priceDecimals);
    }
    final int? wholeValue = int.tryParse(whole);
    if (wholeValue == null || wholeValue > currency.ceilingMinor ~/ currency.scale) {
      return const Left<String, Money>(CatalogStrings.priceTooHigh);
    }
    final int fractionValue = fraction.isEmpty
        ? 0
        : int.parse(fraction.padRight(currency.exponent, '0'));
    final int minor = wholeValue * currency.scale + fractionValue;
    if (minor > currency.ceilingMinor) {
      return const Left<String, Money>(CatalogStrings.priceTooHigh);
    }
    if (negative && minor != 0) {
      return const Left<String, Money>(CatalogStrings.priceNegative);
    }
    return Right<String, Money>(Money(minor, currency));
  }

  /// Western digits; Arabic decimal separator to `.`; spaces removed; other letters kept for the
  /// caller to drop.
  static String _digitsOnly(String input) {
    final StringBuffer out = StringBuffer();
    for (final int rune in input.runes) {
      if (rune >= 0x0660 && rune <= 0x0669) {
        out.writeCharCode(0x30 + rune - 0x0660);
      } else if (rune >= 0x06F0 && rune <= 0x06F9) {
        out.writeCharCode(0x30 + rune - 0x06F0);
      } else if (rune == 0x066B) {
        out.write('.');
      } else if (rune == 0x066C || rune == 0x060C) {
        out.write(',');
      } else {
        out.writeCharCode(rune);
      }
    }
    return out.toString().replaceAll(RegExp(r'\s'), '');
  }

  /// Decides which separator, if any, is the decimal point. More than one separator kind, or a
  /// separator repeated, means thousands grouping. A single `,` followed by exactly three digits is
  /// grouping too (`1,250`); a single `.` is the decimal point (`12.250` for dinars).
  static String? _splitNumber(String digits) {
    final bool hasDot = digits.contains('.');
    final bool hasComma = digits.contains(',');
    if (hasDot && hasComma) {
      final int lastDot = digits.lastIndexOf('.');
      final int lastComma = digits.lastIndexOf(',');
      final String decimalSep = lastDot > lastComma ? '.' : ',';
      final String groupSep = decimalSep == '.' ? ',' : '.';
      return digits.replaceAll(groupSep, '').replaceAll(decimalSep, '.');
    }
    if (hasComma) {
      final int count = ','.allMatches(digits).length;
      final int lastIndex = digits.lastIndexOf(',');
      final int after = digits.length - lastIndex - 1;
      if (count > 1 || after == 3) {
        return digits.replaceAll(',', '');
      }
      return digits.replaceAll(',', '.');
    }
    if (hasDot) {
      final int count = '.'.allMatches(digits).length;
      if (count > 1) {
        // 1.250.000: dots repeated are grouping, so every group after the first has 3 digits.
        final List<String> groups = digits.split('.');
        if (groups.skip(1).any((String g) => g.length != 3)) {
          return null;
        }
        return groups.join();
      }
    }
    return digits;
  }
}
