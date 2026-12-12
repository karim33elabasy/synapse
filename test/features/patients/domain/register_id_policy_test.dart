import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/country_profile.dart';
import 'package:synapse/core/region/national_id_check.dart';
import 'package:synapse/features/patients/domain/params/register_patient_params.dart';
import 'package:synapse/features/patients/domain/usecases/register_patient_usecase.dart';

import '../../../helpers/fake_clock.dart';
import '../../../helpers/fake_patients.dart';

/// The ID policy at registration: off / warn only / optional (checked when typed) / required.
void main() {
  late FakePatientsRepo repo;
  final NationalIdRule egypt = CountryProfile.of('EG').nationalId;
  // A real-shaped Egyptian number: century 2, 1990-01-01, governorate 01.
  const String good = '29001010112357';

  RegisterPatientUsecase usecase(NationalIdMode mode) =>
      RegisterPatientUsecase(repo: repo, idPolicy: () => (rule: egypt, mode: mode));

  RegisterPatientParams params(String? id) =>
      RegisterPatientParams(fullName: 'Mona Ali', phoneInput: '01012345678', nationalId: id);

  setUp(() => repo = FakePatientsRepo(FakeClockService(DateTime.utc(2026, 12, 10))));

  test('required: an empty ID is refused with a message that names the need', () async {
    final r = await usecase(NationalIdMode.required)(params: params(''));
    final Failure f = r.fold((Failure f) => f, (_) => throw StateError('saved'));
    expect(f, isA<ValidationFailure>());
    expect((f as ValidationFailure).field, 'national_id');
    expect(f.messageKey, 'patients.national_id.required');
    expect(repo.patients, isEmpty);
  });

  test('required: a malformed ID is refused, a valid one is saved', () async {
    expect((await usecase(NationalIdMode.required)(params: params('123'))).isLeft(), isTrue);
    expect(
      (await usecase(NationalIdMode.required)(params: params('29013320112357'))).isLeft(),
      isTrue,
      reason: 'month 13 is not a date',
    );
    expect((await usecase(NationalIdMode.required)(params: params(good))).isRight(), isTrue);
  });

  test('optional (strict): empty passes, a typed wrong number does not', () async {
    expect((await usecase(NationalIdMode.strict)(params: params(null))).isRight(), isTrue);
    expect((await usecase(NationalIdMode.strict)(params: params('123'))).isLeft(), isTrue);
  });

  test('warn only and off never block registration', () async {
    expect((await usecase(NationalIdMode.loose)(params: params('123'))).isRight(), isTrue);
    expect((await usecase(NationalIdMode.off)(params: params('123'))).isRight(), isTrue);
  });
}
