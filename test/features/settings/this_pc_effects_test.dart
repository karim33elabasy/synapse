import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/domain/entities/branch_entity.dart';
import 'package:synapse/core/auth/domain/entities/device_registration_entity.dart';
import 'package:synapse/core/auth/domain/params/register_device_params.dart';
import 'package:synapse/core/auth/domain/repo/device_repo.dart';
import 'package:synapse/core/auth/domain/usecases/device_usecases.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/router/app_router.dart';
import 'package:synapse/core/settings/domain/effects_setting.dart';
import 'package:synapse/core/theme/effects/app_effects.dart';
import 'package:synapse/core/utils/services_locator.dart';

import '../../helpers/fake_patients.dart';
import '../../helpers/pump_app.dart';

class _Repo implements DeviceRepo {
  @override
  Stream<Either<Failure, DeviceRegistrationEntity?>> watchRegistration() {
    return Stream<Either<Failure, DeviceRegistrationEntity?>>.value(
      Right<Failure, DeviceRegistrationEntity?>(
        DeviceRegistrationEntity(
          orgId: 'org-1',
          branchId: 'b1',
          branchCode: 'MD',
          deviceId: 'dev-1',
          deviceCode: 'A',
          deviceName: 'Reception 1',
          registeredAt: DateTime.utc(2026, 11, 12),
          orgName: 'Nile Dental',
          branchName: 'Maadi Branch',
        ),
      ),
    );
  }

  @override
  Future<Either<Failure, List<BranchEntity>>> fetchBranches({required String memberId}) async =>
      const Right<Failure, List<BranchEntity>>(<BranchEntity>[]);

  @override
  Future<Either<Failure, bool>> hasPracticeData() async => const Right<Failure, bool>(false);

  @override
  Future<Either<Failure, DeviceRegistrationEntity>> registerDevice({
    required RegisterDeviceRequest request,
  }) => throw UnimplementedError();
}

void main() {
  setUp(() {
    registerFakeLocator();
    getIt.registerLazySingleton(() => WatchRegistrationUsecase(repo: _Repo()));
  });
  tearDown(() => getIt.reset());

  Future<FakeDeviceSettingsRepo> open(WidgetTester tester, {Locale? locale}) async {
    final FakeDeviceSettingsRepo repo = FakeDeviceSettingsRepo();
    await pumpApp(
      tester,
      router: AppRouter.create(initialLocation: '/settings/this-pc'),
      size: const Size(1366, 1100),
      deviceSettings: repo,
      locale: locale ?? const Locale('en'),
    );
    return repo;
  }

  EffectsLevel level(WidgetTester tester) =>
      AppEffects.of(tester.element(find.byKey(const ValueKey<String>('this_pc_effects')))).level;

  testWidgets('Visual effects starts at Automatic and Off applies at once', (
    WidgetTester tester,
  ) async {
    final FakeDeviceSettingsRepo repo = await open(tester);
    expect(find.text('Visual effects'), findsOneWidget);
    expect(find.textContaining('Automatic is at Full now.'), findsOneWidget);
    expect(level(tester), EffectsLevel.full);

    await tester.tap(find.byKey(const ValueKey<String>('segment_EffectsSetting.off')));
    await tester.pumpAndSettle();
    expect(level(tester), EffectsLevel.off);
    expect(repo.effects, EffectsSetting.off);

    await tester.tap(find.byKey(const ValueKey<String>('segment_EffectsSetting.light')));
    await tester.pumpAndSettle();
    expect(level(tester), EffectsLevel.light);
    expect(find.textContaining('Automatic is at Full now.'), findsNothing);
  });

  testWidgets('Reduce motion is a checkbox that turns motion off', (WidgetTester tester) async {
    final FakeDeviceSettingsRepo repo = await open(tester);
    final Finder box = find.byKey(const ValueKey<String>('this_pc_reduce_motion'));
    expect(AppEffects.of(tester.element(box)).reduceMotion, isFalse);
    await tester.tap(find.text('Reduce motion'));
    await tester.pumpAndSettle();
    expect(AppEffects.of(tester.element(box)).reduceMotion, isTrue);
    expect(repo.reduceMotion, isTrue);
  });

  testWidgets('the rows read in Arabic', (WidgetTester tester) async {
    await open(tester, locale: const Locale('ar'));
    expect(find.text('المؤثرات البصرية'), findsOneWidget);
    expect(find.text('تقليل الحركة'), findsOneWidget);
    expect(find.text('إيقاف'), findsOneWidget);
  });
}
