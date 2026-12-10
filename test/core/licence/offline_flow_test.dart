import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/single_child_widget.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/licence/domain/entities/licence_contact.dart';
import 'package:synapse/core/licence/domain/entities/licence_period.dart';
import 'package:synapse/core/licence/domain/entities/licence_strip.dart';
import 'package:synapse/core/licence/domain/entities/licence_view.dart';
import 'package:synapse/core/licence/domain/licence_repository.dart';
import 'package:synapse/core/licence/domain/trusted_clock.dart';
import 'package:synapse/core/licence/domain/usecases/watch_licence.dart';
import 'package:synapse/core/licence/presentation/licence_cubit.dart';
import 'package:synapse/core/licence/presentation/widgets/licence_app_strip.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/widgets/app_alert_strip.dart';

import '../../helpers/pump_app.dart';

class _Store implements LicenceClockStore {
  ClockSnapshot snap = const ClockSnapshot();
  @override
  Future<ClockSnapshot> load() async => snap;
  @override
  Future<void> save(ClockSnapshot snapshot) async => snap = snapshot;
}

class _Repo implements LicenceRepository {
  _Repo(this.rows, this.clockStore);
  final List<LicencePeriod> rows;
  @override
  final LicenceClockStore clockStore;
  DateTime? over;

  @override
  Stream<Either<Failure, List<LicencePeriod>>> watchPeriods() =>
      Stream<Either<Failure, List<LicencePeriod>>>.value(Right<Failure, List<LicencePeriod>>(rows));
  @override
  Stream<Either<Failure, LicenceContact>> watchContact() =>
      Stream<Either<Failure, LicenceContact>>.value(
        const Right<Failure, LicenceContact>(LicenceContact.builtIn),
      );
  @override
  Future<Either<Failure, DateTime?>> readOfflineOverDay() async => Right<Failure, DateTime?>(over);
  @override
  Future<Either<Failure, Unit>> writeOfflineOverDay(DateTime? day) async {
    over = day;
    return const Right<Failure, Unit>(unit);
  }

  @override
  Future<Either<Failure, DateTime?>> readReminded(String memberId) async =>
      const Right<Failure, DateTime?>(null);
  @override
  Future<Either<Failure, Unit>> writeReminded(String memberId, DateTime day) async =>
      const Right<Failure, Unit>(unit);
}

final LicencePeriod _row = LicencePeriod(
  id: 'p1',
  plan: 'standard',
  period: 'year',
  status: 'active',
  startsOn: DateTime.utc(2026),
  endsOn: DateTime.utc(2027, 12, 31),
  amountMinor: null,
  currency: 'EGP',
  createdAt: DateTime.utc(2026),
);

/// A PC that connected on 1 Nov 2026 (Cairo, UTC+2) and then goes offline.
class _Pc {
  _Pc() {
    clock = TrustedClock(pcNow: () => now, store: _Store(), runElapsed: () => Duration.zero);
    repo = _Repo(<LicencePeriod>[_row], _Store());
    watch = WatchLicence(
      repo: repo,
      clock: clock,
      zone: () => 'Africa/Cairo',
      dayChangeHour: () => 0,
      canManageClinic: () => true,
      ticks: ticks.stream,
      recheck: recheck.stream,
    );
  }

  DateTime now = DateTime.utc(2026, 11, 1, 8);
  late final TrustedClock clock;
  late final _Repo repo;
  late final WatchLicence watch;
  final StreamController<Object?> ticks = StreamController<Object?>.broadcast();
  final StreamController<Object?> recheck = StreamController<Object?>.broadcast();

  Future<void> boot() async {
    await clock.load();
    await clock.recordContact(now);
  }

  /// Moves the PC to [at] and returns the next view.
  Future<LicenceView> at(DateTime at) async {
    now = at;
    final Future<LicenceView> next = watch(params: const NoParams())
        .map((Either<Failure, LicenceView> r) => r.getOrElse(() => const LicenceView.open()))
        .first;
    return next;
  }
}

void main() {
  test(
    'day 10 warns, day 14 still writes, the next days turn read-only, contact restores',
    () async {
      final _Pc pc = _Pc();
      await pc.boot();

      final LicenceView d10 = await pc.at(DateTime.utc(2026, 11, 11, 8));
      expect(d10.offlineDays, 10);
      expect(d10.strip, isA<OfflineWarnStrip>());
      expect(d10.canWrite, isTrue);

      final LicenceView d14 = await pc.at(DateTime.utc(2026, 11, 15, 13));
      expect(d14.offlineDays, 14);
      expect(d14.canWrite, isTrue);

      // The first clinic day past the limit still writes: the stop never lands mid-day.
      final LicenceView d15 = await pc.at(DateTime.utc(2026, 11, 16, 8));
      expect(d15.offlineDays, 15);
      expect(d15.canWrite, isTrue);

      final LicenceView d16 = await pc.at(DateTime.utc(2026, 11, 17, 8));
      expect(d16.canWrite, isFalse);
      expect(d16.canPrint, isTrue);
      expect(d16.canExport, isTrue);
      expect(d16.strip, isA<OfflineReadOnlyStrip>());

      await pc.clock.recordContact(pc.now);
      final LicenceView back = await pc.at(DateTime.utc(2026, 11, 17, 9));
      expect(back.canWrite, isTrue);
      expect(back.offlineDays, 0);
      expect(back.strip, isA<NoStrip>());
    },
  );

  test('a PC clock set to 2010 shows the wrong-clock strip and does not extend the days', () async {
    final _Pc pc = _Pc();
    await pc.boot();
    final LicenceView before = await pc.at(DateTime.utc(2026, 11, 6, 8));
    await pc.clock.persist(); // the cubit saves the clock every minute
    final LicenceView wrong = await pc.at(DateTime.utc(2010));
    expect(wrong.clockLooksWrong, isTrue);
    expect(wrong.strip, isA<ClockWrongStrip>());
    expect(wrong.offlineDays, before.offlineDays);
  });

  for (final Locale l in const <Locale>[Locale('en'), Locale('ar', 'EG')]) {
    testWidgets('the offline strips read well in ${l.toLanguageTag()} at 1280 px', (
      WidgetTester tester,
    ) async {
      final StreamController<Either<Failure, LicenceView>> c =
          StreamController<Either<Failure, LicenceView>>.broadcast();
      final LicenceCubit cubit = LicenceCubit(watch: _Watch(c), tick: _Tick())..start();
      await pumpApp(
        tester,
        router: GoRouter(
          routes: <RouteBase>[
            GoRoute(
              path: '/',
              builder: (_, _) => const Scaffold(body: LicenceAppStrip()),
            ),
          ],
        ),
        locale: l,
        size: const Size(1280, 800),
        providers: <SingleChildWidget>[BlocProvider<LicenceCubit>.value(value: cubit)],
        settle: false,
      );
      for (final LicenceStrip s in const <LicenceStrip>[
        OfflineWarnStrip(10, 4),
        OfflineReadOnlyStrip(16),
        ClockWrongStrip(),
      ]) {
        c.add(Right<Failure, LicenceView>(const LicenceView.open().copyWith(strip: s)));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(AppAlertStrip), findsOneWidget);
        expect(find.textContaining(RegExp('[٠-٩]')), findsNothing);
        expect(find.textContaining('licence.'), findsNothing);
        expect(tester.takeException(), isNull);
      }
      await tester.runAsync(() async {
        await cubit.close();
        await c.close();
      });
    });
  }
}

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
