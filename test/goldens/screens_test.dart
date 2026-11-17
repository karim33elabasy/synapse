import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/single_child_widget.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/router/app_router.dart';
import 'package:synapse/core/settings/domain/theme_mode_setting.dart';
import 'package:synapse/core/utils/dev_tools.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/features/dev_gallery/domain/repo/sample_data_repo.dart';
import 'package:synapse/features/dev_gallery/domain/test_clinic_result.dart';
import 'package:synapse/features/dev_gallery/domain/usecases/sample_data_usecases.dart';
import 'package:synapse/features/patients/domain/entities/patient_gender.dart';
import 'package:synapse/features/patients/domain/params/register_patient_params.dart';
import 'package:synapse/features/patients/domain/params/update_patient_params.dart';
import 'package:synapse/features/patients/domain/repo/patients_repo.dart';

import '../helpers/fake_patients.dart';
import '../helpers/fake_session_repo.dart';
import '../helpers/pump_app.dart';

/// Whole-screen pictures. They are the visual record of each story and guard the layout.
void main() {
  setUp(() {
    DevTools.debugOverride = false;
    registerFakeLocator();
  });
  tearDown(() async {
    DevTools.debugOverride = null;
    await getIt.reset();
  });

  for (final ({String name, Locale locale, bool dark}) combo in fourCombos) {
    testWidgets('shell empty patients ${combo.name}', (WidgetTester tester) async {
      await pumpApp(
        tester,
        providers: <SingleChildWidget>[lockedSessionProvider()],
        router: AppRouter.create(),
        locale: combo.locale,
        mode: combo.dark ? ThemeModeSetting.dark : ThemeModeSetting.light,
      );
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('images/shell_empty_${combo.name}.png'),
      );
    });
  }

  testWidgets('shell at tablet width ar', (WidgetTester tester) async {
    await pumpApp(
      tester,
      providers: <SingleChildWidget>[lockedSessionProvider()],
      router: AppRouter.create(),
      locale: const Locale('ar'),
      size: const Size(800, 768),
    );
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('images/shell_tablet_ar.png'));
  });

  Future<void> seed(FakePatientsRepo repo) async {
    const List<(String, String)> people = <(String, String)>[
      ('أحمد مصطفى', '01012345678'),
      ('فاطمة الزهراء محمود', '01198765432'),
      ('Mohamed Ahmed', '01234567890'),
      ('منى علي', '01555555555'),
      ('عمر علي', '01555555555'),
      ('Sara Ibrahim', '01000011122'),
    ];
    for (final (String, String) p in people) {
      await repo.registerPatient(
        params: RegisterPatientParams(fullName: p.$1, phoneInput: p.$2),
      );
    }
  }

  for (final ({String name, Locale locale, bool dark}) combo in fourCombos) {
    testWidgets('patients list ${combo.name}', (WidgetTester tester) async {
      await seed(getIt<PatientsRepo>() as FakePatientsRepo);
      await pumpApp(
        tester,
        providers: <SingleChildWidget>[lockedSessionProvider()],
        router: AppRouter.create(),
        locale: combo.locale,
        mode: combo.dark ? ThemeModeSetting.dark : ThemeModeSetting.light,
      );
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('images/patients_list_${combo.name}.png'),
      );
    });

    testWidgets('register sheet with shared phone ${combo.name}', (WidgetTester tester) async {
      await seed(getIt<PatientsRepo>() as FakePatientsRepo);
      await pumpApp(
        tester,
        providers: <SingleChildWidget>[lockedSessionProvider()],
        router: AppRouter.create(initialLocation: '/patients/new?phone=01555555555'),
        locale: combo.locale,
        mode: combo.dark ? ThemeModeSetting.dark : ThemeModeSetting.light,
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 400));
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('images/register_shared_phone_${combo.name}.png'),
      );
    });
  }

  testWidgets('register sheet with errors ar', (WidgetTester tester) async {
    await pumpApp(
      tester,
      providers: <SingleChildWidget>[lockedSessionProvider()],
      router: AppRouter.create(initialLocation: '/patients/new'),
      locale: const Locale('ar'),
    );
    await tester.tap(find.byKey(const ValueKey<String>('register_save')));
    await tester.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('images/register_errors_ar.png'));
  });

  testWidgets('search with no result en', (WidgetTester tester) async {
    await seed(getIt<PatientsRepo>() as FakePatientsRepo);
    await pumpApp(
      tester,
      providers: <SingleChildWidget>[lockedSessionProvider()],
      router: AppRouter.create(),
    );
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey<String>('patients_search')),
        matching: find.byType(EditableText),
      ),
      'Zzz',
    );
    await tester.pumpAndSettle(const Duration(milliseconds: 300));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('images/search_no_result_en.png'),
    );
  });

  for (final ({String name, Locale locale, bool dark}) combo in fourCombos) {
    testWidgets('profile ${combo.name}', (WidgetTester tester) async {
      final FakePatientsRepo repo = getIt<PatientsRepo>() as FakePatientsRepo;
      await repo.registerPatient(
        params: const RegisterPatientParams(fullName: 'منى علي', phoneInput: '01555555555'),
      );
      final String id = repo.patients.first.id;
      await repo.registerPatient(
        params: RegisterPatientParams(
          fullName: 'عمر علي',
          phoneInput: '01555555555',
          familyOfPatientId: id,
        ),
      );
      await repo.updatePatient(
        params: UpdatePatientParams(
          id: id,
          fullName: 'منى علي حسن',
          phoneInput: '01555555555',
          phone2Input: '01112223334',
          gender: PatientGender.female,
          ageYears: 34,
          area: 'المعادي',
          notes: 'تفضل المواعيد الصباحية',
        ),
      );
      await pumpApp(
        tester,
        providers: <SingleChildWidget>[lockedSessionProvider()],
        router: AppRouter.create(initialLocation: '/patients/$id'),
        locale: combo.locale,
        mode: combo.dark ? ThemeModeSetting.dark : ThemeModeSetting.light,
      );
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('images/profile_${combo.name}.png'),
      );
    });
  }

  testWidgets('edit sheet en', (WidgetTester tester) async {
    final FakePatientsRepo repo = getIt<PatientsRepo>() as FakePatientsRepo;
    await repo.registerPatient(
      params: const RegisterPatientParams(fullName: 'Mona Ali', phoneInput: '01555555555'),
    );
    await pumpApp(
      tester,
      providers: <SingleChildWidget>[lockedSessionProvider()],
      router: AppRouter.create(initialLocation: '/patients/${repo.patients.first.id}'),
    );
    await tester.tap(find.byKey(const ValueKey<String>('profile_edit')));
    await tester.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('images/edit_sheet_en.png'));
  });

  testWidgets('global search overlay ar', (WidgetTester tester) async {
    await seed(getIt<PatientsRepo>() as FakePatientsRepo);
    await pumpApp(
      tester,
      providers: <SingleChildWidget>[lockedSessionProvider()],
      router: AppRouter.create(),
      locale: const Locale('ar'),
    );
    await tester.tap(find.byKey(const ValueKey<String>('global_search_trigger')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey<String>('overlay_search_field')), 'علي');
    await tester.pumpAndSettle(const Duration(milliseconds: 400));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('images/search_overlay_ar.png'));
  });

  testWidgets('gallery en', (WidgetTester tester) async {
    DevTools.debugOverride = true;
    getIt
      ..registerLazySingleton<LoadSamplePatientsUsecase>(
        () => LoadSamplePatientsUsecase(repo: _SampleRepo()),
      )
      ..registerLazySingleton<ClearSamplePatientsUsecase>(
        () => ClearSamplePatientsUsecase(repo: _SampleRepo()),
      );
    await pumpApp(
      tester,
      providers: <SingleChildWidget>[lockedSessionProvider()],
      router: AppRouter.create(initialLocation: '/dev/gallery'),
      size: const Size(1366, 1400),
      settle: false,
    );
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('images/gallery_en.png'));
  });
}

class _SampleRepo implements SampleDataRepo {
  @override
  Future<Either<Failure, TestClinicResult>> fillTestClinic() async =>
      const Left<Failure, TestClinicResult>(NotFoundFailure());

  @override
  Future<Either<Failure, int>> loadSamplePatients({required int count}) async =>
      Right<Failure, int>(count);

  @override
  Future<Either<Failure, int>> clearSamplePatients() async => const Right<Failure, int>(0);
}
