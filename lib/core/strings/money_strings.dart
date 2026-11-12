/// Keys for money (`money.*`): the symbols of the currencies the clinic may use.
abstract class MoneyStrings {
  static const String symbolEgp = 'money.symbol.EGP';
  static const String symbolSar = 'money.symbol.SAR';
  static const String symbolAed = 'money.symbol.AED';
  static const String symbolQar = 'money.symbol.QAR';
  static const String symbolKwd = 'money.symbol.KWD';
  static const String symbolBhd = 'money.symbol.BHD';
  static const String symbolOmr = 'money.symbol.OMR';

  /// The key of a currency's symbol. Currencies without one are shown by their code.
  static String? symbolKey(String code) => switch (code) {
    'EGP' => symbolEgp,
    'SAR' => symbolSar,
    'AED' => symbolAed,
    'QAR' => symbolQar,
    'KWD' => symbolKwd,
    'BHD' => symbolBhd,
    'OMR' => symbolOmr,
    _ => null,
  };
}
