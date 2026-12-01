import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/booking_policy.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/region/policy_repository.dart';
import 'package:synapse/core/region/policy_resolver.dart';
import 'package:synapse/core/strings/policy_strings.dart';
import 'package:synapse/core/sync/domain/entities/sync_status_entity.dart';
import 'package:synapse/core/sync/domain/params/discard_issue_params.dart';
import 'package:synapse/core/sync/domain/repo/sync_repo.dart';
import 'package:synapse/core/sync/domain/usecases/sync_usecases.dart';
import 'package:synapse/core/sync/manager/sync_status_cubit.dart';
import 'package:synapse/features/settings/presentation/booking_policies/booking_policies_screen.dart';
import 'package:synapse/features/settings/presentation/booking_policies/manager/booking_policies_cubit.dart';

import '../../../../helpers/pump_app.dart';
import '../../../../helpers/test_database.dart';

class _FakeRepo implements PolicyRepository {
  final StreamController<List<PolicyRow>> rows = StreamController<List<PolicyRow>>.broadcast();
  final List<Map<String, Object?>> calls = <Map<String, Object?>>[];
  Failure? fail;

  @override
  Stream<List<PolicyRow>> watchRows() => rows.stream;

  @override
  Stream<BookingSettings> watchFor({required String? branchId, required String doctorId}) =>
      const Stream<BookingSettings>.empty();

  @override
  Future<Either<Failure, int>> set({
    required PolicyLevel level,
    String? branchId,
    String? departmentId,
    String? doctorId,
    required PolicyKey key,
    required Object? value,
    ApplyDown applyDown = ApplyDown.none,
    List<String>? applyIds,
  }) async {
    calls.add(<String, Object?>{'level': level, 'key': key, 'value': value, 'apply': applyDown});
    return const Right<Failure, int>(1);
  }

  @override
  Future<Either<Failure, int>> setForBranches({
    required List<String> branchIds,
    required PolicyKey key,
    required Object? value,
    ApplyDown applyDown = ApplyDown.none,
  }) async {
    calls.add(<String, Object?>{'branches': branchIds, 'key': key, 'value': value});
    return fail == null ? Right<Failure, int>(branchIds.length) : Left<Failure, int>(fail!);
  }
}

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

ValueKey<String> _k(String s) => ValueKey<String>(s);

