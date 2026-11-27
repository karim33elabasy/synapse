import 'package:flutter/services.dart' show rootBundle;
import 'package:synapse/core/tts/domain/rules/announcement_text.dart';
import 'package:synapse/core/tts/domain/rules/names_dictionary.dart';
import 'package:synapse/features/patients/domain/entities/patient_gender.dart';

/// A suggestion only (review A item 12): the gender the shipped first-names list gives a name («منة الله» → female),
/// for the «أستاذ / أستاذة» chips of quick register and the doctor form. Null when the list does not know the name
/// (foreign or unisex: «نور»), so nothing is pre-selected and the wording stays neutral.
abstract final class NameGenderGuess {
  static const String _asset = 'assets/tts/egyptian_names.json';
  static NamesDictionary? _dictionary;

  static Future<PatientGender?> of(String fullName) async {
    if (fullName.trim().isEmpty) {
      return null;
    }
    try {
      _dictionary ??= NamesDictionary(
        genders: NamesDictionary.parseGenders(await rootBundle.loadString(_asset)),
      );
    } on Object {
      return null;
    }
    return switch (_dictionary!.genderOf(fullName)) {
      SpokenGender.male => PatientGender.male,
      SpokenGender.female => PatientGender.female,
      SpokenGender.unknown => null,
    };
  }
}
