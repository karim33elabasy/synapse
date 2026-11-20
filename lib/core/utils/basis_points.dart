/// Percents typed and shown as text, kept as basis points (40% = 4000, 12.5% = 1250). Never a
/// double in storage (specs/015 R12).
abstract final class BasisPoints {
  /// "40", "12.5", "12,5" or "٤٠" → basis points; null when it is not a percent (0–[maxBp]).
  static int? parse(String text, {int maxBp = 10000}) {
    const String arabic = '٠١٢٣٤٥٦٧٨٩';
    final StringBuffer b = StringBuffer();
    for (final int r in text.trim().runes) {
      final String ch = String.fromCharCode(r);
      final int i = arabic.indexOf(ch);
      b.write(i >= 0 ? '$i' : (ch == ',' || ch == '٫' ? '.' : ch));
    }
    final String s = b.toString().replaceAll('%', '').trim();
    final RegExpMatch? m = RegExp(r'^(\d{1,3})(?:\.(\d{1,2}))?$').firstMatch(s);
    if (m == null) {
      return null;
    }
    final int whole = int.parse(m.group(1)!);
    final String frac = (m.group(2) ?? '').padRight(2, '0');
    final int bp = whole * 100 + int.parse(frac);
    return bp > maxBp ? null : bp;
  }

  /// 4000 → "40", 1250 → "12.5", 1205 → "12.05".
  static String format(int bp) {
    final int whole = bp ~/ 100;
    final int frac = bp.abs() % 100;
    if (frac == 0) {
      return '$whole';
    }
    final String f = frac.toString().padLeft(2, '0');
    return '$whole.${f.endsWith('0') ? f.substring(0, 1) : f}';
  }
}
