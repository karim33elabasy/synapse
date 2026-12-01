import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/router/app_router.dart';
import 'package:synapse/core/sync/domain/entities/sync_status_entity.dart';
import 'package:synapse/core/sync/domain/params/discard_issue_params.dart';
import 'package:synapse/core/sync/domain/repo/sync_repo.dart';
import 'package:synapse/core/sync/domain/usecases/sync_usecases.dart';
import 'package:synapse/core/sync/manager/sync_status_cubit.dart';
import 'package:synapse/core/utils/dev_tools.dart';
import 'package:synapse/core/utils/services_locator.dart';

import '../../helpers/fake_patients.dart';
import '../../helpers/pump_app.dart';

class _FakeSyncRepo implements SyncRepo {
  @override
  Future<Either<Failure, Unit>> dismissIssues({required DismissIssuesRequest request}) async =>
      const Right<Failure, Unit>(unit);

  final StreamController<Either<Failure, SyncStatusEntity>> controller =
      StreamController<Either<Failure, SyncStatusEntity>>.broadcast();

  @override
  Stream<Either<Failure, SyncStatusEntity>> watchStatus() => controller.stream;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The top bar shows one honest sync state and the panel explains it (specs/002 US5).
void main() {
  late _FakeSyncRepo repo;

  setUp(() {
    DevTools.debugOverride = false;
    registerFakeLocator();
    repo = _FakeSyncRepo();
  });
  tearDown(() async {
    DevTools.debugOverride = null;
    await repo.controller.close();
    await getIt.reset();
  });

  Future<void> pump(WidgetTester tester, {Locale locale = const Locale('en')}) {
    return pumpApp(
      tester,
      router: AppRouter.create(),
      locale: locale,
      providers: <BlocProvider<dynamic>>[
        BlocProvider<SyncStatusCubit>(
          create: (_) =>
              SyncStatusCubit(watchSyncStatusUsecase: WatchSyncStatusUsecase(repo: repo))..watch(),
        ),
      ],
    );
  }

  Future<void> emit(WidgetTester tester, SyncStatusEntity s) async {
    repo.controller.add(Right<Failure, SyncStatusEntity>(s));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

  final Map<SyncStatusEntity, String> cases = <SyncStatusEntity, String>{
    const SyncStatusEntity(state: SyncState.upToDate): 'Up to date',
    const SyncStatusEntity(state: SyncState.waiting, waitingCount: 4): '4 changes waiting',
    const SyncStatusEntity(state: SyncState.offline): 'Working offline',
    const SyncStatusEntity(state: SyncState.needsAttention, issueCount: 1): 'Needs attention',
  };

  testWidgets('the top bar follows the four states', (WidgetTester tester) async {
    await pump(tester);
    for (final MapEntry<SyncStatusEntity, String> c in cases.entries) {
      await emit(tester, c.key);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey<String>('sync_status')),
          matching: find.text(c.value),
        ),
        findsOneWidget,
        reason: c.value,
      );
    }
  });

  testWidgets('the panel opens and explains, and explains each state', (WidgetTester tester) async {
    await pump(tester);
    await emit(tester, const SyncStatusEntity(state: SyncState.waiting, waitingCount: 2));
    await tester.tap(find.byKey(const ValueKey<String>('sync_status')));
    await tester.pumpAndSettle();
    expect(find.text('Sync with the clinic'), findsOneWidget);
    expect(find.textContaining('on their way to the clinic'), findsOneWidget);
    expect(find.text('See what needs attention'), findsNothing);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();

    await emit(tester, const SyncStatusEntity(state: SyncState.needsAttention, issueCount: 1));
    await tester.tap(find.byKey(const ValueKey<String>('sync_status')));
    await tester.pumpAndSettle();
    expect(find.textContaining('could not be saved at the clinic'), findsOneWidget);
    expect(find.text('See what needs attention'), findsOneWidget);
  });

  testWidgets('in Arabic the same states read in Arabic', (WidgetTester tester) async {
    await pump(tester, locale: const Locale('ar', 'EG'));
    await emit(tester, const SyncStatusEntity(state: SyncState.offline));
    expect(find.text('شغّالين من غير نت'), findsOneWidget);
  });

  testWidgets('an empty patient list says it is still updating during the first download', (
    WidgetTester tester,
  ) async {
    await pump(tester);
    await emit(tester, const SyncStatusEntity(state: SyncState.upToDate, firstDownload: true));
    expect(find.byKey(const ValueKey<String>('patients_updating')), findsOneWidget);
    expect(find.text('Updating from the clinic…'), findsOneWidget);
    await emit(tester, const SyncStatusEntity(state: SyncState.upToDate));
    expect(find.byKey(const ValueKey<String>('patients_updating')), findsNothing);
  });
}
