import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/sync/domain/entities/sync_issue_entity.dart';
import 'package:synapse/core/sync/domain/repo/sync_repo.dart';
import 'package:synapse/core/sync/domain/usecases/sync_usecases.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/features/sync_issues/presentation/record_not_saved.dart';

import '../../helpers/pump_app.dart';

class _Repo implements SyncRepo {
  _Repo(this.items);

  List<SyncIssueEntity> items;
  final StreamController<Either<Failure, List<SyncIssueEntity>>> _out =
      StreamController<Either<Failure, List<SyncIssueEntity>>>.broadcast();

  @override
  Stream<Either<Failure, List<SyncIssueEntity>>> watchIssues({bool openOnly = true}) async* {
    yield Right<Failure, List<SyncIssueEntity>>(items);
    yield* _out.stream;
  }

  @override
  Future<Either<Failure, Unit>> retryIssue({required String issueId}) async {
    items = <SyncIssueEntity>[];
    _out.add(Right<Failure, List<SyncIssueEntity>>(items));
    return const Right<Failure, Unit>(unit);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

class _Identity implements CurrentIdentity {
  @override
  dynamic noSuchMethod(Invocation invocation) => 'sara';
}

const SyncIssueEntity _refused = SyncIssueEntity(
  id: 'i1',
  kind: 'other',
  reasonCode: 'refused_by_server',
  serverCode: '42501',
  madeAt: null,
  attempts: 0,
  patientCode: 'MN-A-1',
  changes: <SyncIssueChange>[SyncIssueChange(table: 'appointments', op: 'PUT', recordId: 'a-1')],
);

/// F26 (QA round D): a change the server refused is marked on the record itself.
void main() {
  late _Repo repo;

  setUp(() {
    repo = _Repo(<SyncIssueEntity>[_refused]);
    getIt.registerSingleton<WatchSyncIssuesUsecase>(WatchSyncIssuesUsecase(repo: repo));
    getIt.registerSingleton<RetrySyncIssueUsecase>(RetrySyncIssueUsecase(repo: repo));
    getIt.registerSingleton<DiscardSyncIssueUsecase>(DiscardSyncIssueUsecase(repo: repo));
    getIt.registerSingleton<DismissSyncIssuesUsecase>(DismissSyncIssuesUsecase(repo: repo));
    getIt.registerSingleton<CurrentIdentity>(_Identity());
  });
  tearDown(getIt.reset);

  Future<void> pump(WidgetTester tester, Widget child) async {
    final GoRouter router = GoRouter(
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (_, _) => Scaffold(body: child),
        ),
      ],
    );
    await pumpApp(tester, router: router);
  }

  testWidgets('the patient\'s record says not saved, with the reason, and Try again clears it', (
    WidgetTester tester,
  ) async {
    await pump(tester, const RecordNotSaved(patientCode: 'MN-A-1'));
    expect(find.textContaining('Not saved to the server'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('record_not_saved_details')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('record_not_saved_retry')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('record_not_saved')), findsNothing);
  });

  testWidgets('another record shows nothing', (WidgetTester tester) async {
    await pump(tester, const RecordNotSaved(recordIds: <String>{'other'}, patientCode: 'ZZ'));
    expect(find.byKey(const ValueKey<String>('record_not_saved')), findsNothing);
  });

  testWidgets('a record the change wrote is found by its id', (WidgetTester tester) async {
    await pump(tester, const RecordNotSaved(recordIds: <String>{'a-1'}));
    expect(find.byKey(const ValueKey<String>('record_not_saved')), findsOneWidget);
  });
}