void main() {
  late TestDatabase t;
  late _FakeRepo repo;
  late BookingPoliciesCubit cubit;

  setUp(() async {
    t = await TestDatabase.open();
    await t.db.writeTransaction((tx) async {
      await tx.executeLocal(
        "INSERT INTO ${Tables.branches} (id, org_id, name, is_active) VALUES ('b1','o','Main',1)",
      );
      await tx.executeLocal(
        "INSERT INTO ${Tables.doctors} (id, org_id, name, is_active) VALUES ('d1','o','Dr Hany',1)",
      );
    });
    repo = _FakeRepo();
    cubit = BookingPoliciesCubit(repo: repo, db: t.db);
    await cubit.stream.firstWhere((BookingPoliciesState s) => !s.loading);
    repo.rows.add(const <PolicyRow>[
      PolicyRow(
        id: 'r1',
        level: PolicyLevel.branch,
        branchId: 'b1',
        key: PolicyKey.slotMinutes,
        value: 20,
      ),
      PolicyRow(
        id: 'r2',
        level: PolicyLevel.doctor,
        doctorId: 'd1',
        key: PolicyKey.slotMinutes,
        value: 30,
      ),
    ]);
    await cubit.stream.firstWhere((BookingPoliciesState s) => s.rows.length == 2);
  });

  tearDown(() async {
    await cubit.close();
    await repo.rows.close();
    await t.dispose();
  });

  Future<void> pump(
    WidgetTester tester, {
    List<BlocProvider<dynamic>> extra = const <BlocProvider<dynamic>>[],
  }) {
    Widget child = BlocProvider<BookingPoliciesCubit>.value(
      value: cubit,
      child: const BookingPoliciesScreen(),
    );
    if (extra.isNotEmpty) {
      child = MultiBlocProvider(providers: extra, child: child);
    }
    return pumpComponent(tester, child, size: const Size(1366, 900));
  }

  testWidgets('the tree tags a node with the values it sets itself', (WidgetTester tester) async {
    await pump(tester);
    await tester.pumpAndSettle();
    expect(find.byKey(_k('policy_node_branch:b1')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(_k('policy_node_branch:b1')),
        matching: find.textContaining('booking_policy.own_keys'),
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    'a branch edit asks about the doctors who set their own; Keep theirs saves with none',
    (WidgetTester tester) async {
      await pump(tester);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(_k('policy_node_branch:b1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(_k('plus_slot_minutes')));
      await tester.pumpAndSettle();

      expect(find.byKey(_k('keep_theirs')), findsOneWidget);
      await tester.tap(find.byKey(_k('keep_theirs')));
      await tester.pumpAndSettle();

      expect(repo.calls.single['key'], PolicyKey.slotMinutes);
      expect(repo.calls.single['level'], PolicyLevel.branch);
      expect(repo.calls.single['apply'], ApplyDown.none);
    },
  );

  testWidgets('Go back to following sends a null value', (WidgetTester tester) async {
    await pump(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(_k('policy_node_branch:b1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(_k('follow_slot_minutes')));
    await tester.pumpAndSettle();

    expect(repo.calls.single['key'], PolicyKey.slotMinutes);
    expect(repo.calls.single['value'], isNull);
  });

  testWidgets('a branch value can be applied to other branches in one go', (
    WidgetTester tester,
  ) async {
    await tester.runAsync(() async {
      await t.db.writeTransaction((tx) async {
        await tx.executeLocal(
          "INSERT INTO ${Tables.branches} (id, org_id, name, is_active) VALUES ('b2','o','East',1)",
        );
      });
      await cubit.stream.firstWhere((BookingPoliciesState s) => s.branches.length == 2);
    });
    await pump(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(_k('policy_node_branch:b1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(_k('spread_slot_minutes')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(_k('spread_to_b2')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(_k('spread_apply')));
    await tester.pumpAndSettle();

    expect(repo.calls.single['key'], PolicyKey.slotMinutes);
    expect((repo.calls.single['branches']! as List<String>).toSet(), <String>{'b1', 'b2'});
  });

  testWidgets('offline shows the offline message and blocks edits', (WidgetTester tester) async {
    final _FakeSyncRepo sync = _FakeSyncRepo();
    addTearDown(sync.controller.close);
    await pump(
      tester,
      extra: <BlocProvider<dynamic>>[
        BlocProvider<SyncStatusCubit>(
          create: (_) =>
              SyncStatusCubit(watchSyncStatusUsecase: WatchSyncStatusUsecase(repo: sync))..watch(),
        ),
      ],
    );
    sync.controller.add(
      const Right<Failure, SyncStatusEntity>(SyncStatusEntity(state: SyncState.offline)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text(PolicyStrings.policyOfflineStale), findsOneWidget);
    await tester.tap(find.byKey(_k('plus_slot_minutes')), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(repo.calls, isEmpty);
  });

  // T099: the policies screen in both languages, a branch selected; Western digits only (Q14).
  for (final Locale l in const <Locale>[Locale('en'), Locale('ar')]) {
    testWidgets('golden ${l.languageCode}', (WidgetTester tester) async {
      final GoRouter router = GoRouter(
        routes: <RouteBase>[
          GoRoute(
            path: '/',
            builder: (_, _) => Scaffold(
              body: BlocProvider<BookingPoliciesCubit>.value(
                value: cubit,
                child: const BookingPoliciesScreen(),
              ),
            ),
          ),
        ],
      );
      await pumpApp(tester, router: router, locale: l, size: const Size(1366, 900));
      await tester.tap(find.byKey(_k('policy_node_branch:b1')));
      await tester.pumpAndSettle();
      final RegExp eastern = RegExp('[\u0660-\u0669\u06F0-\u06F9]');
      for (final Text t in tester.widgetList<Text>(find.byType(Text))) {
        expect(eastern.hasMatch(t.data ?? t.textSpan?.toPlainText() ?? ''), isFalse);
      }
      await expectLater(
        find.byType(BookingPoliciesScreen),
        matchesGoldenFile('images/booking_policies_${l.languageCode}_1366.png'),
      );
    });
  }
}
