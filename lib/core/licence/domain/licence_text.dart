/// Counts of days in words, with Arabic plural rules (CLDR) and Western digits.
abstract class LicenceText {
  static String days(int n, String locale) {
    final int v = n < 0 ? 0 : n;
    if (locale.startsWith('ar')) {
      return _arabic(v);
    }
    return v == 1 ? '1 day' : '$v days';
  }

  static String _arabic(int n) {
    if (n == 1) {
      return 'يوم واحد';
    }
    if (n == 2) {
      return 'يومان';
    }
    final int m = n % 100;
    if (m >= 3 && m <= 10) {
      return '$n أيام';
    }
    if (m >= 11) {
      return '$n يومًا';
    }
    return '$n يوم';
  }
}
