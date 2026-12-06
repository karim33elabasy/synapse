import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/router/app_router.dart';
import 'package:synapse/core/utils/dev_tools.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/features/dev_gallery/domain/repo/sample_data_repo.dart';
import 'package:synapse/features/dev_gallery/domain/test_clinic_result.dart';
import 'package:synapse/features/dev_gallery/domain/usecases/sample_data_usecases.dart';

import '../../helpers/fake_patients.dart';
import '../../helpers/pump_app.dart';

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

void main() {
  setUp(registerFakeLocator);
  tearDown(() async {
    DevTools.debugOverride = null;
    await getIt.reset();
  });

  // Readiness F2 (owner decision 2026-12-06): a clinic build has no gallery at all (it was a
  // read-only page before); its address leads back to the start.
  testWidgets('clinic build: no gallery in the rail, and its address does not open it', (
    WidgetTester tester,
  ) async {
    DevTools.debugOverride = false;
    getIt
      ..registerLazySingleton<LoadSamplePatientsUsecase>(
        () => LoadSamplePatientsUsecase(repo: _SampleRepo()),
      )
      ..registerLazySingleton<ClearSamplePatientsUsecase>(
        () => ClearSamplePatientsUsecase(repo: _SampleRepo()),
      );
    await pumpApp(tester, router: AppRouter.create(initialLocation: '/dev/gallery'), settle: false);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Design gallery'), findsNothing);
    expect(find.byKey(const ValueKey<String>('rail_gallery')), findsNothing);
    expect(find.byKey(const ValueKey<String>('gallery_clear_samples')), findsNothing);
  });

  testWidgets('review build: the gallery opens and its switches change the page', (
    WidgetTester tester,
  ) async {
    DevTools.debugOverride = true;
    getIt
      ..registerLazySingleton<LoadSamplePatientsUsecase>(
        () => LoadSamplePatientsUsecase(repo: _SampleRepo()),
      )
      ..registerLazySingleton<ClearSamplePatientsUsecase>(
        () => ClearSamplePatientsUsecase(repo: _SampleRepo()),
      );
    await pumpApp(tester, router: AppRouter.create(initialLocation: '/dev/gallery'), settle: false);
    expect(find.text('Design gallery'), findsWidgets);
    expect(find.byKey(const ValueKey<String>('rail_gallery')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('language_switch')));
    // Let the menu finish opening before choosing from it.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.tap(find.byKey(const ValueKey<String>('language_egyptian')));
    // The menu closes first, then the words load in real time and the page rebuilds.
    await tester.pump(const Duration(milliseconds: 300));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('معرض التصميم'), findsWidgets);
    expect(find.text('Design gallery'), findsNothing);
  });
}
