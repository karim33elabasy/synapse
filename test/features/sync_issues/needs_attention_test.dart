import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:logging/logging.dart';
import 'package:powersync/powersync.dart' show CrudEntry, UpdateType;
import 'package:synapse/core/auth/data/member_model.dart';
import 'package:synapse/core/auth/data/session_datasource.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/sync/data/issue_replayer.dart';
import 'package:synapse/core/sync/data/sync_issues_store.dart';
import 'package:synapse/core/sync/data/sync_repo_impl.dart';
import 'package:synapse/core/sync/data/upload_classifier.dart';
import 'package:synapse/core/sync/domain/entities/sync_issue_entity.dart';
import 'package:synapse/core/sync/domain/entities/sync_status_entity.dart';
import 'package:synapse/core/sync/domain/params/discard_issue_params.dart';
import 'package:synapse/core/sync/domain/repo/sync_repo.dart';
import 'package:synapse/core/sync/domain/usecases/sync_usecases.dart';
import 'package:synapse/features/sync_issues/presentation/manager/issue_action_cubit.dart';
import 'package:synapse/features/sync_issues/presentation/manager/sync_issues_cubit.dart';
import 'package:synapse/features/sync_issues/presentation/needs_attention_screen.dart';

import '../../helpers/pump_app.dart';
import '../../helpers/test_database.dart';

/// An in-memory list of parked changes, so the screen tests need no database.
class _FakeSyncRepo implements SyncRepo {
  _FakeSyncRepo(this.items);

  List<SyncIssueEntity> items;
  Either<Failure, Unit> retryResult = const Right<Failure, Unit>(unit);
  final StreamController<Either<Failure, List<SyncIssueEntity>>> _out =
      StreamController<Either<Failure, List<SyncIssueEntity>>>.broadcast();

  void _push() => _out.add(Right<Failure, List<SyncIssueEntity>>(items));

  @override
  Stream<Either<Failure, List<SyncIssueEntity>>> watchIssues({bool openOnly = true}) async* {
    yield Right<Failure, List<SyncIssueEntity>>(items);
    yield* _out.stream;
  }

  @override
  Future<Either<Failure, Unit>> retryIssue({required String issueId}) async {
    if (retryResult.isRight()) {
      items = items.where((SyncIssueEntity i) => i.id != issueId).toList();
      _push();
    }
    return retryResult;
  }

  @override
  Future<Either<Failure, Unit>> discardIssue({required DiscardIssueRequest request}) async {
    if (request.params.reason.trim().isEmpty) {
      return const Left<Failure, Unit>(
        ValidationFailure(field: 'reason', messageKey: 'sync.validation.reason_required'),
      );
    }
    items = items.where((SyncIssueEntity i) => i.id != request.params.issueId).toList();
    _push();
    return const Right<Failure, Unit>(unit);
  }

  @override
  Stream<Either<Failure, SyncStatusEntity>> watchStatus() => const Stream.empty();
}

const SyncIssueEntity _newPatient = SyncIssueEntity(
  id: 'i1',
  kind: 'contact_new',
  reasonCode: 'member_session_ended',
  madeAt: null,
  attempts: 0,
  patientCode: 'MN-A-1',
  patientName: 'Hala Samir',
  memberId: 'mona',
  memberName: 'Mona',
);

