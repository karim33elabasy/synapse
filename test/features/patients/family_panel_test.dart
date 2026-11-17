import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/single_child_widget.dart';
import 'package:synapse/core/router/app_router.dart';
import 'package:synapse/core/utils/dev_tools.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/features/patients/domain/entities/patient_entity.dart';
import 'package:synapse/features/patients/domain/params/register_patient_params.dart';

import '../../helpers/fake_patients.dart';
import '../../helpers/fake_session_repo.dart';
import '../../helpers/pump_app.dart';

void main() {
  late FakePatientsRepo repo;

  setUp(() async {
    DevTools.debugOverride = false;
    repo = registerFakeLocator();
    await repo.registerPatient(
      params: const RegisterPatientParams(fullName: 'Mona Ali', phoneInput: '01555555555'),
    );
    await repo.registerPatient(
      params: RegisterPatientParams(
        fullName: 'Omar Ali',
        phoneInput: '01555555555',
        familyOfPatientId: repo.patients.last.id,
      ),
    );
  });
  tearDown(() async {
    DevTools.debugOverride = null;
    await getIt.reset();
  });

  PatientEntity child({String? guardianName, String? guardianPhone}) {
    final PatientEntity p = repo.patients.last;
    return PatientEntity(
      id: p.id,
      code: p.code,
      fullName: p.fullName,
      phone: p.phone,
      familyId: p.familyId,
      birthDate: DateTime.utc(repo.clock.now().year - 6, 1, 1),
      guardianName: guardianName,
      guardianPhone: guardianPhone,
      createdAt: p.createdAt,
      updatedAt: p.updatedAt,
    );
  }

  testWidgets('the family panel lists both members', (WidgetTester tester) async {
    final String id = repo.patients.first.id;
    await pumpApp(
      tester,
      router: AppRouter.create(initialLocation: '/patients/$id'),
      providers: <SingleChildWidget>[lockedSessionProvider()],
    );
    expect(find.text('Family'), findsOneWidget);
    expect(find.text('Omar Ali'), findsOneWidget);
  });

  testWidgets('a child with no guardian shows the warning chip', (WidgetTester tester) async {
    repo.patients[repo.patients.length - 1] = child();
    final String id = repo.patients.last.id;
    await pumpApp(
      tester,
      router: AppRouter.create(initialLocation: '/patients/$id'),
      providers: <SingleChildWidget>[lockedSessionProvider()],
    );
    expect(find.byKey(const ValueKey<String>('profile_no_guardian')), findsOneWidget);
  });

  testWidgets('a child with a guardian shows no chip', (WidgetTester tester) async {
    repo.patients[repo.patients.length - 1] = child(
      guardianName: 'Mona Ali',
      guardianPhone: '+201555555555',
    );
    final String id = repo.patients.last.id;
    await pumpApp(
      tester,
      router: AppRouter.create(initialLocation: '/patients/$id'),
      providers: <SingleChildWidget>[lockedSessionProvider()],
    );
    expect(find.byKey(const ValueKey<String>('profile_no_guardian')), findsNothing);
  });
}
