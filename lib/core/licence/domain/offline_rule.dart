/// How long this PC may work without contacting the server (FR-003a, FR-012).
abstract class OfflineRule {
  static const int warnFromDay = 10;
  static const int limitDays = 14;

  /// Read-only once offline days pass 14, from the next clinic day: never mid-day.
  static bool readOnly(int offlineDays, DateTime? firstOverDay, DateTime today) {
    if (offlineDays <= limitDays || firstOverDay == null) {
      return false;
    }
    return today.isAfter(firstOverDay);
  }

  /// A warning on days 10 to 14.
  static bool warn(int offlineDays) => offlineDays >= warnFromDay && offlineDays <= limitDays;

  /// Days left to connect, for the warning strip.
  static int daysLeft(int offlineDays) {
    final int left = limitDays - offlineDays;
    return left < 0 ? 0 : left;
  }
}
