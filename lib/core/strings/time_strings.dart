/// Keys for times and days (`time.*`): the 12-hour markers and the short weekday names.
abstract class TimeStrings {
  static const String am = 'time.am';
  static const String pm = 'time.pm';
  static const String invalid = 'time.invalid';
  static const String weekdayMon = 'time.weekday.1';
  static const String weekdayTue = 'time.weekday.2';
  static const String weekdayWed = 'time.weekday.3';
  static const String weekdayThu = 'time.weekday.4';
  static const String weekdayFri = 'time.weekday.5';
  static const String weekdaySat = 'time.weekday.6';
  static const String weekdaySun = 'time.weekday.7';

  /// Short weekday name for an ISO weekday (1 = Monday … 7 = Sunday).
  static String weekday(int isoWeekday) => switch (isoWeekday) {
    1 => weekdayMon,
    2 => weekdayTue,
    3 => weekdayWed,
    4 => weekdayThu,
    5 => weekdayFri,
    6 => weekdaySat,
    _ => weekdaySun,
  };
}
