import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/ad_cols.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/settings/data/ads_settings_datasource.dart';
import 'package:synapse/features/settings/data/ads_settings_repo_impl.dart';
import 'package:synapse/features/settings/domain/entities/ads_settings.dart';
import 'package:synapse/features/settings/domain/usecases/ads_settings_usecases.dart';

import '../../helpers/test_database.dart';

/// Settings › Ads (specs/018 T016): the connection read from this PC's synced rows, the switch as stored (no Gulf default), and the
/// owner's switch written offline as a change of `send_outcomes` only, refused without reports.money_ads.
void main() {
  late TestDatabase t;
  late LocalAdsSettingsDatasource local;
  const String settingsId = 'a0180000-0000-4000-8000-000000000001';

  CurrentMember member(Set<Permission> p) =>
      CurrentMember(memberId: 'm1', displayName: 'Member', roleKey: RoleKey.owner, permissions: p);

  /// The server's rows as they arrive by sync (written raw: a PC never makes them).
  Future<void> seed({
    required bool send,
    String? sendAt,
    String mode = 'sample',
  }) => t.db.writeTransaction((DbTransaction tx) async {
    await tx.executeLocal(
      'INSERT INTO ${Tables.adSettings} (${CommonCols.id}, ${AdSettingsCols.mode}, ${AdSettingsCols.state}, '
      '${AdSettingsCols.datasetName}, ${AdSettingsCols.sendOutcomes}, ${AdSettingsCols.sendOutcomesAt}, '
      '${AdSettingsCols.testMode}, ${AdSettingsCols.lastPullAt}, ${CommonCols.updatedAt}) '
      'VALUES (?, ?, ?, ?, ?, ?, 0, ?, ?)',
      <Object?>[
        settingsId,
        mode,
        'connected',
        'Sample clinic WhatsApp events',
        if (send) 1 else 0,
        sendAt,
        '2026-11-25T01:20:00Z',
        '2026-11-25T01:20:00Z',
      ],
    );
    for (final List<Object?> a in <List<Object?>>[
      <Object?>[
        'b1',
        '000000000000001',
        'Sample clinic ads',
        'EGP',
        'Africa/Cairo',
        'connected',
        '2026-11-25T01:00:00Z',
      ],
      <Object?>[
        'b2',
        '000000000000002',
        'Old account',
        'USD',
        'UTC',
        'disconnected',
        '2026-01-01T00:00:00Z',
      ],
    ]) {
      await tx.executeLocal(
        'INSERT INTO ${Tables.adAccounts} (${CommonCols.id}, ${AdAccountsCols.metaAccountId}, '
        '${AdAccountsCols.name}, ${AdAccountsCols.currency}, ${AdAccountsCols.timezoneName}, '
        '${AdAccountsCols.state}, ${AdAccountsCols.connectedAt}) VALUES (?, ?, ?, ?, ?, ?, ?)',
        a,
      );
    }
  });

  setUp(() async {
    t = await TestDatabase.open();
    local = LocalAdsSettingsDatasource(db: t.db);
  });
  tearDown(() async => t.dispose());

  test(
    'reads the state, the connected accounts and the last pull; never a token or money',
    () async {
      await seed(send: true);
      final AdsSettings s = (await local.watch().first)!;
      expect(s.connection, AdsConnection.sample);
      expect(s.accounts, const <AdsAccount>[
        AdsAccount(
          metaAccountId: '000000000000001',
          name: 'Sample clinic ads',
          currency: 'EGP',
          timezoneName: 'Africa/Cairo',
        ),
      ]);
      expect(s.datasetName, 'Sample clinic WhatsApp events');
      expect(s.lastPullAt, DateTime.utc(2026, 11, 25, 1, 20));
      expect(s.sendOutcomes, isTrue);
    },
  );

  test('a switch that is off reads as off (no Gulf default since 2026-11-25)', () async {
    await seed(send: false);
    final AdsSettings s = (await local.watch().first)!;
    expect(s.sendOutcomes, isFalse);
    expect(s.sendOutcomesChanged, isFalse);
  });

  test('a broken connection and an empty clinic show as such', () {
    expect(
      const AdsSettings(
        id: 'x',
        mode: 'live',
        state: 'broken',
        brokenReason: 'no_ads_read',
      ).connection,
      AdsConnection.broken,
    );
    expect(const AdsSettings(id: 'x').connection, AdsConnection.notConnected);
  });

  test('the owner turns sending on offline: only send_outcomes changes', () async {
    await seed(send: false);
    final SetSendOutcomesUsecase usecase = SetSendOutcomesUsecase(
      repo: AdsSettingsRepoImpl(local: local),
      member: () => member(<Permission>{Permission.reportsMoneyAds}),
    );
    final Either<Failure, Unit> r = await usecase(
      params: const SendOutcomesParams(id: settingsId, on: true),
    );
    expect(r.isRight(), isTrue);
    final DbRow row = (await t.db.getOptional(
      'SELECT * FROM ${Tables.adSettings} WHERE ${CommonCols.id} = ?',
      <Object?>[settingsId],
    ))!;
    expect(row[AdSettingsCols.sendOutcomes], 1);
    expect(row[AdSettingsCols.mode], 'sample');
    expect(row[AdSettingsCols.datasetName], 'Sample clinic WhatsApp events');
  });

  test('without reports.money_ads the switch is refused before anything is written', () async {
    await seed(send: true);
    final SetSendOutcomesUsecase usecase = SetSendOutcomesUsecase(
      repo: AdsSettingsRepoImpl(local: local),
      member: () => member(<Permission>{Permission.settingsClinic, Permission.reportsView}),
    );
    final Either<Failure, Unit> r = await usecase(
      params: const SendOutcomesParams(id: settingsId, on: false),
    );
    expect(r.fold((Failure f) => f, (_) => null), isA<NotAllowedFailure>());
    expect((await local.watch().first)!.sendOutcomes, isTrue);
  });
}
