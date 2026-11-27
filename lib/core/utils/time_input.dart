import 'package:synapse/core/utils/search_normalizer.dart';

/// Times of day as minutes since midnight, typed and shown the way the clinic reads them
/// (specs/003 research R3): five-minute steps, 12-hour with a marker, Arabic-Indic digits allowed.
abstract class TimeInput {
  static const int minutesPerDay = 24 * 60;

  /// Minutes since midnight for a typed time (`17:00`, `5:30 pm`, `٥:٣٠ م`), rounded to the nearest
  /// five minutes. Null when the text is not a time.
  static int? parse(String text) {
    final String s = SearchNormalizer.westernDigits(text).trim().toLowerCase().replaceAll('٫', '.');
    final RegExp pattern = RegExp(r'^(\d{1,2})[:.](\d{2})\s*(am|pm|ص|م)?$');
    final RegExpMatch? m = pattern.firstMatch(s);
    if (m == null) {
      return null;
    }
    final int hours = int.parse(m.group(1)!);
    final int minutes = int.parse(m.group(2)!);
    final String? marker = m.group(3);
    if (minutes > 59) {
      return null;
    }
    int hour = hours;
    if (marker != null) {
      if (hours < 1 || hours > 12) {
        return null;
      }
      final bool afternoon = marker == 'pm' || marker == 'م';
      hour = hours % 12 + (afternoon ? 12 : 0);
    } else if (hours > 23) {
      return null;
    }
    final int total = hour * 60 + minutes;
    final int rounded = ((total + 2) ~/ 5) * 5;
    return rounded % minutesPerDay;
  }

  /// The hours the clinic usually works (minutes since midnight; [end] may be past midnight, e.g. 1500 for
  /// 01:00): a bare «7» resolves to the 7 inside them. Set from the doctors' periods (`ClinicHoursWatcher`);
  /// until then a day clinic of 9:00 to 23:00.
  static ({int start, int end}) clinicHours = (start: 9 * 60, end: 23 * 60);

  /// A typed time the way reception types it (phase 2 time field): «7», «7م», «7 م», «730», «0730», «7:30»,
  /// «19», «1930», «19:30», «7.30», «٧ونص», «7 pm», «7 مساءً», Arabic-Indic digits. A bare hour 1–12 with no
  /// marker is placed inside [window] (else [clinicHours]); when both 7:00 and 19:00 fit, the one nearest
  /// [anchor] wins, else the evening one (Egyptian clinics mostly work evenings). Rounded to five minutes.
  /// Null when the text is not a time.
  static int? parseSmart(String text, {({int start, int end})? window, int? anchor}) {
    String s = SearchNormalizer.westernDigits(text).trim().toLowerCase().replaceAll('٫', '.');
    if (s.isEmpty) {
      return null;
    }
    bool? pm;
    int extra = 0;
    const List<(String, bool)> markers = <(String, bool)>[
      ('مساءً', true),
      ('مساء', true),
      ('بالليل', true),
      ('صباحًا', false),
      ('صباحا', false),
      ('الصبح', false),
      ('p.m.', true),
      ('a.m.', false),
      ('pm', true),
      ('am', false),
      ('م', true),
      ('ص', false),
      ('p', true),
      ('a', false),
    ];
    const List<(String, int)> fractions = <(String, int)>[('ونص', 30), ('وربع', 15)];
    // «7 ونص م», «7م ونص», «٧ونص»: the half / quarter words are read before the markers (ونص ends in ص).
    for (int round = 0; round < 2; round++) {
      for (final (String w, int add) in fractions) {
        if (extra == 0 && s.endsWith(w)) {
          extra = add;
          s = s.substring(0, s.length - w.length).trim();
        }
      }
      for (final (String m, bool isPm) in markers) {
        if (pm == null && s.endsWith(m)) {
          pm = isPm;
          s = s.substring(0, s.length - m.length).trim();
          break;
        }
      }
    }
    if (s.endsWith('و')) {
      s = s.substring(0, s.length - 1).trim();
    }
    s = s.replaceAll(' ', '');
    int hours;
    int minutes;
    final RegExpMatch? sep = RegExp(r'^(\d{1,2})[:.](\d{1,2})$').firstMatch(s);
    if (sep != null) {
      hours = int.parse(sep.group(1)!);
      minutes = int.parse(sep.group(2)!);
      if (sep.group(2)!.length == 1) {
        minutes *= 10;
      }
    } else if (RegExp(r'^\d{1,4}$').hasMatch(s)) {
      switch (s.length) {
        case 1:
        case 2:
          hours = int.parse(s);
          minutes = 0;
        case 3:
          hours = int.parse(s.substring(0, 1));
          minutes = int.parse(s.substring(1));
        default:
          hours = int.parse(s.substring(0, 2));
          minutes = int.parse(s.substring(2));
      }
    } else {
      return null;
    }
    minutes += extra;
    if (minutes > 59 || hours > 24) {
      return null;
    }
    int total;
    if (pm != null) {
      if (hours > 12) {
        if (!pm) {
          return null;
        }
        total = hours * 60 + minutes;
      } else {
        total = (hours % 12 + (pm ? 12 : 0)) * 60 + minutes;
      }
    } else if (hours == 0 || hours >= 13 || s.startsWith('0')) {
      // «19», «0730» and «00:30» say which half of the day they mean.
      total = (hours % 24) * 60 + minutes;
    } else {
      total = resolveHalf(
        (hours % 12) * 60 + minutes,
        window: window ?? clinicHours,
        anchor: anchor,
      );
    }
    final int rounded = ((total + 2) ~/ 5) * 5;
    return rounded % minutesPerDay;
  }

