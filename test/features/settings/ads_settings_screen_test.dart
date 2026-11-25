import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/settings/domain/entities/ads_settings.dart';
import 'package:synapse/features/settings/domain/repo/ads_settings_repo.dart';
import 'package:synapse/features/settings/domain/usecases/ads_settings_usecases.dart';
import 'package:synapse/features/settings/presentation/ads_settings_screen.dart';
import 'package:synapse/features/settings/presentation/manager/ads_settings_cubit.dart';

import '../../helpers/pump_app.dart';

class _Repo implements AdsSettingsRepo {
  _Repo(this.value);

  AdsSettings value;
  final List<bool> writes = <bool>[];
  final StreamController<Either<Failure, AdsSettings?>> _c =
      StreamController<Either<Failure, AdsSettings?>>.broadcast();

  @override
  Stream<Either<Failure, AdsSettings?>> watch() async* {
    yield Right<Failure, AdsSettings?>(value);
    yield* _c.stream;
  }

  @override
  Future<Either<Failure, Unit>> setSendOutcomes({required String id, required bool on}) async {
    writes.add(on);
    value = value.withSendOutcomes(on);
    _c.add(Right<Failure, AdsSettings?>(value));
    return const Right<Failure, Unit>(unit);
  }
}

/// Settings › Ads on screen (specs/018 T016): state and names, no token or money, no Gulf line (decision 2, 2026-11-25), the owner's switch
/// asking once before it turns on, and read-only for a member without reports.money_ads.
void main() {
  const AdsSettings offSample = AdsSettings(
    id: 's1',
    mode: 'sample',
    state: 'connected',
    datasetName: 'Sample clinic WhatsApp events',
    sendOutcomes: false,
    accounts: <AdsAccount>[
      AdsAccount(
        metaAccountId: '1',
        name: 'Sample clinic ads',
        currency: 'EGP',
        timezoneName: 'Africa/Cairo',
      ),
    ],
  );

  Future<_Repo> pump(WidgetTester tester, {required bool owner}) async {
    final _Repo repo = _Repo(offSample);
    final CurrentMember m = CurrentMember(
      memberId: 'm',
      displayName: 'M',
      roleKey: owner ? RoleKey.owner : RoleKey.receptionist,
      permissions: <Permission>{Permission.settingsClinic, if (owner) Permission.reportsMoneyAds},
    );
    await pumpTranslatedComponent(
      tester,
      BlocProvider<AdsSettingsCubit>(
        create: (_) => AdsSettingsCubit(
          canSend: owner,
          watchUsecase: WatchAdsSettingsUsecase(repo: repo),
          sendUsecase: SetSendOutcomesUsecase(repo: repo, member: () => m),
        )..start(),
        child: const AdsSettingsScreen(),
      ),
      size: const Size(1024, 900),
    );
    await tester.pumpAndSettle();
    return repo;
  }

  testWidgets('shows the state and the account, no Gulf line; turning on asks once', (
    WidgetTester tester,
  ) async {
    final _Repo repo = await pump(tester, owner: true);
    expect(find.text('Connected (sample)'), findsOneWidget);
    expect(find.text('Sample clinic ads · EGP · Africa/Cairo'), findsOneWidget);
    expect(find.text('Off until you turn it on'), findsNothing);
    expect(find.textContaining('token', findRichText: true), findsNothing);
    await tester.tap(find.text('Send outcomes to Meta'));
    await tester.pumpAndSettle();
    expect(find.text('Send outcomes to Meta?'), findsOneWidget);
    await tester.tap(find.text('Turn on'));
    await tester.pumpAndSettle();
    expect(repo.writes, <bool>[true]);
    expect(find.text('Off until you turn it on'), findsNothing);
  });

  testWidgets('a member without reports.money_ads sees the switch read-only', (
    WidgetTester tester,
  ) async {
    final _Repo repo = await pump(tester, owner: false);
    expect(find.text('Only the clinic owner and the Synapse team change this'), findsOneWidget);
    await tester.tap(find.text('Send outcomes to Meta'));
    await tester.pumpAndSettle();
    expect(find.text('Send outcomes to Meta?'), findsNothing);
    expect(repo.writes, isEmpty);
  });
}
