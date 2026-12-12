import 'package:dartz/dartz.dart';
import 'package:flutter/widgets.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/utils/date_input.dart';
import 'package:synapse/core/utils/phone_util.dart';
import 'package:synapse/core/utils/search_normalizer.dart';
import 'package:synapse/features/patients/domain/entities/patient_entity.dart';
import 'package:synapse/features/patients/domain/entities/patient_gender.dart';
import 'package:synapse/features/patients/domain/params/update_patient_params.dart';
import 'package:synapse/features/patients/domain/usecases/family_usecases.dart';
import 'package:synapse/features/patients/domain/validators/patient_validators.dart';

enum BirthMode { date, age }

/// The edit form's fields: controllers, focus, and turning what was typed into
/// [UpdatePatientParams]. No widgets here.
class EditPatientForm {
  EditPatientForm(this.patient, DateTime now)
    : name = TextEditingController(text: patient.fullName),
      phone = TextEditingController(text: PhoneUtil.display(patient.phone)),
      phone2 = TextEditingController(
        text: patient.phone2 == null ? '' : PhoneUtil.display(patient.phone2!),
      ),
      birth = TextEditingController(
        text: patient.birthDate != null && !patient.isBirthDateEstimate
            ? DateInput.format(patient.birthDate!)
            : '',
      ),
      age = TextEditingController(
        text: patient.birthDate != null && patient.isBirthDateEstimate
            ? '${patient.ageYears(now)}'
            : '',
      ),
      area = TextEditingController(text: patient.area ?? ''),
      notes = TextEditingController(text: patient.notes ?? ''),
      guardianName = TextEditingController(text: patient.guardianName ?? ''),
      guardianPhone = TextEditingController(
        text: patient.guardianPhone == null ? '' : PhoneUtil.display(patient.guardianPhone!),
      ),
      guardianRelation = TextEditingController(text: patient.guardianRelation ?? ''),
      nationalId = TextEditingController(text: patient.nationalId ?? ''),
      email = TextEditingController(text: patient.email ?? ''),
      spokenName = TextEditingController(text: patient.spokenName ?? ''),
      gender = patient.gender,
      heard = patient.source,
      birthMode = patient.isBirthDateEstimate ? BirthMode.age : BirthMode.date {
    _initial = _snapshot();
  }

  final PatientEntity patient;
  final TextEditingController name;
  final TextEditingController phone;
  final TextEditingController phone2;
  final TextEditingController birth;
  final TextEditingController age;
  final TextEditingController area;
  final TextEditingController notes;
  final TextEditingController guardianName;
  final TextEditingController guardianPhone;
  final TextEditingController guardianRelation;
  final TextEditingController nationalId;
  final TextEditingController email;

  /// Empty by default: the voice says the written name (review A item 10).
  final TextEditingController spokenName;
  PatientGender? gender;

  /// "How did you hear about us?" (`contacts.source`).
  String? heard;
  BirthMode birthMode;
  late final String _initial;

  final Map<String, FocusNode> focus = <String, FocusNode>{
    for (final String f in <String>[
      PatientFields.name,
      PatientFields.phone,
      PatientFields.phone2,
      PatientFields.birthDate,
      PatientFields.age,
      PatientFields.area,
      PatientFields.notes,
      PatientFields.nationalId,
      PatientFields.email,
      guardianField,
    ])
      f: FocusNode(),
  };

  List<TextEditingController> get _controllers => <TextEditingController>[
    name,
    phone,
    phone2,
    birth,
    age,
    area,
    notes,
    guardianName,
    guardianPhone,
    guardianRelation,
    nationalId,
    email,
    spokenName,
  ];

  /// Focus / error key of the guardian block.
  static const String guardianField = 'guardian';

  String _snapshot() => <String>[
    ..._controllers.map((TextEditingController c) => c.text),
    '$gender',
    '$heard',
    '$birthMode',
  ].join('|');

  /// Something was changed since the sheet opened.
  bool get isDirty => _snapshot() != _initial;

  /// The guardian block differs from what is on file.
  bool get guardianChanged =>
      guardianName.text.trim() != (patient.guardianName ?? '') ||
      (PhoneUtil.parse(guardianPhone.text)?.e164 ?? guardianPhone.text.trim()) !=
          (patient.guardianPhone ?? '') ||
      guardianRelation.text.trim() != (patient.guardianRelation ?? '');

  /// What to save for the guardian. A linked contact stays linked unless the block
  /// was changed (the typed name then replaces it).
  SetGuardianParams guardianParams() {
    final String phone = guardianPhone.text.trim();
    return SetGuardianParams(
      patientId: patient.id,
      name: guardianName.text,
      phoneE164: phone.isEmpty ? null : (PhoneUtil.parse(phone)?.e164 ?? phone),
      relation: guardianRelation.text,
    );
  }

  bool get phoneChanged => PhoneUtil.parse(phone.text)?.e164 != patient.phone;

  /// What was typed, or the first thing that cannot be read (a date or an age).
  /// The domain rules run later, in the use case.
  Either<ValidationFailure, UpdatePatientParams> toParams({String? familyOfPatientId}) {
    DateTime? birthDate;
    int? ageYears;
    if (birthMode == BirthMode.date && birth.text.trim().isNotEmpty) {
      birthDate = DateInput.parse(birth.text);
      if (birthDate == null) {
        return const Left<ValidationFailure, UpdatePatientParams>(
          ValidationFailure(
            field: PatientFields.birthDate,
            messageKey: PatientsStrings.vBirthFormat,
          ),
        );
      }
    }
    if (birthMode == BirthMode.age && age.text.trim().isNotEmpty) {
      ageYears = int.tryParse(SearchNormalizer.westernDigits(age.text.trim()));
      if (ageYears == null) {
        return const Left<ValidationFailure, UpdatePatientParams>(
          ValidationFailure(field: PatientFields.age, messageKey: PatientsStrings.vAgeInvalid),
        );
      }
    }
    return Right<ValidationFailure, UpdatePatientParams>(
      UpdatePatientParams(
        id: patient.id,
        fullName: name.text,
        phoneInput: phone.text,
        phone2Input: phone2.text,
        gender: gender,
        birthDate: birthDate,
        ageYears: ageYears,
        area: area.text,
        notes: notes.text,
        nationalId: nationalId.text,
        email: email.text,
        spokenName: spokenName.text,
        source: heard != patient.source ? heard : null,
        familyOfPatientId: familyOfPatientId,
      ),
    );
  }

  void dispose() {
    for (final TextEditingController c in _controllers) {
      c.dispose();
    }
    for (final FocusNode f in focus.values) {
      f.dispose();
    }
  }
}
