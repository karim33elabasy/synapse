import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/router/app_router.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/features/setup/domain/setup_repo.dart';
import 'package:synapse/features/setup/domain/setup_status.dart';
import 'package:synapse/features/setup/domain/setup_usecases.dart';
import 'package:synapse/features/setup/presentation/setup_banner.dart';
import 'package:synapse/features/setup/presentation/setup_screen.dart';

import '../../helpers/fake_patients.dart';
import '../../helpers/pump_app.dart';

/// The setup progress kept in memory: every change is sent to the watchers, like the local database.
class _Repo implements SetupRepo {
  _Repo(this.status);

  SetupStatus status;
  final StreamController<Either<Failure, SetupStatus>> _out =
      StreamController<Either<Failure, SetupStatus>>.broadcast();

  void set(SetupStatus next) {
    status = next;
    _out.add(Right<Failure, SetupStatus>(next));
  }

  SetupStatus _copy({Set<SetupStep>? confirmed, SetupPage? page, bool? dismissed}) => SetupStatus(
    regionSaved: status.regionSaved,
    services: status.services,
    unpriced: status.unpriced,
    doctors: status.doctors,
    doctorsWithoutHours: status.doctorsWithoutHours,
    staff: status.staff,
    bookings: status.bookings,
    dismissed: dismissed ?? status.dismissed,
    moneySaved: status.moneySaved,
    confirmed: confirmed ?? status.confirmed,
    page: page ?? status.page,
  );

  @override
  Stream<Either<Failure, SetupStatus>> watch() async* {
    yield Right<Failure, SetupStatus>(status);
    yield* _out.stream;
  }

  @override
  Future<Either<Failure, Unit>> setDismissed(bool dismissed) async {
    set(_copy(dismissed: dismissed));
    return const Right<Failure, Unit>(unit);
  }

  @override
  Future<Either<Failure, Unit>> setPage(SetupPage page) async {
    set(_copy(page: page));
    return const Right<Failure, Unit>(unit);
  }

  @override
  Future<Either<Failure, Unit>> confirm(SetupStep step) async {
    set(_copy(confirmed: <SetupStep>{...status.confirmed, step}));
    return const Right<Failure, Unit>(unit);
  }
}

SetupStatus _status({
  int services = 0,
  int unpriced = 0,
  int doctors = 0,
  int noHours = 0,
  int staff = 1,
  SetupPage? page,
  Set<SetupStep> confirmed = const <SetupStep>{},
}) => SetupStatus(
  regionSaved: false,
  services: services,
  unpriced: unpriced,
  doctors: doctors,
  doctorsWithoutHours: noHours,
  staff: staff,
  bookings: 0,
  dismissed: false,
  confirmed: confirmed,
  page: page,
);

ValueKey<String> _k(String s) => ValueKey<String>(s);

