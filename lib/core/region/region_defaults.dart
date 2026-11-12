/// What the clinic's country suggests (specs/004 research R1). A preset, never a lock: the owner
/// can change every field.
class RegionPreset {
  const RegionPreset({
    required this.timezone,
    required this.weekStart,
    required this.currency,
    required this.phoneRegion,
  });

  final String timezone;

  /// ISO weekday, 1 = Monday … 7 = Sunday.
  final int weekStart;
  final String currency;
  final String phoneRegion;
}

abstract class RegionDefaults {
  /// The seven markets, in the order the country picker lists them first.
  static const List<String> markets = <String>['EG', 'SA', 'AE', 'KW', 'QA', 'BH', 'OM'];

  static const Map<String, RegionPreset> _presets = <String, RegionPreset>{
    'EG': RegionPreset(
      timezone: 'Africa/Cairo',
      weekStart: DateTime.saturday,
      currency: 'EGP',
      phoneRegion: 'EG',
    ),
    'SA': RegionPreset(
      timezone: 'Asia/Riyadh',
      weekStart: DateTime.sunday,
      currency: 'SAR',
      phoneRegion: 'SA',
    ),
    'AE': RegionPreset(
      timezone: 'Asia/Dubai',
      weekStart: DateTime.monday,
      currency: 'AED',
      phoneRegion: 'AE',
    ),
    'KW': RegionPreset(
      timezone: 'Asia/Kuwait',
      weekStart: DateTime.sunday,
      currency: 'KWD',
      phoneRegion: 'KW',
    ),
    'QA': RegionPreset(
      timezone: 'Asia/Qatar',
      weekStart: DateTime.sunday,
      currency: 'QAR',
      phoneRegion: 'QA',
    ),
    'BH': RegionPreset(
      timezone: 'Asia/Bahrain',
      weekStart: DateTime.sunday,
      currency: 'BHD',
      phoneRegion: 'BH',
    ),
    'OM': RegionPreset(
      timezone: 'Asia/Muscat',
      weekStart: DateTime.sunday,
      currency: 'OMR',
      phoneRegion: 'OM',
    ),
  };

  /// The preset of [code]; any other country gets Egypt's time zone and currency, a Monday week and
  /// its own code as the phone region.
  static RegionPreset forCountry(String code) {
    final String c = code.toUpperCase();
    return _presets[c] ??
        RegionPreset(
          timezone: 'Africa/Cairo',
          weekStart: DateTime.monday,
          currency: 'EGP',
          phoneRegion: c.length == 2 ? c : 'EG',
        );
  }
}
