import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';
import 'package:synapse/features/catalog/domain/params/manage_params.dart';
import 'package:synapse/features/catalog/domain/repo/catalog_repo.dart';
import 'package:synapse/features/catalog/domain/usecases/manage_usecases.dart';

SaveServiceParams _p({String name = 'Scaling', int minutes = 30, String? code}) =>
    SaveServiceParams(
      departmentId: 'd',
      serviceType: ServiceType.procedure,
      name: name,
      nameI18n: <String, String>{'en': name},
      durationMin: minutes,
      code: code,
    );

void main() {
  test('a service name is 2 to 80 characters', () {
    expect(SaveServiceUsecase.validate(_p(name: 'A')), isA<ValidationFailure>());
    expect(SaveServiceUsecase.validate(_p(name: 'AB')), isNull);
    expect(SaveServiceUsecase.validate(_p(name: 'x' * 81)), isA<ValidationFailure>());
  });

  test('minutes are 5 to 480 in steps of five', () {
    expect(SaveServiceUsecase.validate(_p(minutes: 7)), isA<ValidationFailure>());
    expect(SaveServiceUsecase.validate(_p(minutes: 0)), isA<ValidationFailure>());
    expect(SaveServiceUsecase.validate(_p(minutes: 480)), isNull);
    expect(SaveServiceUsecase.validate(_p(minutes: 485)), isA<ValidationFailure>());
  });

  test('a code is up to 12 characters', () {
    expect(SaveServiceUsecase.validate(_p(code: 'A' * 12)), isNull);
    expect(SaveServiceUsecase.validate(_p(code: 'A' * 13)), isA<ValidationFailure>());
  });

  test('a receptionist cannot save or turn off services (not allowed, nothing sent)', () async {
    final CurrentMember recep = const CurrentMember(
      memberId: 'r',
      displayName: 'Mona',
      roleKey: RoleKey.receptionist,
      permissions: <Permission>{Permission.patientsView},
    );
    final SetServiceActiveUsecase off = SetServiceActiveUsecase(repo: _NoRepo());
    final Either<Failure, Unit> r = await off(
      params: SetActiveParams(id: 'x', active: false, member: recep),
    );
    expect(r.fold((Failure f) => f, (_) => null), isA<NotAllowedFailure>());
  });
}

/// A repository that must never be reached in a refused call.
class _NoRepo implements CatalogRepo {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw StateError('the call must be refused first');
}