void main() {
  late _Repo repo;

  void register(SetupStatus status) {
    repo = _Repo(status);
    registerFakeLocator();
    getIt.registerSingleton<SetupRepo>(repo);
    getIt.registerLazySingleton(() => WatchSetupStatusUsecase(repo: getIt()));
    getIt.registerLazySingleton(() => SetSetupDismissedUsecase(repo: getIt()));
    getIt.registerLazySingleton(() => SetSetupPageUsecase(repo: getIt()));
    getIt.registerLazySingleton(() => ConfirmSetupStepUsecase(repo: getIt()));
  }

  tearDown(() => getIt.reset());

  Future<void> next(WidgetTester tester) async {
    await tester.tap(find.byKey(_k('setup_next')));
    await tester.pumpAndSettle();
  }

  testWidgets('the owner walks every page by pressing Next; kept settings are marked done', (
    WidgetTester tester,
  ) async {
    register(_status());
    await pumpApp(tester, router: AppRouter.create(initialLocation: '/setup'));

    // Page 1: one plain question, the step counter, and the recommended setting already chosen.
    expect(find.text('Step 1 of 8'), findsOneWidget);
    expect(find.text('Where is your clinic, and how do you write the time?'), findsOneWidget);
    expect(find.textContaining('Why it matters:'), findsOneWidget);
    expect(find.byKey(_k('setup_recommended')), findsOneWidget);
    expect(find.text('Use the recommended setting'), findsOneWidget);
    expect(find.byKey(_k('setup_back')), findsNothing, reason: 'nothing before the first page');
    expect(find.byKey(_k('setup_step_basics_done')), findsNothing);

    await next(tester);
    expect(find.text('Step 2 of 8'), findsOneWidget);
    expect(find.text('What does your clinic offer?'), findsOneWidget);
    // Pressing Next accepted the country and time as they are.
    expect(repo.status.confirmed, contains(SetupStep.region));
    expect(find.byKey(_k('setup_step_basics_done')), findsOneWidget);
    // A page that needs data is skipped by Next and stays open.
    expect(find.text('No services yet.'), findsOneWidget);
    expect(find.textContaining('Press Next to skip it'), findsOneWidget);

    await next(tester);
    expect(find.text('Who are your doctors, and when do they work?'), findsOneWidget);
    expect(find.byKey(_k('setup_step_specialties_done')), findsNothing);
    await next(tester);
    expect(find.text('How much does each service cost?'), findsOneWidget);
    await next(tester);
    expect(find.text('How does your clinic work day to day?'), findsOneWidget);
    await next(tester);
    expect(find.text('How do patients pay, and who counts the drawer?'), findsOneWidget);
    expect(repo.status.confirmed, contains(SetupStep.workStyle));
    await next(tester);
    expect(find.text('Who else will use the app?'), findsOneWidget);
    expect(repo.status.confirmed, contains(SetupStep.money));
    await next(tester);

    // The last page says what is done and what is missing, with one button per missing page.
    expect(find.text('Step 8 of 8'), findsOneWidget);
    expect(find.text('Almost there'), findsOneWidget);
    expect(find.textContaining('3 steps still need you'), findsOneWidget);
    expect(find.byKey(_k('setup_next')), findsNothing);
    expect(find.byKey(_k('setup_finish')), findsOneWidget);
    expect(find.byKey(_k('setup_step_work_done')), findsOneWidget);
    expect(find.byKey(_k('setup_step_money_done')), findsOneWidget);
    expect(find.byKey(_k('setup_step_doctors_done')), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(_k('setup_summary_doctors')),
        matching: find.text('Still missing'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: find.byKey(_k('setup_summary_basics')), matching: find.text('Done')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: find.byKey(_k('setup_summary_staff')), matching: find.text('Optional')),
      findsOneWidget,
    );
    expect(find.byKey(_k('setup_open_desk')), findsOneWidget);
    expect(find.byKey(_k('setup_open_firstBooking')), findsOneWidget);

    // "Complete it" jumps to the missing page; Back walks the other way.
    await tester.ensureVisible(find.byKey(_k('setup_fix_doctors')));
    await tester.tap(find.byKey(_k('setup_fix_doctors')));
    await tester.pumpAndSettle();
    expect(find.text('Step 3 of 8'), findsOneWidget);
    await tester.tap(find.byKey(_k('setup_back')));
    await tester.pumpAndSettle();
    expect(find.text('Step 2 of 8'), findsOneWidget);
    expect(repo.status.page, SetupPage.specialties, reason: 'the page is remembered on this PC');
  });

  testWidgets('the guide opens where the owner left off, and live data marks a page done', (
    WidgetTester tester,
  ) async {
    register(_status(page: SetupPage.doctors));
    await pumpApp(tester, router: AppRouter.create(initialLocation: '/setup'));
    expect(find.text('Step 3 of 8'), findsOneWidget);
    expect(find.text('No doctors yet.'), findsOneWidget);
    expect(find.text('To do'), findsOneWidget);

    repo.set(_status(page: SetupPage.doctors, doctors: 2, noHours: 1));
    await tester.pumpAndSettle();
    expect(find.text('2 doctors added.'), findsOneWidget);
    expect(find.text('1 doctors have no working hours yet.'), findsOneWidget);
    expect(find.byKey(_k('setup_step_doctors_done')), findsNothing);

    repo.set(_status(page: SetupPage.doctors, doctors: 2));
    await tester.pumpAndSettle();
    expect(find.text('Every doctor has working hours.'), findsOneWidget);
    expect(find.byKey(_k('setup_step_doctors_done')), findsOneWidget);
    expect(
      find.descendant(of: find.byKey(_k('setup_state_doctors')), matching: find.text('Done')),
      findsOneWidget,
    );
  });

  testWidgets('every page explains itself behind an info icon', (WidgetTester tester) async {
    register(_status(page: SetupPage.prices, services: 3, unpriced: 2));
    await pumpApp(tester, router: AppRouter.create(initialLocation: '/setup'));
    expect(find.text('2 services still need a price.'), findsOneWidget);
    final Finder tip = find.descendant(
      of: find.byKey(_k('setup_page_body_prices')),
      matching: find.byType(AppInfoTip),
    );
    expect(tip, findsOneWidget);
    await tester.tap(tip);
    await tester.pump();
    expect(find.textContaining('press Enter to jump to the next one'), findsOneWidget);
  });

  testWidgets('a page opens its screen and the owner finishes from the last page', (
    WidgetTester tester,
  ) async {
    register(_status(page: SetupPage.finish, services: 2, doctors: 1));
    final GoRouter router = AppRouter.create(initialLocation: '/setup');
    await pumpApp(tester, router: router);
    expect(find.byKey(_k('setup_finish')), findsOneWidget);
    await tester.tap(find.byKey(_k('setup_finish')));
    await tester.pumpAndSettle();
    expect(repo.status.dismissed, isTrue);
    expect(router.routerDelegate.currentConfiguration.uri.path, isNot('/setup'));
  });

  testWidgets('a member who may not change settings sees only the pages of their role', (
    WidgetTester tester,
  ) async {
    register(_status());
    final SetupCubit cubit = SetupCubit(
      watchUsecase: getIt(),
      dismissUsecase: getIt(),
      setPageUsecase: getIt(),
      confirmUsecase: getIt(),
    )..watch();
    addTearDown(cubit.close);
    final GoRouter router = GoRouter(
      initialLocation: '/setup',
      routes: <RouteBase>[
        GoRoute(
          path: '/setup',
          builder: (_, _) => Material(
            child: BlocProvider<SetupCubit>.value(
              value: cubit,
              child: const SetupScreen(access: SetupAccess(clinic: false, staff: false)),
            ),
          ),
        ),
      ],
    );
    await pumpApp(tester, router: router);
    expect(find.text('Step 1 of 5'), findsOneWidget);
    expect(find.text('What does your clinic offer?'), findsOneWidget);
    expect(find.byKey(_k('setup_step_basics')), findsNothing);
    expect(find.byKey(_k('setup_step_money')), findsNothing);
    expect(find.byKey(_k('setup_step_staff')), findsNothing);
    expect(find.byKey(_k('setup_step_doctors')), findsOneWidget);
  });

  testWidgets('the bar above every screen names what is missing and has one button to continue', (
    WidgetTester tester,
  ) async {
    register(
      _status(page: SetupPage.doctors, doctors: 1, confirmed: <SetupStep>{SetupStep.region}),
    );
    final GoRouter router = GoRouter(
      initialLocation: '/doctors',
      routes: <RouteBase>[
        GoRoute(
          path: '/doctors',
          builder: (_, GoRouterState s) => Material(
            child: SetupBanner(
              location: s.uri.path,
              watchUsecase: getIt(),
              finishUsecase: getIt(),
              child: const Text('the doctors screen'),
            ),
          ),
        ),
        GoRoute(path: '/setup', builder: (_, _) => const Text('the guide')),
      ],
    );
    await pumpApp(tester, router: router);
    expect(find.byKey(_k('setup_banner')), findsOneWidget);
    expect(find.text('Clinic setup: 2 of 7 steps done'), findsOneWidget);
    expect(
      find.text(
        'Still missing: Specialties and services · Prices · How the clinic works · Payments and cash',
      ),
      findsOneWidget,
    );
    // The doctors page is done, so the one button goes on to the next question.
    expect(find.text('Next: Prices'), findsOneWidget);
    await tester.tap(find.byKey(_k('setup_banner_continue')));
    await tester.pumpAndSettle();
    expect(find.text('the guide'), findsOneWidget);
  });
}
