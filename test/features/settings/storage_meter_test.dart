import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/files/upload_queue.dart';
import 'package:synapse/features/settings/domain/entities/storage_usage.dart';
import 'package:synapse/features/settings/domain/usecases/settings_usecases.dart';
import 'package:synapse/features/settings/presentation/manager/clinic_cubits.dart';
import 'package:synapse/features/settings/presentation/widgets/storage_meter_card.dart';

import '../../helpers/fake_settings.dart';
import '../../helpers/pump_app.dart';

const int _mb = 1024 * 1024;

StorageUsage _usage(int totalMb, {int limitMb = 100}) => StorageUsage(
  siteMedia: totalMb * _mb ~/ 2,
  billPhotos: totalMb * _mb ~/ 4,
  brand: totalMb * _mb ~/ 8,
  other: totalMb * _mb ~/ 8,
  total: totalMb * _mb,
  limit: limitMb * _mb,
);

/// Settings > Clinic storage meter (spec 025) and the bill-photo "storage full" error.
void main() {
  group('StorageUsage', () {
    test('is fine under 80%, a warning from 80%, full at the limit', () {
      expect(_usage(79).level, StorageLevel.ok);
      expect(_usage(80).level, StorageLevel.warning);
      expect(_usage(99).level, StorageLevel.warning);
      expect(_usage(100).level, StorageLevel.full);
      expect(_usage(120).level, StorageLevel.full);
      expect(_usage(80).percent, 80);
      expect(_usage(120).share, 1);
    });

    test('reads the server answer, or nothing when it is not that shape', () {
      final StorageUsage? u = StorageUsage.fromJson(<String, Object?>{
        'site_media': 10,
        'bill_photos': 20,
        'patient_files': 5,
        'brand': 30,
        'other': 40,
        'total': 100,
        'limit': 1000,
        'left': 900,
        'over': false,
      });
      expect(u?.billPhotos, 20);
      expect(u?.patientFiles, 5);
      expect(u?.limit, 1000);
      expect(StorageUsage.fromJson(<String, Object?>{'total': 1}), isNull);
      expect(StorageUsage.fromJson('x'), isNull);
    });
  });

  test('a stored upload error says whether the clinic storage is full', () {
    expect(UploadQueue.quotaMegabytes('quota:250'), 250);
    expect(UploadQueue.quotaMegabytes('quota'), 100);
    expect(UploadQueue.quotaMegabytes('storage 403'), isNull);
    expect(UploadQueue.quotaMegabytes(null), isNull);
  });

  group('StorageMeterCard', () {
    late FakeClinicRepo repo;

    setUp(() => repo = FakeClinicRepo());

    Future<void> pumpCard(WidgetTester tester) async {
      final GoRouter router = GoRouter(
        routes: <RouteBase>[
          GoRoute(
            path: '/',
            builder: (_, _) => Material(
              child: SingleChildScrollView(
                child: BlocProvider<StorageUsageCubit>(
                  create: (_) =>
                      StorageUsageCubit(getStorageUsageUsecase: GetStorageUsageUsecase(repo: repo))
                        ..load(),
                  child: const StorageMeterCard(),
                ),
              ),
            ),
          ),
        ],
      );
      await pumpApp(tester, router: router);
    }

    testWidgets('shows used of limit by kind, no warning under 80%', (WidgetTester tester) async {
      repo.usage = _usage(40);
      await pumpCard(tester);
      expect(find.text('40 MB of 100 MB'), findsOneWidget);
      expect(find.text('Website pictures'), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('storage_warning')), findsNothing);
      expect(find.byKey(const ValueKey<String>('storage_full')), findsNothing);
    });

    testWidgets('warns at 80%', (WidgetTester tester) async {
      repo.usage = _usage(85);
      await pumpCard(tester);
      expect(find.byKey(const ValueKey<String>('storage_warning')), findsOneWidget);
      expect(find.textContaining('85%'), findsOneWidget);
    });

    testWidgets('says it is full at the limit', (WidgetTester tester) async {
      repo.usage = _usage(100);
      await pumpCard(tester);
      expect(find.byKey(const ValueKey<String>('storage_full')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('storage_warning')), findsNothing);
    });

    testWidgets('says it could not read the storage and offers to try again', (
      WidgetTester tester,
    ) async {
      await pumpCard(tester);
      expect(find.byKey(const ValueKey<String>('storage_failed')), findsOneWidget);
      repo.usage = _usage(10);
      await tester.tap(find.byKey(const ValueKey<String>('storage_retry')));
      await tester.pumpAndSettle();
      expect(find.text('10 MB of 100 MB'), findsOneWidget);
    });
  });
}
