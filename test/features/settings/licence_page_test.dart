import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/single_child_widget.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/licence/domain/entities/licence_contact.dart';
import 'package:synapse/core/licence/domain/entities/licence_period.dart';
import 'package:synapse/core/licence/domain/entities/licence_result.dart';
import 'package:synapse/core/licence/domain/entities/licence_state.dart';
import 'package:synapse/core/licence/domain/entities/licence_strip.dart';
import 'package:synapse/core/licence/domain/entities/licence_view.dart';
import 'package:synapse/core/licence/domain/licence_repository.dart';
import 'package:synapse/core/licence/domain/usecases/watch_licence_history.dart';
import 'package:synapse/core/licence/presentation/licence_cubit.dart';
import 'package:synapse/core/strings/licence_strings.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/settings/presentation/licence_page.dart';
import 'package:synapse/features/settings/presentation/manager/licence_page_cubit.dart';

import '../../helpers/pump_app.dart';

class _Watch extends StreamUsecase<LicenceView, NoParams> {
  _Watch(this.view);
  final LicenceView view;
  @override
  Stream<Either<Failure, LicenceView>> call({required NoParams params}) =>
      Stream<Either<Failure, LicenceView>>.multi((
        StreamController<Either<Failure, LicenceView>> c,
      ) {
        c.add(Right<Failure, LicenceView>(view));
      });
}

class _Tick extends MainUsecase<Unit, NoParams> {
  @override
  Future<Either<Failure, Unit>> call({required NoParams params}) async =>
      const Right<Failure, Unit>(unit);
}

class _History implements WatchLicenceHistory {
  _History(this.rows);
  final List<LicencePeriod> rows;
  @override
  LicenceRepository get repo => throw UnimplementedError();
  @override
  Stream<Either<Failure, List<LicencePeriod>>> call({required NoParams params}) =>
      Stream<Either<Failure, List<LicencePeriod>>>.multi((
        StreamController<Either<Failure, List<LicencePeriod>>> c,
      ) {
        c.add(Right<Failure, List<LicencePeriod>>(rows));
      });
}

LicencePeriod _p(String id, String start, String end, int? minor, {String status = 'active'}) =>
    LicencePeriod(
      id: id,
      plan: 'yearly',
      period: 'yearly',
      status: status,
      startsOn: DateTime.parse(start),
      endsOn: DateTime.parse(end),
      amountMinor: minor,
      currency: 'EGP',
      createdAt: DateTime.parse(start),
    );

LicenceView _view() => LicenceView(
  rule: LicenceResult(
    state: LicenceState.active,
    endsOn: DateTime.utc(2027, 3, 1),
    graceUntil: null,
    daysLeft: 100,
    canWrite: true,
    canPrint: true,
    canExport: true,
    pendingStatus: null,
    hasRow: true,
  ),
  offlineDays: 0,
  offlineReadOnly: false,
  clockLooksWrong: false,
  strip: const NoStrip(),
  period: _p('a', '2026-03-01', '2027-03-01', 1200000),
  contact: LicenceContact.builtIn,
);

final List<Future<void> Function()> _closers = <Future<void> Function()>[];

void _tw(String name, Future<void> Function(WidgetTester tester) body) {
  testWidgets(name, (WidgetTester tester) async {
    await body(tester);
    await tester.runAsync(() async {
      for (final Future<void> Function() c in _closers) {
        await c();
      }
    });
    _closers.clear();
  });
}

Future<void> _open(WidgetTester tester, {required bool details, Locale? locale}) async {
  final LicenceCubit licence = LicenceCubit(watch: _Watch(_view()), tick: _Tick())..start();
  final LicencePageCubit page = LicencePageCubit(
    watchHistory: _History(<LicencePeriod>[
      _p('a', '2026-03-01', '2027-03-01', 1200000),
      _p('b', '2027-03-02', '2028-03-01', 1300000),
    ]),
  )..watch();
  await pumpApp(
    tester,
    router: GoRouter(
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (_, _) => MultiBlocProvider(
            providers: <SingleChildWidget>[BlocProvider<LicencePageCubit>.value(value: page)],
            child: Scaffold(body: LicencePage(canSeeDetails: details)),
          ),
        ),
      ],
    ),
    locale: locale ?? const Locale('en'),
    size: const Size(1280, 800),
    providers: <SingleChildWidget>[BlocProvider<LicenceCubit>.value(value: licence)],
    settle: false,
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  _closers.add(() async {
    await licence.close();
    await page.close();
  });
}

void main() {
  _tw('owner sees plan, next period and history with amounts', (WidgetTester tester) async {
    await _open(tester, details: true);
    expect(find.byKey(const ValueKey<String>('licence_renew')), findsOneWidget);
    expect(find.text(LicenceStrings.stateActive.tr()), findsWidgets);
    expect(find.textContaining('12,000'), findsOneWidget);
    expect(find.textContaining('13,000'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('licence_next')), findsOneWidget);
    expect(find.text(LicenceStrings.pageHistory.tr()), findsOneWidget);
  });

  _tw('a receptionist sees only the state', (WidgetTester tester) async {
    await _open(tester, details: false);
    expect(find.byKey(const ValueKey<String>('licence_state')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('licence_renew')), findsNothing);
    expect(find.byKey(const ValueKey<String>('licence_plan')), findsNothing);
    expect(find.text(LicenceStrings.pageHistory.tr()), findsNothing);
    expect(find.textContaining('12,000'), findsNothing);
  });

  _tw('Arabic renders the same facts', (WidgetTester tester) async {
    await _open(tester, details: true, locale: const Locale('ar', 'EG'));
    expect(find.byKey(const ValueKey<String>('licence_renew')), findsOneWidget);
    expect(find.textContaining('12,000'), findsOneWidget);
    expect(find.textContaining(RegExp('[٠-٩]')), findsNothing);
  });
}