/// "Needs attention": the list, the sheet and its choices (specs/002 US6, T084).
void main() {
  late _FakeSyncRepo repo;
  SyncIssuesCubit? cubit;

  setUp(() => repo = _FakeSyncRepo(<SyncIssueEntity>[_newPatient]));
  tearDown(() async {
    await cubit?.close();
    cubit = null;
  });

  Future<void> pump(
    WidgetTester tester, {
    bool canDiscard = true,
    Locale locale = const Locale('en'),
  }) async {
    final GoRouter router = GoRouter(
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (_, _) => BlocProvider<SyncIssuesCubit>.value(
            value: cubit = SyncIssuesCubit(
              watchSyncIssuesUsecase: WatchSyncIssuesUsecase(repo: repo),
            )..watch(),
            child: NeedsAttentionScreen(
              canDiscard: canDiscard,
              createAction: (String issueId) => IssueActionCubit(
                retryUsecase: RetrySyncIssueUsecase(repo: repo),
                discardUsecase: DiscardSyncIssueUsecase(repo: repo),
                issueId: issueId,
                memberId: 'sara',
              ),
            ),
          ),
        ),
      ],
    );
    await pumpApp(tester, router: router, locale: locale);
  }

  testWidgets('nothing parked: a calm empty state', (WidgetTester tester) async {
    repo.items = <SyncIssueEntity>[];
    await pump(tester);
    expect(find.text('Nothing needs attention'), findsOneWidget);
  });

  testWidgets('an item says what, why, and who; a new patient is explained', (
    WidgetTester tester,
  ) async {
    await pump(tester);
    expect(find.textContaining('New patient · Hala Samir'), findsOneWidget);
    await tester.tap(find.textContaining('New patient · Hala Samir'));
    await tester.pumpAndSettle();
    expect(find.text('Mona'), findsOneWidget, reason: 'who made it');
    expect(
      find.textContaining('The account was turned off or signed out'),
      findsWidgets,
      reason: 'why',
    );
    expect(find.textContaining('not in the patient list until the change is sent'), findsOneWidget);
  });

  testWidgets('Try again sends it and the item leaves the list', (WidgetTester tester) async {
    await pump(tester);
    await tester.tap(find.textContaining('New patient'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('issue_retry')));
    await tester.pumpAndSettle();
    expect(find.text('Nothing needs attention'), findsOneWidget);
  });

  testWidgets('Try again refused again keeps the sheet and says so', (WidgetTester tester) async {
    repo.retryResult = const Left<Failure, Unit>(ChangeStillRefusedFailure());
    await pump(tester);
    await tester.tap(find.textContaining('New patient'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('issue_retry')));
    await tester.pumpAndSettle();
    expect(find.text('The clinic still did not accept it.'), findsOneWidget);
  });

  testWidgets('Set aside needs a reason, then the item is gone', (WidgetTester tester) async {
    await pump(tester);
    await tester.tap(find.textContaining('New patient'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('issue_discard')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('discard_confirm')));
    await tester.pumpAndSettle();
    expect(find.text('Write why you are setting this aside.'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey<String>('discard_reason')), 'Entered twice');
    await tester.tap(find.byKey(const ValueKey<String>('discard_confirm')));
    await tester.pumpAndSettle();
    expect(find.text('Nothing needs attention'), findsOneWidget);
  });

  testWidgets('without sync.discard the choice is not offered', (WidgetTester tester) async {
    await pump(tester, canDiscard: false);
    await tester.tap(find.textContaining('New patient'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('issue_discard')), findsNothing);
    expect(find.text('Only an owner can set a change aside.'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('issue_retry')), findsOneWidget);
  });

  testWidgets('in Arabic the item reads in Arabic', (WidgetTester tester) async {
    await pump(tester, locale: const Locale('ar', 'EG'));
    expect(find.textContaining('مريض جديد'), findsOneWidget);
    expect(find.textContaining('الحساب اتقفل'), findsOneWidget);
  });

  // A plain test: it uses the real database.
  test('patient names never reach the logs', () async {
    final List<LogRecord> logs = <LogRecord>[];
    Logger.root.level = Level.ALL;
    final StreamSubscription<LogRecord> sub = Logger.root.onRecord.listen(logs.add);
    addTearDown(sub.cancel);
    final TestDatabase t = await TestDatabase.open();
    addTearDown(t.dispose);
    final LocalSessionDatasource sessions = LocalSessionDatasource(db: t.db, clock: t.clock);
    await sessions.recordSignIn(
      const MemberModel(
        id: 'sara',
        displayName: 'Sara',
        signInName: 'sara',
        roleKey: RoleKey.owner,
        isActive: true,
        hasPin: false,
        mustChangePassword: false,
        permissions: <Permission>{Permission.syncDiscard},
        pinHash: null,
      ),
    );
    final IssueReplayerRef ref = IssueReplayerRef()
      ..current = _Replayer(const UploadDecision.park('refused_by_server', serverCode: '42501'));
    final SyncRepoImpl real = SyncRepoImpl(
      db: t.db,
      sessions: sessions,
      replayer: ref,
      clock: t.clock,
    );
    await SyncIssuesStore(db: t.db).park(
      entries: <CrudEntry>[
        CrudEntry(1, UpdateType.put, 'contacts', 'p1', 1, <String, Object?>{
          'code': 'MN-A-9',
          'full_name': 'Zeinab Unlogged',
        }, metadata: '{"m":"sara","t":"2026-11-12T09:00:00.000Z"}'),
      ],
      reasonCode: 'refused_by_server',
      serverCode: null,
      memberId: 'sara',
      attempts: 0,
    );
    final String id = (await t.db.getAll('SELECT id FROM sync_issues')).single['id']! as String;
    await real.watchIssues().first;
    await real.retryIssue(issueId: id);
    await real.discardIssue(
      request: DiscardIssueRequest(
        memberId: 'sara',
        params: DiscardIssueParams(issueId: id, reason: 'Duplicate'),
      ),
    );
    final String all = logs.map((LogRecord r) => '${r.message} ${r.error ?? ''}').join('\n');
    expect(all, isNot(contains('Zeinab')));
    expect(all, isNot(contains('MN-A-9')));
  });
}

class _Replayer implements IssueReplayer {
  _Replayer(this.result);

  final UploadDecision? result;

  @override
  Future<UploadDecision?> replay(List<CrudEntry> entries, {required int attempts}) async => result;
}
