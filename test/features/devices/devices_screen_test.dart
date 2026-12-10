import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/features/devices/domain/clinic_device.dart';
import 'package:synapse/features/devices/domain/devices_repo.dart';
import 'package:synapse/features/devices/domain/devices_usecases.dart';
import 'package:synapse/features/devices/presentation/devices_cubit.dart';
import 'package:synapse/features/devices/presentation/devices_screen.dart';

import '../../helpers/pump_app.dart';

final DateTime _now = DateTime.utc(2026, 11, 27, 10);

class _Repo implements DevicesRepo {
  Failure? failure;
  List<ClinicDevice> devices = <ClinicDevice>[
    ClinicDevice(
      id: 'd1',
      name: 'Reception',
      code: 'A',
      branchName: 'Main',
      os: 'windows',
      osVersion: '10',
      appVersion: '2.1.0',
      lastSeenAt: _now.subtract(const Duration(minutes: 2)),
      members: const <String>['Mona'],
      clockSkewMs: 12 * 60000,
    ),
    ClinicDevice(
      id: 'd2',
      name: 'Owner laptop',
      code: 'B',
      lastSeenAt: _now.subtract(const Duration(days: 3)),
    ),
  ];
  final List<String> calls = <String>[];

  @override
  Future<Either<Failure, List<ClinicDevice>>> list() async => failure != null
      ? Left<Failure, List<ClinicDevice>>(failure!)
      : Right<Failure, List<ClinicDevice>>(devices);

  @override
  Future<Either<Failure, Unit>> rename({required String deviceId, required String name}) async {
    calls.add('rename:$deviceId:$name');
    return const Right<Failure, Unit>(unit);
  }

  @override
  Future<Either<Failure, Unit>> remove({
    required String deviceId,
    required String reason,
    required RevokeMode mode,
  }) async {
    calls.add('remove:$deviceId:$reason:${mode.value}');
    return const Right<Failure, Unit>(unit);
  }
}

