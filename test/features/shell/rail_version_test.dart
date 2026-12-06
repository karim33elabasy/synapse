import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/app_gate/domain/app_updater.dart';
import 'package:synapse/core/app_gate/domain/entities/app_lease.dart';
import 'package:synapse/core/app_gate/domain/entities/gate_state.dart';
import 'package:synapse/core/app_gate/presentation/app_gate_cubit.dart';
import 'package:synapse/core/config/app_version.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/router/app_router.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/features/shell/presentation/widgets/rail_version.dart';

import '../../helpers/fake_patients.dart';
import '../../helpers/pubspec_version.dart';
import '../../helpers/pump_app.dart';

class _Watch extends StreamUsecase<GateState, NoParams> {
  _Watch(this.source);
  final Stream<GateState> source;
  @override
  Stream<Either<Failure, GateState>> call({required NoParams params}) =>
      source.map(Right<Failure, GateState>.new);
}

class _Refresh extends MainUsecase<AppLease, NoParams> {
  @override
  Future<Either<Failure, AppLease>> call({required NoParams params}) async =>
      const Left<Failure, AppLease>(NotFoundFailure());
}

class _Dismiss extends MainUsecase<Unit, ({String name, String value})> {
  @override
  Future<Either<Failure, Unit>> call({required ({String name, String value}) params}) async =>
      const Right<Failure, Unit>(unit);
}

class _Updater implements AppUpdater {
  final List<String> updates = <String>[];
  @override
  bool get canInstall => true;
  @override
  Stream<UpdateProgress> update(AppLease lease) {
    updates.add(lease.latestVersion);
    return const Stream<UpdateProgress>.empty();
  }

  @override
  Future<void> openWebsite(AppLease? lease) async {}
}

final AppLease _lease = AppLease(
  orgId: 'o',
  deviceId: 'd',
  memberId: 'm',
  issuedAt: DateTime.utc(2026, 12, 1),
  validUntil: DateTime.utc(2026, 12, 31),
  maxOfflineDays: 30,
  minNow: const <String, String>{'default': '2.0.0'},
  minNext: const <String, String>{'default': '2.0.0'},
  enforceFrom: null,
  latestVersion: '9.1.0',
  storeUrl: null,
  installAllowed: true,
);

void main() {
  testWidgets('the expanded rail shows SYNAPSE and pubspec.yaml\'s version', (
    WidgetTester t,
  ) async {
    registerFakeLocator();
    addTearDown(getIt.reset);
    await pumpApp(t, router: AppRouter.create(), size: const Size(1366, 768));
    final String v = pubspecVersion().name;
    expect(AppVersion.current, v);
    expect(find.text('SYNAPSE $v'), findsOneWidget);
    expect(
      t.getSize(find.byKey(const ValueKey<String>('rail_version'))).height,
      greaterThanOrEqualTo(44),
    );
    expect(t.takeException(), isNull);
  });

  testWidgets('the collapsed rail shows the number alone, in Western digits in Arabic', (
    WidgetTester t,
  ) async {
    registerFakeLocator();
    addTearDown(getIt.reset);
    await pumpApp(
      t,
      router: AppRouter.create(),
      size: const Size(1024, 768),
      locale: const Locale('ar'),
    );
    final String v = pubspecVersion().name;
    expect(find.text(v), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  for (final Locale locale in const <Locale>[Locale('en'), Locale('ar')]) {
    for (final bool expanded in <bool>[true, false]) {
      testWidgets(
        'a newer version shows the update mark (${locale.languageCode}, expanded $expanded)',
        (WidgetTester t) async {
          final StreamController<GateState> gate = StreamController<GateState>();
          addTearDown(gate.close);
          final _Updater updater = _Updater();
          final AppGateCubit cubit = AppGateCubit(
            watch: _Watch(gate.stream),
            refresh: _Refresh(),
            dismiss: _Dismiss(),
            updater: updater,
            version: '2.3.0',
            platform: 'windows',
          )..start();
          addTearDown(cubit.close);
          int opened = 0;
          await pumpTranslatedComponent(
            t,
            BlocProvider<AppGateCubit>.value(
              value: cubit,
              child: Align(
                alignment: AlignmentDirectional.bottomStart,
                child: SizedBox(
                  width: expanded ? 208 : 48,
                  child: RailVersion(expanded: expanded, version: '2.3.0', onOpen: () => opened++),
                ),
              ),
            ),
            locale: locale,
          );
          expect(find.byKey(const ValueKey<String>('rail_update')), findsNothing);

          gate.add(
            GateState(version: '2.3.0', platform: 'windows', updateAvailable: true, lease: _lease),
          );
          await t.pump();
          await t.pump();
          expect(find.byKey(const ValueKey<String>('rail_update_dot')), findsOneWidget);
          if (expanded) {
            expect(
              find.text(locale.languageCode == 'ar' ? 'تحديث متاح' : 'Update available'),
              findsOneWidget,
            );
            expect(find.text('SYNAPSE 2.3.0'), findsOneWidget);
          } else {
            expect(find.text('2.3.0'), findsOneWidget);
          }
          expect(
            t.getSize(find.byKey(const ValueKey<String>('rail_update'))).height,
            greaterThanOrEqualTo(44),
          );
          expect(t.takeException(), isNull);

          await t.tap(find.byKey(const ValueKey<String>('rail_update')));
          await t.pump();
          expect(updater.updates, <String>['9.1.0'], reason: 'the gate\'s update flow');
          await t.tap(find.byKey(const ValueKey<String>('rail_version')));
          expect(opened, 1);

          // Locked: the lock screen offers the update, the rail does not.
          gate.add(
            GateState(
              version: '2.3.0',
              platform: 'windows',
              updateAvailable: true,
              lock: GateLock.offline,
              lease: _lease,
            ),
          );
          await t.pump();
          await t.pump();
          expect(find.byKey(const ValueKey<String>('rail_update')), findsNothing);
        },
      );
    }
  }
}