  /// Morning or evening for [amMinutes] (a time before noon): the one inside [window], else the nearest to it;
  /// both inside: the nearest to [anchor], else the evening one.
  static int resolveHalf(int amMinutes, {required ({int start, int end}) window, int? anchor}) {
    final int am = amMinutes % minutesPerDay;
    final int pm = (am + 12 * 60) % minutesPerDay;
    bool inside(int m) {
      final int start = window.start % minutesPerDay;
      final int length =
          ((window.end - window.start) % minutesPerDay + minutesPerDay) % minutesPerDay;
      final int off = (m - start + minutesPerDay) % minutesPerDay;
      return length == 0 || off <= length;
    }

    int distance(int a, int b) {
      final int d = (a - b).abs() % minutesPerDay;
      return d > minutesPerDay ~/ 2 ? minutesPerDay - d : d;
    }

    final bool amIn = inside(am);
    final bool pmIn = inside(pm);
    if (amIn != pmIn) {
      return amIn ? am : pm;
    }
    if (amIn && anchor != null) {
      return distance(am, anchor) < distance(pm, anchor) ? am : pm;
    }
    if (!amIn) {
      int toWindow(int m) => distance(m, window.start) < distance(m, window.end)
          ? distance(m, window.start)
          : distance(m, window.end);
      return toWindow(am) < toWindow(pm) ? am : pm;
    }
    return pm;
  }

  /// The part of the day of [minutes]: morning, afternoon, evening or after midnight.
  static PartOfClock partOf(int minutes) {
    final int m = minutes % minutesPerDay;
    if (m < 5 * 60) {
      return PartOfClock.night;
    }
    if (m < 12 * 60) {
      return PartOfClock.morning;
    }
    if (m < 17 * 60) {
      return PartOfClock.afternoon;
    }
    return PartOfClock.evening;
  }

  /// The clinic's clock (specs/004 R1): `true` shows `17:00`. Set by `ClinicRulesWatcher`.
  static bool use24h = false;

  /// `5:00 pm` style text for [minutes] (Western digits), or `17:00` when [use24h] is on.
  static String clock(int minutes, {required String amLabel, required String pmLabel}) {
    final int hour24 = (minutes ~/ 60) % 24;
    final int minute = minutes % 60;
    if (use24h) {
      return '${hour24.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
    }
    final int hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
    final String marker = hour24 < 12 ? amLabel : pmLabel;
    return '$hour12:${minute.toString().padLeft(2, '0')} $marker';
  }
}

/// The part of the day a time falls in (the field echoes «7:00 م (بالليل)»).
enum PartOfClock { morning, afternoon, evening, night }
