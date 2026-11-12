import 'package:equatable/equatable.dart';
import 'package:phone_numbers_parser/phone_numbers_parser.dart' as pnp;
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
