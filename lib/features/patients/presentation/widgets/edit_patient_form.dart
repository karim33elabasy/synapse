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
      gender = patient.gender,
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
  PatientGender? gender;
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
  ];

  String _snapshot() => <String>[
    ..._controllers.map((TextEditingController c) => c.text),
    '$gender',
    '$birthMode',
  ].join('|');

  /// Something was changed since the sheet opened.
  bool get isDirty => _snapshot() != _initial;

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
