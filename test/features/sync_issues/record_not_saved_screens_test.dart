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
import 'package:synapse/features/booking/domain/entities/appointment_story.dart';
import 'package:synapse/features/booking/domain/usecases/appointment_story_usecase.dart';
import 'package:synapse/features/booking/presentation/manager/book_cubit.dart';
import 'package:synapse/features/booking/presentation/widgets/appointment_details_sheet.dart';
import 'package:synapse/features/treatment_plans/data/treatment_plans_datasource.dart';
import 'package:synapse/features/treatment_plans/domain/treatment_plan.dart';
import 'package:synapse/features/treatment_plans/presentation/treatment_plans_cubit.dart';
import 'package:synapse/features/treatment_plans/presentation/treatment_plans_section.dart';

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
  changes: <SyncIssueChange>[
    SyncIssueChange(table: 'appointments', op: 'PUT', recordId: 'a-1'),
    SyncIssueChange(table: 'treatment_plans', op: 'PUT', recordId: 'plan-1'),
  ],
);

class _Plans extends Fake implements TreatmentPlansDatasource {
  @override
  Stream<List<TreatmentPlan>> watchPlans(String contactId) =>
      Stream<List<TreatmentPlan>>.value(<TreatmentPlan>[
        TreatmentPlan(
          id: 'plan-1',
          contactId: contactId,
          title: 'Crown',
          status: PlanStatus.proposed,
          proposedAt: DateTime.utc(2026, 12, 1),
        ),
        TreatmentPlan(
          id: 'plan-2',
          contactId: contactId,
          title: 'Cleaning',
          status: PlanStatus.proposed,
          proposedAt: DateTime.utc(2026, 12, 2),
        ),
      ]);

  @override
  Future<String> currency() async => 'EGP';
}

class _Story extends Fake implements AppointmentStoryRepo {
  @override
  Stream<Either<Failure, AppointmentStory?>> watch(String appointmentId) =>
      Stream<Either<Failure, AppointmentStory?>>.value(
        Right<Failure, AppointmentStory?>(
          AppointmentStory(
            id: appointmentId,
            date: '2026-12-10',
            status: 'booked',
            source: 'phone',
            kind: 'visit',
            steps: const <StoryStep>[],
          ),
        ),
      );
}

/// F26 (QA2): the plan and the appointment say "not saved" on themselves, like the patient file does.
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

  testWidgets('only the plan whose change was refused shows the banner', (
    WidgetTester tester,
  ) async {
    final GoRouter router = GoRouter(
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (_, _) => Scaffold(
            body: SingleChildScrollView(
              child: TreatmentPlansSection(
                contactId: 'c1',
                canEdit: false,
                create: () => TreatmentPlansCubit(source: _Plans()),
              ),
            ),
          ),
        ),
      ],
    );
    await pumpApp(tester, router: router, settle: false);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey<String>('record_not_saved')), findsOneWidget);
  });

  testWidgets('the appointment story says not saved when its change was refused', (
    WidgetTester tester,
  ) async {
    final GoRouter router = GoRouter(
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (BuildContext context, _) => Scaffold(
            body: TextButton(
              onPressed: () => showAppointmentDetailsSheet(
                context,
                appointmentId: 'a-1',
                canSeeMoney: false,
                createCubit: () => AppointmentStoryCubit(
                  watchAppointmentStoryUsecase: WatchAppointmentStoryUsecase(repo: _Story()),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ],
    );
    await pumpApp(tester, router: router, settle: false);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('open'));
    for (int i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.byKey(const ValueKey<String>('record_not_saved')), findsOneWidget);
  });
}
