import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/single_child_widget.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/licence/domain/entities/licence_contact.dart';
import 'package:synapse/core/licence/domain/entities/licence_result.dart';
import 'package:synapse/core/licence/domain/entities/licence_state.dart';
import 'package:synapse/core/licence/domain/entities/licence_strip.dart';
import 'package:synapse/core/licence/domain/entities/licence_view.dart';
import 'package:synapse/core/licence/presentation/licence_cubit.dart';
import 'package:synapse/core/sync/domain/entities/sync_issue_entity.dart';
import 'package:synapse/core/sync/domain/entities/sync_status_entity.dart';
import 'package:synapse/core/sync/domain/params/discard_issue_params.dart';
import 'package:synapse/core/sync/domain/repo/sync_repo.dart';
import 'package:synapse/core/sync/domain/usecases/sync_usecases.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/features/sync_issues/presentation/manager/issue_action_cubit.dart';
import 'package:synapse/features/sync_issues/presentation/manager/sync_issues_cubit.dart';
import 'package:synapse/features/sync_issues/presentation/needs_attention_screen.dart';

import '../../helpers/pump_app.dart';

class _Repo implements SyncRepo {
  @override
  Future<Either<Failure, Unit>> dismissIssues({required DismissIssuesRequest request}) async =>
      const Right<Failure, Unit>(unit);

  @override
  Stream<Either<Failure, List<SyncIssueEntity>>> watchIssues({bool openOnly = true}) =>
      Stream<Either<Failure, List<SyncIssueEntity>>>.value(
        const Right<Failure, List<SyncIssueEntity>>(<SyncIssueEntity>[_issue]),
      );

  @override
  Future<Either<Failure, Unit>> retryIssue({required String issueId}) async =>
      const Right<Failure, Unit>(unit);

  @override
  Future<Either<Failure, Unit>> discardIssue({required DiscardIssueRequest request}) async =>
      const Right<Failure, Unit>(unit);

  @override
  Stream<Either<Failure, SyncStatusEntity>> watchStatus() => const Stream.empty();
}

const SyncIssueEntity _issue = SyncIssueEntity(
  id: 'i1',
  kind: 'contact_new',
  reasonCode: 'licence_ended',
  madeAt: null,
  attempts: 0,
  patientCode: 'MN-A-1',
  patientName: 'Hala Samir',
  memberId: 'mona',
  memberName: 'Mona',
);

class _Watch extends StreamUsecase<LicenceView, NoParams> {
  _Watch(this.controller);
  final StreamController<Either<Failure, LicenceView>> controller;
  @override
  Stream<Either<Failure, LicenceView>> call({required NoParams params}) => controller.stream;
}

class _Tick extends MainUsecase<Unit, NoParams> {
  @override
  Future<Either<Failure, Unit>> call({required NoParams params}) async =>
      const Right<Failure, Unit>(unit);
}

LicenceView _view(LicenceState state) {
  final bool write = state == LicenceState.active;
  return LicenceView(
    rule: LicenceResult(
      state: state,
      endsOn: DateTime.utc(2026, 11, 3),
      graceUntil: null,
      daysLeft: null,
      canWrite: write,
      canPrint: true,
      canExport: true,
      pendingStatus: null,
      hasRow: true,
    ),
    offlineDays: 0,
    offlineReadOnly: false,
    clockLooksWrong: false,
    strip: const NoStrip(),
    period: null,
    contact: LicenceContact.builtIn,
  );
}

void main() {
  testWidgets('a licence_ended item reads "The licence had ended"; Try again waits for renewal', (
    WidgetTester tester,
  ) async {
    final StreamController<Either<Failure, LicenceView>> licence =
        StreamController<Either<Failure, LicenceView>>.broadcast();
    final LicenceCubit licenceCubit = LicenceCubit(watch: _Watch(licence), tick: _Tick())..start();
    final _Repo repo = _Repo();
    final SyncIssuesCubit issues = SyncIssuesCubit(
      watchSyncIssuesUsecase: WatchSyncIssuesUsecase(repo: repo),
    )..watch();

    final GoRouter router = GoRouter(
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (_, _) => BlocProvider<SyncIssuesCubit>.value(
            value: issues,
            child: NeedsAttentionScreen(
              canDiscard: true,
              createAction: (List<String> ids) => IssueActionCubit(
                retryUsecase: RetrySyncIssueUsecase(repo: repo),
                discardUsecase: DiscardSyncIssueUsecase(repo: repo),
                issueIds: ids,
                memberId: 'sara',
              ),
            ),
          ),
        ),
      ],
    );
    await pumpApp(
      tester,
      router: router,
      size: const Size(1280, 800),
      providers: <SingleChildWidget>[BlocProvider<LicenceCubit>.value(value: licenceCubit)],
      settle: false,
    );
    licence.add(Right<Failure, LicenceView>(_view(LicenceState.expired)));
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.textContaining('Patient · Added'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('The licence had ended'), findsWidgets);
    expect(find.byKey(const ValueKey<String>('issue_licence_hint')), findsOneWidget);
    final Finder retry = find.byKey(const ValueKey<String>('issue_retry'));
    expect(tester.widget<AppButton>(retry).onPressed, isNull);

    licence.add(Right<Failure, LicenceView>(_view(LicenceState.active)));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey<String>('issue_licence_hint')), findsNothing);
    expect(tester.widget<AppButton>(retry).onPressed, isNotNull);

    await tester.runAsync(() async {
      await licenceCubit.close();
      await issues.close();
      await licence.close();
    });
  });
}
