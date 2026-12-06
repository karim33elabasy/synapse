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
import 'package:synapse/core/utils/services_locator.dart';

import '../../helpers/fake_patients.dart';
import '../../helpers/pubspec_version.dart';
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

  testWidgets('This PC shows clinic, branch, name, code and version', (WidgetTester tester) async {
    await pumpApp(tester, router: AppRouter.create(initialLocation: '/settings/this-pc'));
    expect(find.text('This PC'), findsWidgets);
    expect(find.text('Nile Dental'), findsOneWidget);
    expect(find.text('Maadi Branch'), findsOneWidget);
    expect(find.text('Reception 1'), findsOneWidget);
    expect(find.text('MD-A'), findsOneWidget);
    expect(
      find.text(pubspecVersion().name),
      findsOneWidget,
      reason: 'the version is pubspec.yaml\'s',
    );
  });

  testWidgets('the version at the bottom of the rail opens This PC', (WidgetTester tester) async {
    await pumpApp(tester, router: AppRouter.create(initialLocation: '/patients'));
    expect(find.text('Nile Dental'), findsNothing);
    await tester.tap(find.byKey(const ValueKey<String>('rail_version')));
    await tester.pumpAndSettle();
    expect(find.text('Nile Dental'), findsOneWidget);
    expect(find.text(pubspecVersion().name), findsOneWidget);
  });

  testWidgets('Settings is live in the rail and leads to This PC', (WidgetTester tester) async {
    await pumpApp(tester, router: AppRouter.create(initialLocation: '/settings'));
    expect(find.text('Soon'), findsNothing, reason: 'every rail section is live (slice 015)');
    await tester.tap(find.byKey(const ValueKey<String>('settings_this_pc')));
    await tester.pumpAndSettle();
    expect(find.text('Nile Dental'), findsOneWidget);
  });

  testWidgets('This PC has a back button to Settings', (WidgetTester tester) async {
    await pumpApp(tester, router: AppRouter.create(initialLocation: '/settings/this-pc'));
    await tester.tap(find.byKey(const ValueKey<String>('back_to_settings')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('settings_this_pc')), findsOneWidget);
    expect(find.text('Nile Dental'), findsNothing);
  });

  testWidgets('This PC reads right-to-left in Arabic', (WidgetTester tester) async {
    await pumpApp(
      tester,
      router: AppRouter.create(initialLocation: '/settings/this-pc'),
      locale: const Locale('ar'),
    );
    expect(find.text('العيادة'), findsOneWidget);
    expect(find.text('Nile Dental'), findsOneWidget);
    expect(Directionality.of(tester.element(find.text('العيادة'))), TextDirection.rtl);
  });
}