/// The web-access card reads the clinic's settings from the local database; these tests have none.
class _NoDb implements AppDatabase {
  @override
  Stream<List<DbRow>> watch(
    String sql, {
    List<Object?> parameters = const <Object?>[],
    Duration? throttle,
  }) => const Stream<List<DbRow>>.empty();

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

/// Review D item 19: Settings › Devices.
void main() {
  setUp(() {
    if (!getIt.isRegistered<AppDatabase>()) {
      getIt.registerSingleton<AppDatabase>(_NoDb());
    }
  });
  tearDown(() async => getIt.reset());

  test('a device row reads the server list', () {
    final ClinicDevice d = ClinicDevice.fromJson(const <String, dynamic>{
      'id': 'x',
      'name': 'Desk',
      'code': 'C',
      'os': 'windows',
      'last_seen_at': '2026-11-27T09:58:00Z',
      'retired_at': '2026-11-27T09:59:00Z',
      'revoke_mode': 'replaced',
      'revoke_cut_at': '2026-11-28T09:59:00Z',
      'clock_skew_ms': -400000,
      'members': <Map<String, Object?>>[
        <String, Object?>{'id': 'm', 'name': 'Mona'},
      ],
    });
    expect(d.removed, isTrue);
    expect(d.revokeMode, RevokeMode.replaced);
    expect(d.leavingAt(_now), isTrue);
    expect(d.onlineAt(_now), isFalse);
    expect(d.clockOffMinutes, 7);
    expect(d.members, <String>['Mona']);
  });

  testWidgets('this PC cannot remove itself; another PC is removed after its name is typed', (
    WidgetTester tester,
  ) async {
    await setSurface(tester, const Size(1200, 2400));
    final _Repo repo = _Repo();
    final DevicesCubit cubit = DevicesCubit(
      listUsecase: ListDevicesUsecase(repo: repo),
      renameUsecase: RenameDeviceUsecase(repo: repo),
      removeUsecase: RemoveDeviceUsecase(repo: repo),
    );
    await cubit.load();
    await pumpTranslatedComponent(
      tester,
      BlocProvider<DevicesCubit>.value(
        value: cubit,
        child: DevicesScreen(thisDeviceId: 'd1', now: () => _now),
      ),
      size: const Size(1200, 2400),
    );
    await tester.pumpAndSettle();
    expect(find.text('Online now'), findsOneWidget);
    expect(find.text('This PC'), findsOneWidget);
    expect(find.text('Clock 12 minutes off'), findsOneWidget);
    expect(find.text('Signed in: Mona'), findsOneWidget);
    expect(
      tester.widget<AppButton>(find.byKey(const ValueKey<String>('device_remove_A'))).onPressed,
      isNull,
    );

    await tester.tap(find.byKey(const ValueKey<String>('device_remove_B')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lost or stolen: cut it off now'));
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey<String>('device_remove_reason')),
        matching: find.byType(TextField),
      ),
      'the PC was stolen',
    );
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey<String>('device_remove_confirm')),
        matching: find.byType(TextField),
      ),
      'owner laptop',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('device_remove_confirm_button')));
    await tester.pumpAndSettle();
    expect(repo.calls, <String>['remove:d2:the PC was stolen:stolen']);
    await cubit.close();
  });

  DevicesCubit cubitOf(_Repo repo) => DevicesCubit(
    listUsecase: ListDevicesUsecase(repo: repo),
    renameUsecase: RenameDeviceUsecase(repo: repo),
    removeUsecase: RemoveDeviceUsecase(repo: repo),
  );

  test('stale: not seen for over 14 days, or a version far behind the newest', () {
    ClinicDevice dev(String? v, int days) => ClinicDevice(
      id: 'x',
      name: 'n',
      code: 'c',
      appVersion: v,
      lastSeenAt: _now.subtract(Duration(days: days)),
    );
    expect(dev('2.5.0', 3).staleAt(_now, newest: '2.5.0'), isFalse);
    expect(dev('2.5.0', 15).staleAt(_now, newest: '2.5.0'), isTrue);
    expect(dev('2.3.0', 3).staleAt(_now, newest: '2.5.0'), isTrue);
    expect(dev('2.4.0', 3).staleAt(_now, newest: '2.5.0'), isFalse);
    expect(dev('0.2.0', 3).staleAt(_now, newest: '2.5.0'), isTrue);
    expect(dev(null, 3).staleAt(_now, newest: '2.5.0'), isFalse);
    expect(ClinicDevice.newestOf(<String?>['2.1.0', '2.5.2', null, 'x']), '2.5.0');
  });

  testWidgets('a refused list says who may see it, with a working retry', (
    WidgetTester tester,
  ) async {
    await setSurface(tester, const Size(1200, 2400));
    final _Repo repo = _Repo()..failure = const NotAllowedFailure();
    final DevicesCubit cubit = cubitOf(repo);
    await cubit.load();
    await pumpTranslatedComponent(
      tester,
      BlocProvider<DevicesCubit>.value(
        value: cubit,
        child: DevicesScreen(thisDeviceId: 'd1', now: () => _now),
      ),
      size: const Size(1200, 2400),
    );
    await tester.pumpAndSettle();
    expect(find.text('Only members with Manage devices can see this list'), findsOneWidget);
    expect(find.textContaining('need the internet'), findsNothing);
    repo.failure = null;
    await tester.tap(find.byKey(const ValueKey<String>('devices_retry')));
    await tester.pumpAndSettle();
    expect(find.text('Reception (A)'), findsOneWidget);
    await cubit.close();
  });

  testWidgets('offline is told apart from a server problem', (WidgetTester tester) async {
    await setSurface(tester, const Size(1200, 2400));
    final _Repo repo = _Repo()..failure = const NeedsInternetFailure();
    final DevicesCubit cubit = cubitOf(repo);
    await cubit.load();
    await pumpTranslatedComponent(
      tester,
      BlocProvider<DevicesCubit>.value(
        value: cubit,
        child: DevicesScreen(thisDeviceId: 'd1', now: () => _now),
      ),
      size: const Size(1200, 2400),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('No internet'), findsOneWidget);
    await cubit.close();
  });

  testWidgets('a stale PC shows the badge and one step to sign out and wipe', (
    WidgetTester tester,
  ) async {
    await setSurface(tester, const Size(1200, 2400));
    final _Repo repo = _Repo();
    repo.devices = <ClinicDevice>[
      ...repo.devices,
      ClinicDevice(
        id: 'd3',
        name: 'Old test PC',
        code: 'Z',
        appVersion: '0.2.0',
        lastSeenAt: _now.subtract(const Duration(days: 17)),
      ),
    ];
    final DevicesCubit cubit = cubitOf(repo);
    await cubit.load();
    await pumpTranslatedComponent(
      tester,
      BlocProvider<DevicesCubit>.value(
        value: cubit,
        child: DevicesScreen(thisDeviceId: 'd1', now: () => _now),
      ),
      size: const Size(1200, 2400),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('device_stale_Z')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('device_stale_B')), findsNothing);
    expect(find.text('Not seen for 17 days.'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey<String>('device_wipe_Z')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('device_wipe_Z')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(AppButton, 'Sign out & wipe').last);
    await tester.pumpAndSettle();
    expect(repo.calls, <String>['remove:d3:Stale device removed:stolen']);
    await cubit.close();
  });
}
