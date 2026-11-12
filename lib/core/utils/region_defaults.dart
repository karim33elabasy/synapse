import 'package:synapse/core/region/region_defaults.dart' as region;

/// The week that follows from the clinic's country (specs/003 research R4). The presets themselves
/// live in `lib/core/region/region_defaults.dart` (slice 004).
abstract class RegionDefaults {
  /// ISO weekday (1 = Monday … 7 = Sunday) on which the week starts for [country].
  static int weekStart(String country) => region.RegionDefaults.forCountry(country).weekStart;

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
