/// The notes and coins a clinic counts per currency, in minor units, largest first (specs/006 research R4).
/// It is data, not a country rule: a currency without an entry falls back to the generic two-decimal set.
abstract class Denominations {
  static const Map<String, List<int>> _byCurrency = <String, List<int>>{
    // 2 decimals: 100 minor = 1.00
    'EGP': <int>[20000, 10000, 5000, 2000, 1000, 500, 100, 50, 25],
    'SAR': <int>[50000, 20000, 10000, 5000, 2000, 1000, 500, 100, 50, 25],
    'AED': <int>[100000, 50000, 20000, 10000, 5000, 2000, 1000, 500, 100, 50, 25],
    'QAR': <int>[50000, 10000, 5000, 1000, 500, 100, 50, 25],
    // 3 decimals: 1000 minor = 1.000
    'KWD': <int>[20000, 10000, 5000, 1000, 500, 250, 100, 50, 20, 10, 5],
    'BHD': <int>[20000, 10000, 5000, 1000, 500, 100, 50, 25, 10, 5],
    'OMR': <int>[50000, 20000, 10000, 5000, 1000, 500, 100, 50, 25, 10, 5],
  };

  static const List<int> _generic = <int>[10000, 5000, 2000, 1000, 500, 100, 50, 25];

  /// The notes and coins of [currency] (minor units, largest first).
  static List<int> forCurrency(String currency, {Set<int> hidden = const <int>{}}) {
    final List<int> all = _byCurrency[currency.trim().toUpperCase()] ?? _generic;
    return all.where((int d) => !hidden.contains(d)).toList(growable: false);
  }

  /// The total of a count: sum of denomination × number of pieces (minor units).
  static int total(Map<int, int> counts) {
    int sum = 0;
    counts.forEach((int denomination, int pieces) {
      if (pieces > 0) {
        sum += denomination * pieces;
      }
    });
    return sum;
  }
}
