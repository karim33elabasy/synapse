import 'package:phone_numbers_parser/phone_numbers_parser.dart' as pnp;
import 'package:synapse/core/region/country_profiles.g.dart';

/// How a country writes its national ID, copied from `contracts/country-profiles.json`.
class NationalIdRule {
  const NationalIdRule({
    required this.labelAr,
    required this.labelEn,
    required this.pattern,
    required this.checksum,
    required this.derives,
    this.length,
    this.groupForDisplay,
    this.example,
  });

  final String labelAr;
  final String labelEn;
  final int? length;
  final String pattern;

  /// `none`, `luhn` or `kw_mod11`.
  final String checksum;

  /// `none` or `eg` (birth date, gender and governorate are read from the ID).
  final String derives;
  final List<int>? groupForDisplay;
  final String? example;
}

/// What the app knows about one country. Generated data, see `tool/gen_country_profiles.dart`.
class CountryProfile {
  const CountryProfile({
    required this.code,
    required this.dial,
    required this.trunkPrefix,
    required this.mobilePattern,
    required this.nationalId,
    required this.hijriDefault,
    required this.payerKindsDefault,
    required this.adultAgeDefault,
    required this.currency,
  });

  final String code;

  /// Country calling code with the plus sign, for example `+20`.
  final String dial;
  final String trunkPrefix;
  final String? mobilePattern;
  final NationalIdRule nationalId;
  final bool hijriDefault;
  final List<String> payerKindsDefault;
  final int adultAgeDefault;
  final String? currency;

  /// The profile of [code], or the generic `XX` profile carrying that code's dial prefix.
  static CountryProfile of(String code) {
    final String upper = code.toUpperCase();
    final CountryProfile? known = kCountryProfiles[upper];
    if (known != null) {
      return known;
    }
    final CountryProfile other = kCountryProfiles['XX']!;
    return CountryProfile(
      code: upper,
      dial: _dialOf(upper) ?? other.dial,
      trunkPrefix: other.trunkPrefix,
      mobilePattern: other.mobilePattern,
      nationalId: other.nationalId,
      hijriDefault: other.hijriDefault,
      payerKindsDefault: other.payerKindsDefault,
      adultAgeDefault: other.adultAgeDefault,
      currency: other.currency,
    );
  }

  static String? _dialOf(String code) {
    try {
      final pnp.IsoCode iso = pnp.IsoCode.values.byName(code);
      return '+${pnp.PhoneNumber(isoCode: iso, nsn: '').countryCode}';
    } catch (_) {
      return null;
    }
  }
}
