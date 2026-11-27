import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/utils/phone_util.dart';

/// Field names used in [ValidationFailure.field].
abstract class PatientFields {
  static const String name = 'name';
  static const String phone = 'phone';
  static const String phone2 = 'phone2';
  static const String birthDate = 'birth_date';
  static const String age = 'age';
  static const String area = 'area';
  static const String notes = 'notes';
  static const String nationalId = 'national_id';
  static const String email = 'email';
  static const String spokenName = 'spoken_name';
}

/// The patient rules of data-model.md "Validation rules". Each returns null when valid.
abstract class PatientValidators {
  static const int nameMin = 2;
  static const int nameMax = 120;
  static const int areaMax = 80;
  static const int notesMax = 2000;
  static const int ageMax = 120;
  static const int emailMax = 120;
  static const int nationalIdMax = 32;

  /// Trimmed, single spaces.
  static String tidyName(String input) => input.trim().replaceAll(RegExp(r'\s+'), ' ');

  static ValidationFailure? name(String input) {
    final String v = tidyName(input);
    if (v.isEmpty) {
      return _f(PatientFields.name, 'patients.validation.name_required');
    }
    if (v.length < nameMin) {
      return _f(PatientFields.name, 'patients.validation.name_too_short');
    }
    if (v.length > nameMax) {
      return _f(PatientFields.name, 'patients.validation.name_too_long');
    }
    return null;
  }

  static ValidationFailure? phone(String input) {
    if (PhoneUtil.parse(input) == null) {
      return _f(PatientFields.phone, 'patients.validation.phone_invalid');
    }
    return null;
  }

  static ValidationFailure? phone2(String? input, String phoneInput) {
    if (input == null || input.trim().isEmpty) {
      return null;
    }
    final PhoneNumber? second = PhoneUtil.parse(input);
    if (second == null) {
      return _f(PatientFields.phone2, 'patients.validation.phone2_invalid');
    }
    if (second == PhoneUtil.parse(phoneInput)) {
      return _f(PatientFields.phone2, 'patients.validation.phone2_same');
    }
    return null;
  }

  static ValidationFailure? birthDate(DateTime? date, DateTime now) {
    if (date == null) {
      return null;
    }
    final DateTime today = DateTime.utc(now.year, now.month, now.day);
    if (date.isAfter(today)) {
      return _f(PatientFields.birthDate, 'patients.validation.birth_date_future');
    }
    if (date.isBefore(DateTime.utc(now.year - ageMax, now.month, now.day))) {
      return _f(PatientFields.birthDate, 'patients.validation.birth_date_too_old');
    }
    return null;
  }

  static ValidationFailure? age(int? years) {
    if (years == null) {
      return null;
    }
    if (years < 0 || years > ageMax) {
      return _f(PatientFields.age, 'patients.validation.age_invalid');
    }
    return null;
  }

  static ValidationFailure? area(String? input) {
    if (input != null && input.trim().length > areaMax) {
      return _f(PatientFields.area, 'patients.validation.too_long');
    }
    return null;
  }

  static ValidationFailure? notes(String? input) {
    if (input != null && input.trim().length > notesMax) {
      return _f(PatientFields.notes, 'patients.validation.too_long');
    }
    return null;
  }

  static final RegExp _emailShape = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

  static ValidationFailure? email(String? input) {
    final String v = (input ?? '').trim();
    if (v.isEmpty) {
      return null;
    }
    if (v.length > emailMax || !_emailShape.hasMatch(v)) {
      return _f(PatientFields.email, PatientsStrings.vEmailInvalid);
    }
    return null;
  }

  static ValidationFailure _f(String field, String key) {
    return ValidationFailure(field: field, messageKey: key);
  }
}
