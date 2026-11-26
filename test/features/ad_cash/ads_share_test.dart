import 'dart:convert';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/contacts_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/ad_cash/data/ads_share_repo_impl.dart';
import 'package:synapse/features/ad_cash/data/local_ads_share_datasource.dart';
import 'package:synapse/features/ad_cash/domain/usecases/ads_share_usecases.dart';

import '../../helpers/test_database.dart';

CurrentMember _member(Set<Permission> p) =>
    CurrentMember(memberId: 'm1', displayName: 'Owner', roleKey: RoleKey.owner, permissions: p);

/// A patient's "Share with Meta" on this PC (specs/023 US1): on by default, the owner turns it off offline, and the
/// upload is one patch of the switch alone (merge_contact's own route).
void main() {
  late TestDatabase t;
  late AdsShareRepoImpl repo;

  setUp(() async {
    t = await TestDatabase.open();
    repo = AdsShareRepoImpl(local: LocalAdsShareDatasource(db: t.db));
    await t.db.writeTransaction((DbTransaction tx) async {
      await tx.insert(Tables.contacts, <String, Object?>{
        'id': 'p1',
        ContactsCols.code: 'A-1',
        ContactsCols.fullName: 'Sample person',
        ContactsCols.phoneE164: '+201000000023',
      });
    });
  });

  tearDown(() => t.dispose());

  test('a patient not yet synced with the column shares by default', () async {
    expect((await repo.watch('p1').first).getOrElse(() => false), isTrue);
  });

  test('turning it off is written offline as one patch of the switch alone', () async {
    final SetAdsShareUsecase set = SetAdsShareUsecase(
      repo: repo,
      member: () => _member(<Permission>{Permission.reportsMoneyAds}),
    );
    expect(
      await set(params: const AdsShareParams(contactId: 'p1', on: false)),
      const Right<Failure, Unit>(unit),
    );
    expect((await repo.watch('p1').first).getOrElse(() => true), isFalse);
    final List<DbRow> crud = await t.db.getAll(
      "SELECT data FROM ps_crud WHERE data LIKE '%\"op\":\"PATCH\"%' AND data LIKE '%ads_share%'",
    );
    expect(crud, hasLength(1));
    final Map<String, dynamic> data =
        (jsonDecode(crud.single['data']! as String) as Map<String, dynamic>)['data']
            as Map<String, dynamic>;
    expect(data[ContactsCols.adsShare], 0);
    expect(
      data.keys.where(
        (String k) => !<String>{'ads_share', 'updated_at', 'updated_by', 'device_id'}.contains(k),
      ),
      isEmpty,
    );
  });

  test('only reports.money_ads may change it', () async {
    final SetAdsShareUsecase set = SetAdsShareUsecase(
      repo: repo,
      member: () => _member(<Permission>{Permission.patientsEdit}),
    );
    expect(
      await set(params: const AdsShareParams(contactId: 'p1', on: false)),
      const Left<Failure, Unit>(NotAllowedFailure()),
    );
    expect((await repo.watch('p1').first).getOrElse(() => false), isTrue);
  });
}
