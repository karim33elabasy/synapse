import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/app_gate/data/install_source_probe_impl.dart';
import 'package:synapse/core/app_gate/domain/app_updater.dart';
import 'package:synapse/core/app_gate/domain/entities/app_lease.dart';
import 'package:synapse/core/app_gate/domain/entities/gate_state.dart';
import 'package:synapse/core/app_gate/domain/install_source.dart';
import 'package:synapse/core/app_gate/presentation/app_gate_cubit.dart';
import 'package:synapse/core/app_gate/presentation/app_gate_layer.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';

import '../../helpers/pump_app.dart';

/// The gate notes every copy of the app reads (the PC's database): one stream for all windows.
class _Watch extends StreamUsecase<GateState, NoParams> {
  _Watch(this.source);
  final Stream<GateState> source;
  @override
  Stream<Either<Failure, GateState>> call({required NoParams params}) =>
      source.map(Right<Failure, GateState>.new);
}

class _Refresh extends MainUsecase<AppLease, NoParams> {
  int calls = 0;
  @override
  Future<Either<Failure, AppLease>> call({required NoParams params}) async {
    calls++;
    return const Left<Failure, AppLease>(NotFoundFailure());
  }
}

class _Dismiss extends MainUsecase<Unit, ({String name, String value})> {
  @override
  Future<Either<Failure, Unit>> call({required ({String name, String value}) params}) async =>
      const Right<Failure, Unit>(unit);
}

class _Updater implements AppUpdater {
  @override
  bool get canInstall => false;
  @override
  Stream<UpdateProgress> update(AppLease lease) => const Stream<UpdateProgress>.empty();
  @override
  Future<void> openWebsite(AppLease? lease) async {}
}

final AppLease lease = AppLease(
  orgId: 'o',
  deviceId: 'd',
  memberId: 'm',
  issuedAt: DateTime.utc(2026, 12, 1),
  validUntil: DateTime.utc(2026, 12, 31),
  maxOfflineDays: 30,
  minNow: const <String, String>{'default': '2.5.0'},
  minNext: const <String, String>{'default': '2.5.0'},
  enforceFrom: null,
  latestVersion: '2.5.0',
  storeUrl: 'https://apps.microsoft.com/detail/example',
  installAllowed: false,
);

AppGateCubit _cubitOn(Stream<GateState> s, _Refresh refresh) => AppGateCubit(
  watch: _Watch(s),
  refresh: refresh,
  dismiss: _Dismiss(),
  updater: _Updater(),
  version: '2.4.0',
  platform: 'windows',
)..start();

/// One window of the app: its own gate cubit (its own process) over the shared notes, and a screen with a button.
Widget _window(AppGateCubit cubit, String name, List<String> taps) => Expanded(
  child: BlocProvider<AppGateCubit>.value(
    value: cubit,
    child: AppGateLayer(
      child: Center(
        child: TextButton(onPressed: () => taps.add(name), child: Text('open $name')),
      ),
    ),
  ),
);

