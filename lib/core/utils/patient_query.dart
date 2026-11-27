import 'package:synapse/core/utils/search_normalizer.dart';

/// What a patient search text prefills in "New patient" (review A item 1): a phone when it is digits
/// (Western, Arabic-Indic or Persian, with `+`, spaces, `-` or brackets), a name otherwise, and both
/// for "Mona 0100…". Shared by the Patients screen, Ctrl+K, the Book and the Walk-in sheets. Pure.
class PatientQuery {
  const PatientQuery({this.name, this.phone});

  /// Splits [text]. Invisible marks (RLM, LRM…) are dropped first.
  factory PatientQuery.of(String text) {
    final String t = text.replaceAll(_invisible, '').trim();
    if (t.isEmpty) {
      return const PatientQuery();
    }
    final String western = SearchNormalizer.westernDigits(t);
    if (_phoneOnly.hasMatch(western)) {
      return PatientQuery(phone: western.replaceAll(RegExp(r'[\s\-()]'), ''));
    }
    final RegExpMatch? m = _trailingPhone.firstMatch(western);
    if (m != null) {
      final String name = western.substring(0, m.start).trim();
      return PatientQuery(
        name: name.isEmpty ? null : name,
        phone: m.group(0)!.replaceAll(RegExp(r'[\s\-()]'), ''),
      );
    }
    return PatientQuery(name: t);
  }

  final String? name;
  final String? phone;

  bool get isEmpty => name == null && phone == null;

  /// Zero-width and direction marks (U+200B–U+200F, U+202A–U+202E, U+2066–U+2069, U+FEFF).
  static final RegExp _invisible = RegExp('[\\u200B-\\u200F\\u202A-\\u202E\\u2066-\\u2069\\uFEFF]');

  static final RegExp _phoneOnly = RegExp(r'^\+?[0-9][0-9\s\-()]*$');

  /// At least 6 digits at the end ("Mona 01001234567").
  static final RegExp _trailingPhone = RegExp(r'\+?[0-9][0-9\s\-()]{5,}$');
}
