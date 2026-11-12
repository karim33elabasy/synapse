/// The week and the defaults that follow from the clinic's country (specs/003 research R4).
abstract class RegionDefaults {
  /// ISO weekday (1 = Monday … 7 = Sunday) on which the week starts for [country].
  static int weekStart(String country) {
    switch (country.toUpperCase()) {
      case 'EG':
        return DateTime.saturday;
      case 'SA':
      case 'KW':
      case 'QA':
      case 'BH':
      case 'OM':
        return DateTime.sunday;
      default:
        return DateTime.monday;
    }
  }

  /// The clinic's week start: its own `week_start` when set to 1–7, else its country's.
  static int weekStartFor(Map<String, dynamic> settings) {
    final Object? own = settings['week_start'];
    if (own is num && own == own.truncate() && own >= 1 && own <= 7) {
      return own.toInt();
    }
    final Object? country = settings['country'];
    return weekStart(country is String && country.isNotEmpty ? country : 'EG');
  }
}