void main() {
  testWidgets('a lock shows in every window, hides the app and blocks its buttons', (
    WidgetTester t,
  ) async {
    final StreamController<GateState> notes = StreamController<GateState>.broadcast();
    final _Refresh refresh = _Refresh();
    final AppGateCubit a = _cubitOn(notes.stream, refresh);
    final AppGateCubit b = _cubitOn(notes.stream, refresh);
    final List<String> taps = <String>[];
    await pumpTranslatedComponent(
      t,
      SizedBox(
        height: 900,
        child: Row(children: <Widget>[_window(a, 'A', taps), _window(b, 'B', taps)]),
      ),
      size: const Size(1600, 1000),
    );
    notes.add(const GateState(version: '2.4.0', platform: 'windows'));
    await t.pump();
    await t.pump();
    expect(find.text('open A'), findsOneWidget);
    await t.tap(find.text('open B'));
    expect(taps, <String>['B']);

    notes.add(
      GateState(version: '2.4.0', platform: 'windows', lock: GateLock.offline, lease: lease),
    );
    await t.pump();
    await t.pump();
    expect(find.byKey(const ValueKey<String>('gate_lock_screen')), findsNWidgets(2));
    expect(find.text('open A'), findsNothing, reason: 'the app below is hidden');
    expect(find.text('Connect to the internet to continue'), findsNWidgets(2));
    // "Try again" asks the server.
    await t.tap(find.byKey(const ValueKey<String>('gate_try_again')).first);
    await t.pump();
    expect(refresh.calls, 1);

    // The version lock in both windows: current and required versions.
    notes.add(
      GateState(
        version: '2.4.0',
        platform: 'windows',
        lock: GateLock.version,
        requiredVersion: '2.5.0',
        lease: lease,
      ),
    );
    await t.pump();
    await t.pump();
    expect(find.text('This version is no longer supported'), findsNWidgets(2));
    expect(find.text('Required: 2.5.0 or newer'), findsNWidgets(2));
    expect(find.byKey(const ValueKey<String>('gate_update_now')), findsNWidgets(2));

    // Unlocked again: the app comes back where it was.
    notes.add(const GateState(version: '2.4.0', platform: 'windows'));
    await t.pump();
    await t.pump();
    expect(find.byKey(const ValueKey<String>('gate_lock_screen')), findsNothing);
    expect(find.text('open A'), findsOneWidget);
    await a.close();
    await b.close();
    await notes.close();
  });

  testWidgets('3 days or less: the red panel with the lock date, above the app', (
    WidgetTester t,
  ) async {
    final StreamController<GateState> notes = StreamController<GateState>.broadcast();
    final AppGateCubit a = _cubitOn(notes.stream, _Refresh());
    await pumpTranslatedComponent(
      t,
      SizedBox(height: 600, child: Row(children: <Widget>[_window(a, 'A', <String>[])])),
      size: const Size(1200, 800),
    );
    notes.add(
      GateState(
        version: '2.4.0',
        platform: 'windows',
        lockAt: DateTime.utc(2026, 12, 31, 10),
        daysLeft: 2,
        offlineLevel: OfflineLevel.red,
        lease: lease,
      ),
    );
    await t.pump();
    await t.pump();
    expect(find.byKey(const ValueKey<String>('gate_red_panel')), findsOneWidget);
    expect(find.textContaining('SYNAPSE will lock on 31 Dec 2026'), findsOneWidget);
    expect(find.text('open A'), findsOneWidget, reason: 'the app still works');
    // At 4 days there is no red panel.
    notes.add(
      const GateState(
        version: '2.4.0',
        platform: 'windows',
        daysLeft: 4,
        offlineLevel: OfflineLevel.notice,
      ),
    );
    await t.pump();
    await t.pump();
    expect(find.byKey(const ValueKey<String>('gate_red_panel')), findsNothing);
    await a.close();
    await notes.close();
  });

  for (final Locale locale in const <Locale>[Locale('en'), Locale('ar')]) {
    testWidgets(
      'store-only: install from Microsoft Store, the store button (${locale.languageCode})',
      (WidgetTester t) async {
        final StreamController<GateState> notes = StreamController<GateState>.broadcast();
        final AppGateCubit a = _cubitOn(notes.stream, _Refresh());
        final List<Uri> opened = <Uri>[];
        await pumpTranslatedComponent(
          t,
          SizedBox(
            height: 900,
            child: BlocProvider<AppGateCubit>.value(
              value: a,
              child: AppGateLayer(
                onOpen: (Uri u) async => opened.add(u),
                child: const SizedBox.shrink(),
              ),
            ),
          ),
          locale: locale,
          size: const Size(1200, 1000),
        );
        notes.add(
          GateState(version: '2.4.0', platform: 'windows', lock: GateLock.install, lease: lease),
        );
        await t.pump();
        await t.pump();
        expect(
          find.text(
            locale.languageCode == 'en'
                ? 'Install SYNAPSE from Microsoft Store'
                : 'يلزم تثبيت SYNAPSE من Microsoft Store',
          ),
          findsOneWidget,
        );
        await t.tap(find.byKey(const ValueKey<String>('gate_open_store')));
        expect(opened.single.host, 'apps.microsoft.com');
        await a.close();
        await notes.close();
      },
    );
  }

  group('install source mapping', () {
    test('Windows: no package is direct, our Store identity is store, another is sideload', () {
      expect(InstallSourceProbeImpl.windowsSource(null), InstallSources.direct);
      expect(
        InstallSourceProbeImpl.windowsSource('KarimElabasy.SynapseMedical_abc123'),
        InstallSources.store,
      );
      expect(InstallSourceProbeImpl.windowsSource('Someone.Else_xyz'), InstallSources.sideload);
    });

    test('Android and macOS answers from the channel', () {
      expect(
        InstallSourceProbeImpl.fromChannel(<String, String>{'source': 'play'}).source,
        'store',
      );
      final InstallEvidence e = InstallSourceProbeImpl.fromChannel(<String, String>{
        'source': 'appstore',
        'app_transaction': 'a.b.c',
      });
      expect(e.source, 'store');
      expect(e.toBody(), <String, String>{'source': 'store', 'app_transaction': 'a.b.c'});
      expect(
        InstallSourceProbeImpl.fromChannel(<String, String>{'source': 'direct'}).source,
        'direct',
      );
      expect(InstallSourceProbeImpl.fromChannel(null).source, 'unknown');
    });

    test('a mocked channel: Android asks for a Play Integrity token with the nonce', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      const MethodChannel channel = MethodChannel('synapse/install_source');
      Object? args;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        (MethodCall call) async {
          args = call.arguments;
          return <String, String>{'source': 'play', 'integrity_token': 'tok'};
        },
      );
      final InstallEvidence e = await InstallSourceProbeImpl(os: 'android').read(nonce: 'n1');
      expect(args, <String, Object?>{'nonce': 'n1'});
      expect(e.toBody(), <String, String>{'source': 'store', 'integrity_token': 'tok'});
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      );
      // A build without the channel answers unknown, never throws.
      expect((await InstallSourceProbeImpl(os: 'android').read()).source, 'unknown');
      expect((await InstallSourceProbeImpl(os: 'linux').read()).source, 'direct');
    });

    test('the nonce matches the lease function (same input, same text)', () {
      // supabase/functions/_shared/install_source.ts integrityNonce: base64url(sha256("<device>:<10-minute window>")).
      final String n = InstallSourceProbeImpl.integrityNonce(
        'dev-1',
        DateTime.utc(2026, 12, 6, 10),
      );
      expect(n, isNot(contains('=')));
      expect(n.length, 43);
      expect(InstallSourceProbeImpl.integrityNonce('dev-1', DateTime.utc(2026, 12, 6, 10, 9)), n);
    });
  });
}
