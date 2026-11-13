/// `CAI-A-I000123` (invoice) and `CAI-A-R000123` (receipt): branch code, PC code, kind letter and a
/// six-digit serial, so two PCs never repeat a number (research R3).
abstract class MoneyNumber {
  static String invoice(String branchCode, String deviceCode, int serial) =>
      _format(branchCode, deviceCode, 'I', serial);

  static String receipt(String branchCode, String deviceCode, int serial) =>
      _format(branchCode, deviceCode, 'R', serial);

  static String prefix(String branchCode, String deviceCode, String kind) =>
      '$branchCode-$deviceCode-$kind';

  /// The serial of [number] when it belongs to this branch, PC and kind; otherwise null.
  static int? parseSerial(String number, String branchCode, String deviceCode, String kind) {
    final String p = prefix(branchCode, deviceCode, kind);
    if (!number.startsWith(p)) {
      return null;
    }
    return int.tryParse(number.substring(p.length));
  }

  static String _format(String branchCode, String deviceCode, String kind, int serial) =>
      '${prefix(branchCode, deviceCode, kind)}${serial.toString().padLeft(6, '0')}';
}
