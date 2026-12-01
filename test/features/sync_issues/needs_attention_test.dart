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
import 'package:synapse/core/db/app_database.dart';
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
  @override
  Future<Either<Failure, Unit>> dismissIssues({required DismissIssuesRequest request}) async {
    items = items.where((SyncIssueEntity i) => !request.issueIds.contains(i.id)).toList();
    _push();
    return const Right<Failure, Unit>(unit);
  }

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
              dismissUsecase: DismissSyncIssuesUsecase(repo: repo),
              memberId: 'sara',
            )..watch(),
            child: NeedsAttentionScreen(
              canDiscard: canDiscard,
              createAction: (List<String> issueIds) => IssueActionCubit(
                retryUsecase: RetrySyncIssueUsecase(repo: repo),
                discardUsecase: DiscardSyncIssueUsecase(repo: repo),
                issueIds: issueIds,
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
    expect(find.text('Patient · Added'), findsOneWidget, reason: 'what kind, what was done');
    expect(find.text('Hala Samir'), findsOneWidget, reason: 'which one');
    await tester.tap(find.text('Patient · Added'));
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
    await tester.tap(find.textContaining('Patient · Added'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('issue_retry')));
    await tester.pumpAndSettle();
    expect(find.text('Nothing needs attention'), findsOneWidget);
  });

  testWidgets('Try again refused again keeps the sheet and says so', (WidgetTester tester) async {
    repo.retryResult = const Left<Failure, Unit>(ChangeStillRefusedFailure());
    await pump(tester);
    await tester.tap(find.textContaining('Patient · Added'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('issue_retry')));
    await tester.pumpAndSettle();
    expect(find.text('The clinic still did not accept it.'), findsOneWidget);
  });

  testWidgets('Set aside needs a reason, then the item is gone', (WidgetTester tester) async {
    await pump(tester);
    await tester.tap(find.textContaining('Patient · Added'));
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
    await tester.tap(find.textContaining('Patient · Added'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('issue_discard')), findsNothing);
    expect(find.text('Only an owner can set a change aside.'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('issue_retry')), findsOneWidget);
  });

  SyncIssueEntity payment(String id, {String code = 'not_allowed'}) => SyncIssueEntity(
    id: id,
    kind: 'other',
    reasonCode: 'refused_by_server',
    serverCode: code,
    madeAt: DateTime.utc(2026, 11, 12, 9),
    attempts: 0,
    memberName: 'Mona',
    amountMinor: 25000,
    changes: const <SyncIssueChange>[
      SyncIssueChange(
        table: 'payments',
        op: 'PUT',
        recordId: 'pay1',
        fields: <String, String>{'amount_minor': '25000', 'method': 'cash'},
      ),
    ],
  );

  testWidgets('the same problem many times is one row with a count and a plain reason', (
    WidgetTester tester,
  ) async {
    repo.items = <SyncIssueEntity>[
      payment('a'),
      payment('b'),
      payment('c'),
      payment('d', code: 'device_revoked'),
    ];
    await pump(tester);
    expect(
      find.text('Payment · Added'),
      findsNWidgets(2),
      reason: 'two kinds of refusal, two rows',
    );
    expect(find.text('×3'), findsOneWidget);
    expect(find.textContaining('This PC was removed from the clinic'), findsOneWidget);
    expect(find.textContaining('Code: device_revoked'), findsOneWidget);
    await tester.tap(find.text('×3'));
    await tester.pumpAndSettle();
    expect(find.text('amount_minor: '), findsNothing);
    expect(find.textContaining('amount_minor'), findsWidgets, reason: 'the fields being saved');
    expect(find.byKey(const ValueKey<String>('issue_next')), findsOneWidget);
  });

  testWidgets('Dismiss clears one row; Clear all asks first and says it is only the notice', (
    WidgetTester tester,
  ) async {
    repo.items = <SyncIssueEntity>[payment('a'), _newPatient];
    await pump(tester);
    await tester.tap(find.byKey(const ValueKey<String>('issue_dismiss_a')));
    await tester.pumpAndSettle();
    expect(find.text('Payment · Added'), findsNothing);
    expect(find.text('Patient · Added'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('attention_clear_all')));
    await tester.pumpAndSettle();
    expect(find.textContaining('on this PC only'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Patient · Added'), findsOneWidget, reason: 'cancel changes nothing');

    await tester.tap(find.byKey(const ValueKey<String>('attention_clear_all')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clear all').last);
    await tester.pumpAndSettle();
    expect(find.text('Nothing needs attention'), findsOneWidget);
  });

  testWidgets('without sync.discard there is no Dismiss and no Clear all', (
    WidgetTester tester,
  ) async {
    await pump(tester, canDiscard: false);
    expect(find.byKey(const ValueKey<String>('attention_clear_all')), findsNothing);
    expect(find.byKey(const ValueKey<String>('issue_dismiss_i1')), findsNothing);
  });

  test('grouping: same table, action and reason are one group, newest first', () {
    final List<SyncIssueGroup> groups = groupSyncIssues(<SyncIssueEntity>[
      payment('a'),
      payment('b'),
      _newPatient,
    ]);
    expect(groups, hasLength(2));
    expect(groups.firstWhere((SyncIssueGroup g) => g.count == 2).ids, <String>['a', 'b']);
  });

  // Plain tests: they use the real database.
  test(
    'the same refused write parked again stays one item with a count and merged values',
    () async {
      final TestDatabase t = await TestDatabase.open();
      addTearDown(t.dispose);
      final SyncIssuesStore store = SyncIssuesStore(db: t.db);
      Future<void> park(int clientId, Map<String, Object?> data, String at) => store.park(
        entries: <CrudEntry>[
          CrudEntry(
            clientId,
            UpdateType.patch,
            'appointments',
            'ap1',
            clientId,
            data,
            metadata: '{"m":"sara","t":"$at"}',
          ),
        ],
        reasonCode: 'refused_by_server',
        serverCode: 'device_revoked',
        memberId: 'sara',
        attempts: 0,
      );
      await park(1, <String, Object?>{'status': 'arrived'}, '2026-11-12T09:00:00.000Z');
      await park(2, <String, Object?>{'notes': 'late'}, '2026-11-12T10:00:00.000Z');
      // A different record is a different item.
      await store.park(
        entries: <CrudEntry>[
          CrudEntry(3, UpdateType.patch, 'appointments', 'ap2', 3, <String, Object?>{
            'status': 'x',
          }),
        ],
        reasonCode: 'refused_by_server',
        serverCode: 'device_revoked',
        memberId: 'sara',
        attempts: 0,
      );
      final List<DbRow> rows = await t.db.getAll('SELECT id FROM sync_issues');
      expect(rows, hasLength(2));
      final SyncRepoImpl real = SyncRepoImpl(
        db: t.db,
        sessions: LocalSessionDatasource(db: t.db, clock: t.clock),
        replayer: IssueReplayerRef(),
        clock: t.clock,
      );
      final List<SyncIssueEntity> items = (await real.watchIssues().first).getOrElse(
        () => const <SyncIssueEntity>[],
      );
      final SyncIssueEntity merged = items.firstWhere((SyncIssueEntity i) => i.repeats == 2);
      expect(merged.table, 'appointments');
      expect(merged.op, 'PATCH');
      expect(merged.first!.fields, <String, String>{'status': 'arrived', 'notes': 'late'});
      expect(merged.lastAt, DateTime.utc(2026, 11, 12, 10));
    },
  );

  test('an appointment names its patient; dismissing keeps the data out of the list', () async {
    final TestDatabase t = await TestDatabase.open();
    addTearDown(t.dispose);
    await t.db.writeTransaction(
      (DbTransaction tx) => tx.executeLocal(
        "INSERT INTO contacts (id, code, full_name) VALUES ('c1', 'MN-A-7', 'Nadia Fathy')",
      ),
    );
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
    await SyncIssuesStore(db: t.db).park(
      entries: <CrudEntry>[
        CrudEntry(1, UpdateType.put, 'appointments', 'ap1', 1, <String, Object?>{
          'contact_id': 'c1',
          'starts': '2026-11-14T10:30:00.000Z',
        }),
      ],
      reasonCode: 'refused_by_server',
      serverCode: 'doctor_day_closed',
      memberId: 'sara',
      attempts: 0,
    );
    final SyncRepoImpl real = SyncRepoImpl(
      db: t.db,
      sessions: sessions,
      replayer: IssueReplayerRef(),
      clock: t.clock,
    );
    final SyncIssueEntity item = (await real.watchIssues().first)
        .getOrElse(() => const <SyncIssueEntity>[])
        .single;
    expect(item.patientName, 'Nadia Fathy');
    expect(item.onDate, '2026-11-14T10:30:00.000Z');
    expect(
      (await real.dismissIssues(
        request: DismissIssuesRequest(memberId: 'sara', issueIds: <String>[item.id]),
      )).isRight(),
      isTrue,
    );
    expect((await real.watchIssues().first).getOrElse(() => const <SyncIssueEntity>[]), isEmpty);
    final DbRow kept = (await t.db.getAll('SELECT status, resolution FROM sync_issues')).single;
    expect(<Object?>[kept['status'], kept['resolution']], <Object?>['resolved', 'dismissed']);
    // Someone without the permission cannot clear.
    expect(
      (await real.dismissIssues(
        request: const DismissIssuesRequest(memberId: 'nobody', issueIds: <String>['x']),
      )).isLeft(),
      isTrue,
    );
  });

  testWidgets('in Arabic the item reads in Arabic', (WidgetTester tester) async {
    await pump(tester, locale: const Locale('ar', 'EG'));
    expect(find.textContaining('مريض · اتضاف'), findsOneWidget);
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
