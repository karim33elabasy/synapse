/// Decimal places of a currency's minor unit. A currency not listed has two (checked: no existing
/// helper in lib/core/region; Denominations only holds notes and coins).
int minorUnitsFor(String currency) {
  switch (currency.trim().toUpperCase()) {
    case 'KWD':
    case 'BHD':
    case 'OMR':
    case 'JOD':
      return 3;
    default:
      return 2;
  }
}

/// [minor] shown with the right decimals, e.g. 1050 EGP → "10.50", 1050 KWD → "1.050".
String formatMinor(int minor, String currency) {
  final int digits = minorUnitsFor(currency);
  int unit = 1;
  for (int i = 0; i < digits; i++) {
    unit *= 10;
  }
  final int abs = minor.abs();
  final String frac = (abs % unit).toString().padLeft(digits, '0');
  return '${minor < 0 ? '-' : ''}${abs ~/ unit}.$frac';
}
