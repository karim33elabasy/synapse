import 'package:equatable/equatable.dart';
import 'package:synapse/core/utils/currency_code.dart';

/// Whole steps a percent change is rounded to, in main units (specs/003 bulk change).
enum RoundingStep {
  none(0),
  one(1),
  five(5),
  ten(10),
  fifty(50);

  const RoundingStep(this.mainUnits);

  /// The step in main units; 0 for [none] (no rounding).
  final int mainUnits;
}

/// An amount of money in minor units (piastres, fils) of one currency. Never a double.
class Money extends Equatable {
  const Money(this.minor, this.currency);

  final int minor;
  final CurrencyCode currency;

  bool get isZero => minor == 0;

  Money operator +(Money other) {
    _sameCurrency(other);
    return Money(minor + other.minor, currency);
  }

  Money operator -(Money other) {
    _sameCurrency(other);
    return Money(minor - other.minor, currency);
  }

  /// This amount changed by [p] percent (negative lowers it). Half up to the minor unit; then, when
  /// [step] is not none, half up to the nearest step of the main unit.
  Money percent(double p, RoundingStep step) {
    final double raw = minor * (100 + p) / 100;
    int result = _halfUp(raw);
    if (step != RoundingStep.none) {
      final int unit = step.mainUnits * currency.scale;
      final int steps = _halfUp(result / unit);
      result = steps * unit;
    }
    return Money(result, currency);
  }

  void _sameCurrency(Money other) {
    if (other.currency != currency) {
      throw ArgumentError('different currencies: ${currency.code} and ${other.currency.code}');
    }
  }

  /// Rounds half away from zero for the values that appear here (prices are not negative).
  static int _halfUp(double v) => v >= 0 ? (v + 0.5).floor() : -((-v + 0.5).floor());

  @override
  List<Object?> get props => <Object?>[minor, currency];
}
