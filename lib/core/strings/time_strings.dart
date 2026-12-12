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
  static const String pickDate = 'time.pick_date';
  static const String pickTime = 'time.pick_time';
  static const String today = 'time.today';
  static const String prevMonth = 'time.prev_month';
  static const String nextMonth = 'time.next_month';
  static const String partMorning = 'time.part.morning';
  static const String partAfternoon = 'time.part.afternoon';
  static const String partEvening = 'time.part.evening';
  static const String partNight = 'time.part.night';
  static const String hour = 'time.hour';
  static const String minute = 'time.minute';
  static const String amLong = 'time.am_long';
  static const String pmLong = 'time.pm_long';
  static const String pickThis = 'time.pick_this';
  static const String readAs = 'time.read_as';
  static const String suggestStart = 'time.suggest.start';
  static const String suggestEnd = 'time.suggest.end';
  static const String suggestNow = 'time.suggest.now';
  static const String unitSecond = 'time.unit.second';
  static const String unitMinute = 'time.unit.minute';
  static const String unitHour = 'time.unit.hour';
  static const String unitDay = 'time.unit.day';
  static const String unitMonth = 'time.unit.month';
}
