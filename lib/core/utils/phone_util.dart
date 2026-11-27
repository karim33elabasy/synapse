import 'package:equatable/equatable.dart';
import 'package:phone_numbers_parser/metadata.dart' as pnp_meta;
import 'package:phone_numbers_parser/phone_numbers_parser.dart' as pnp;
import 'package:synapse/core/region/country_profile.dart';
import 'package:synapse/core/region/country_profiles.g.dart';
import 'package:synapse/core/utils/search_normalizer.dart';

/// A valid phone number. Built only by [PhoneUtil.parse], never from raw text.
class PhoneNumber extends Equatable {
  const PhoneNumber({required this.e164, required this.national});

  /// International form stored in the database, for example `+201012345678`.
  final String e164;

  /// How the number is shown: national form for Egypt, international otherwise.
  final String national;

  @override
  List<Object?> get props => <Object?>[e164];
}

abstract class PhoneUtil {
  /// The clinic's country, used for numbers typed without a country code (specs/004 R1). Set by
  /// `ClinicRulesWatcher`.
  static String clinicRegion = 'EG';

  /// Returns null when [input] is not a valid phone number.
  /// A number without a country code is read in [clinicRegion].
  static PhoneNumber? parse(String input, {String? defaultRegion}) {
    final String cleaned = SearchNormalizer.westernDigits(input).trim();
    if (cleaned.isEmpty || RegExp('[A-Za-z؀-ٟ]').hasMatch(cleaned)) {
      return null;
    }
    try {
      final pnp.IsoCode region = pnp.IsoCode.values.byName(defaultRegion ?? clinicRegion);
      final pnp.PhoneNumber parsed = pnp.PhoneNumber.parse(cleaned, callerCountry: region);
      if (!parsed.isValid()) {
        return null;
      }
      return PhoneNumber(e164: parsed.international, national: _display(parsed, region));
    } catch (_) {
      return null;
    }
  }

  /// The forms a receptionist may type for a stored E.164 number, longest first: trunk form
  /// (`0100…`) then the bare national number (`100…`). The dial code comes from the country
  /// profiles, longest match first. A number with no known dial code gives an empty list.
  /// Same output as SQL `contact_search_text` (specs/009 SC §3).
  static List<String> localForms(String? e164) {
    final String v = (e164 ?? '').trim();
    if (!v.startsWith('+')) {
      return const <String>[];
    }
    final List<CountryProfile> known =
        kCountryProfiles.values
            .where((CountryProfile p) => p.code != 'XX' && p.dial.isNotEmpty)
            .toList()
          ..sort((CountryProfile a, CountryProfile b) => b.dial.length.compareTo(a.dial.length));
    for (final CountryProfile p in known) {
      if (v.startsWith(p.dial) && v.length > p.dial.length) {
        final String national = v.substring(p.dial.length);
        return <String>[if (p.trunkPrefix.isNotEmpty) '${p.trunkPrefix}$national', national];
      }
    }
    return const <String>[];
  }

  /// An example mobile number of [region] (the clinic's country by default) in the national form
  /// people type, e.g. `010 0123 4567` in Egypt, `0512345678` in Saudi Arabia: the hint and the
  /// "not valid" message follow the clinic's country instead of a fixed Egyptian number (review A
  /// item 1). Empty when the country is unknown.
  static String example({String? region}) {
    try {
      final pnp.IsoCode code = pnp.IsoCode.values.byName(region ?? clinicRegion);
      final String nsn = pnp_meta.metadataExamplesByIsoCode[code]?.mobile ?? '';
      if (nsn.isEmpty) {
        return '';
      }
      return _display(pnp.PhoneNumber(isoCode: code, nsn: nsn), code);
    } catch (_) {
      return '';
    }
  }

  /// Display form of a stored E.164 number. Falls back to the stored text.
  static String display(String e164, {String? defaultRegion}) {
    return parse(e164, defaultRegion: defaultRegion)?.national ?? e164;
  }

  static String _display(pnp.PhoneNumber parsed, pnp.IsoCode home) {
    if (parsed.isoCode == home) {
      // National form as people say and type it: leading 0, grouped 3-4-4 for mobiles.
      final String n = '0${parsed.nsn}';
      return n.length == 11 ? '${n.substring(0, 3)} ${n.substring(3, 7)} ${n.substring(7)}' : n;
    }
    return '+${parsed.countryCode} ${parsed.formatNsn(format: pnp.NsnFormat.international)}';
  }
}
