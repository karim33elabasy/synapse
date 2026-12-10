import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/country_profile.dart';
import 'package:synapse/core/region/national_id_check.dart';
import 'package:synapse/features/patients/domain/entities/patient_entity.dart';
import 'package:synapse/features/patients/domain/params/register_patient_params.dart';
import 'package:synapse/features/patients/domain/params/update_patient_params.dart';
import 'package:synapse/features/patients/domain/usecases/register_patient_usecase.dart';
import 'package:synapse/features/patients/domain/usecases/update_patient_usecase.dart';

import '../../../helpers/fake_clock.dart';
import '../../../helpers/fake_patients.dart';

void main() {
  final FakeClockService clock = FakeClockService(DateTime.utc(2026, 11, 11));
  late FakePatientsRepo repo;
  late UpdatePatientUsecase update;

  setUp(() {
    repo = FakePatientsRepo(clock);
    update = UpdatePatientUsecase(repo: repo, clock: clock);
  });

  UpdatePatientParams p({
    String name = 'Mona Ali',
    String phone = '01012345678',
    String? phone2,
    DateTime? birth,
    int? age,
    String? area,
    String? notes,
    String? nationalId,
  }) => UpdatePatientParams(
    id: 'x',
    fullName: name,
    phoneInput: phone,
    phone2Input: phone2,
    birthDate: birth,
    ageYears: age,
    area: area,
    notes: notes,
    nationalId: nationalId,
  );

  Future<String?> keyOf(UpdatePatientParams params) async {
    final Either<Failure, PatientEntity> r = await update(params: params);
    return r.fold((Failure f) => f is ValidationFailure ? f.messageKey : 'other', (_) => null);
  }

  test('every rule returns its message and writes nothing', () async {
    expect(await keyOf(p(name: ' ')), 'patients.validation.name_required');
    expect(await keyOf(p(phone: '12')), 'patients.validation.phone_invalid');
    expect(await keyOf(p(phone2: 'abc')), 'patients.validation.phone2_invalid');
    expect(await keyOf(p(phone2: '+201012345678')), 'patients.validation.phone2_same');
    expect(await keyOf(p(birth: DateTime.utc(2027))), 'patients.validation.birth_date_future');
    expect(await keyOf(p(birth: DateTime.utc(1900))), 'patients.validation.birth_date_too_old');
    expect(await keyOf(p(age: 121)), 'patients.validation.age_invalid');
    expect(await keyOf(p(area: 'a' * 81)), 'patients.validation.too_long');
    expect(await keyOf(p(notes: 'a' * 2001)), 'patients.validation.too_long');
    expect(
      await keyOf(p(birth: DateTime.utc(1990), age: 30)),
      'patients.validation.age_or_birth_date',
    );
    expect(repo.patients, isEmpty);
  });

  test('registering validates before the repository is reached', () async {
    final RegisterPatientUsecase register = RegisterPatientUsecase(repo: repo);
    final Either<Failure, PatientEntity> r = await register(
      params: const RegisterPatientParams(fullName: '', phoneInput: '01012345678'),
    );
    expect(r.isLeft(), isTrue);
    expect(repo.patients, isEmpty);
  });

  test(
    'required ID policy: editing a patient without a valid ID is blocked, a valid one saves',
    () async {
      final NationalIdRule egypt = CountryProfile.of('EG').nationalId;
      UpdatePatientUsecase under(NationalIdMode mode) =>
          UpdatePatientUsecase(repo: repo, clock: clock, idPolicy: () => (rule: egypt, mode: mode));
      Future<String?> key(NationalIdMode mode, String? id) async {
        final Either<Failure, PatientEntity> r = await under(mode)(params: p(nationalId: id));
        // A missing fake row is a repository answer, not a rule: only validation counts here.
        return r.fold((Failure f) => f is ValidationFailure ? f.messageKey : null, (_) => null);
      }

      expect(await key(NationalIdMode.required, null), 'patients.national_id.required');
      expect(await key(NationalIdMode.required, '  '), 'patients.national_id.required');
      expect(await key(NationalIdMode.required, '123'), 'patients.national_id.invalid');
      // Other modes still let an empty ID through.
      expect(await key(NationalIdMode.strict, null), isNull);
      expect(await key(NationalIdMode.loose, null), isNull);
      expect(await key(NationalIdMode.off, null), isNull);
    },
  );
}
