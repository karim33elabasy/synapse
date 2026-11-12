import 'package:equatable/equatable.dart';

/// An ISO-style currency of the clinic: how many decimals its amounts keep (specs/003 research).
class CurrencyCode extends Equatable {
  const CurrencyCode(this.code, this.exponent);

  /// The currency for [code]. Unknown codes keep two decimals.
  factory CurrencyCode.of(String code) {
    final String c = code.trim().toUpperCase();
    return CurrencyCode(c, _exponents[c] ?? 2);
  }

  static const Map<String, int> _exponents = <String, int>{
    'EGP': 2,
    'SAR': 2,
    'AED': 2,
    'QAR': 2,
    'USD': 2,
    'EUR': 2,
    'KWD': 3,
    'BHD': 3,
    'OMR': 3,
    'JOD': 3,
  };

  final String code;

  /// Decimals kept: 2 for most currencies, 3 for the Gulf dinars and the rial.
  final int exponent;

  /// The largest amount a price may hold: 1,000,000 main units, in minor units.
  int get ceilingMinor {
    int v = 1000000;
    for (int i = 0; i < exponent; i++) {
      v *= 10;
    }
    return v;
  }

  /// Minor units per main unit (100 for two decimals, 1000 for three).
  int get scale {
    int v = 1;
    for (int i = 0; i < exponent; i++) {
      v *= 10;
    }
    return v;
  }

  @override
  List<Object?> get props => <Object?>[code, exponent];
}
