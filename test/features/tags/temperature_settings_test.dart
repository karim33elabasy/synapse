import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/temporary_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/utils/deterministic_id.dart';
import 'package:synapse/features/tags/data/local_temperature_settings_datasource.dart';
import 'package:synapse/features/tags/domain/entities/engagement_settings.dart';

import '../../helpers/test_database.dart';
import '../inbox/inbox_seed.dart';

/// T042 (specs/016): the five thresholds are whole numbers in the server's ranges, "Back to
/// defaults" is 30, 2, 3, 3, 14, the row keeps the server's id, and the live count follows the
/// numbers.
void main() {
  Map<EngagementField, String> text(List<String> v) => <EngagementField, String>{
    for (int i = 0; i < EngagementField.values.length; i++) EngagementField.values[i]: v[i],
  };

  test('shipped defaults', () {
    expect(
      <int>[for (final EngagementField f in EngagementField.values) f.fallback],
      <int>[30, 2, 3, 3, 14, 0, 70, 40],
    );
    expect(EngagementSettings.defaults, const EngagementSettings());
  });

  test('every field is a whole number in its range', () {
    expect(
      EngagementSettings.invalid(text(<String>['30', '2', '3', '3', '14', '50', '70', '40'])),
      isEmpty,
    );
    expect(
      EngagementSettings.invalid(text(<String>['0', '31', '3', '21', '366', '0', '70', '40'])),
      <EngagementField>{
        EngagementField.hotReplyMinutes,
        EngagementField.hotWithinDays,
        EngagementField.doesNotReadAfter,
        EngagementField.coldAfterDays,
      },
    );
    expect(
      EngagementSettings.invalid(text(<String>['', '2.5', 'x', '3', '14', '0', '70', '40'])),
      hasLength(3),
    );
    expect(
      EngagementSettings.parse(text(<String>[' 45 ', '1', '20', '1', '365', '50', '75', '45'])),
      const EngagementSettings(
        hotReplyMinutes: 45,
        hotWithinDays: 1,
        readsNoReplyAfter: 20,
        doesNotReadAfter: 1,
        coldAfterDays: 365,
        intentWeight: 50,
        hotMin: 75,
        warmMin: 45,
      ),
    );
    expect(
      EngagementSettings.parse(text(<String>['1441', '2', '3', '3', '14', '0', '70', '40'])),
      isNull,
    );
  });

  test('specs/017: the AI weight 0-100, and Interested starts below Ready', () {
    expect(
      EngagementSettings.invalid(text(<String>['30', '2', '3', '3', '14', '101', '70', '40'])),
      <EngagementField>{EngagementField.intentWeight},
    );
    expect(
      EngagementSettings.invalid(text(<String>['30', '2', '3', '3', '14', '50', '60', '60'])),
      <EngagementField>{EngagementField.warmMin},
    );
    expect(
      EngagementSettings.orderBroken(text(<String>['30', '2', '3', '3', '14', '50', '60', '61'])),
      isTrue,
    );
  });

  group('on this PC', () {
    late TestDatabase t;
    late LocalTemperatureSettingsDatasource ds;
    setUp(() async {
      t = await TestDatabase.open();
      ds = LocalTemperatureSettingsDatasource(
        db: t.db,
        identity: const TemporaryIdentity(),
        clock: t.clock,
      );
    });
    tearDown(() => t.dispose());

    test('saves with the server\'s id and reads back', () async {
      expect(await ds.watch().first, EngagementSettings.defaults);
      const EngagementSettings s = EngagementSettings(hotReplyMinutes: 60, coldAfterDays: 21);
      await ds.save(s);
      expect(await ds.watch().first, s);
      final List<DbRow> rows = await t.db.getAll('SELECT id FROM engagement_settings');
      expect(
        rows.single['id'],
        DeterministicId.global('${const TemporaryIdentity().orgId}engagement_settings'),
      );
      await ds.save(EngagementSettings.defaults);
      expect((await t.db.getAll('SELECT id FROM engagement_settings')).length, 1);
    });

    test('the live count follows the numbers', () async {
      await InboxSeed.seed(t.db, now: t.clock.now());
      // Sara replied an hour ago, in 10 minutes on average.
      await t.db.writeTransaction(
        (DbTransaction tx) => tx.executeLocal(
          'UPDATE channel_identities SET last_reply_at = ?, median_reply_secs = 600 WHERE id = ?',
          <Object?>[t.clock.now().subtract(const Duration(hours: 1)).toIso8601String(), 'i1'],
        ),
      );
      expect(
        await ds.preview(EngagementSettings.defaults),
        const TemperatureCounts(hot: 1, cold: 1),
      );
      // Hot only below 5 minutes: Sara is warm now (she replied in the last 14 days).
      expect(
        await ds.preview(const EngagementSettings(hotReplyMinutes: 5)),
        const TemperatureCounts(warm: 1, cold: 1),
      );
      // specs/017 R30: Sara's conversation rated Quiet by hand (20) at weight 50 with Ready engagement (90) makes
      // 55: Interested; at weight 0 the rating does not count.
      await t.db.writeTransaction(
        (DbTransaction tx) => tx.executeLocal(
          "UPDATE conversations SET rating = 'cold', rating_source = 'manual', rating_at = ? "
          "WHERE contact_id = (SELECT contact_id FROM channel_identities WHERE id = 'i1')",
          <Object?>[t.clock.now().toIso8601String()],
        ),
      );
      expect(
        await ds.preview(EngagementSettings.defaults),
        const TemperatureCounts(hot: 1, cold: 1),
      );
      expect(
        await ds.preview(const EngagementSettings(intentWeight: 50)),
        const TemperatureCounts(warm: 1, cold: 1),
      );
    });

    test('owner decision 2026-11-25: the clinic\'s AI switch sits under the platform', () async {
      // Nothing synced yet: the clinic's choice is on, the platform side off (shown off and disabled).
      expect(await ds.watchAi().first, const AiRatingSwitch());
      expect(const AiRatingSwitch().effective, isFalse);
      await ds.saveAi(on: false);
      final DbRow row = (await t.db.getAll('SELECT id, ai_rating FROM engagement_settings')).single;
      expect(row['ai_rating'], 0);
      expect(row['id'], LocalTemperatureSettingsDatasource.rowId(const TemporaryIdentity().orgId));
      // The server says Synapse has the AI on for the clinic.
      await t.db.writeTransaction(
        (DbTransaction tx) => tx.executeLocal('UPDATE engagement_settings SET ai_platform_on = 1'),
      );
      expect(await ds.watchAi().first, const AiRatingSwitch(clinicOn: false, platformOn: true));
      await ds.saveAi(on: true);
      expect((await ds.watchAi().first).effective, isTrue);
    });

    test('the remote "ai" switch of app_config turns the platform side off', () {
      final DbRow on = <String, Object?>{'clinic': 1, 'platform': 1, 'g': '{"ai":true}', 'c': null};
      expect(LocalTemperatureSettingsDatasource.aiFromRow(on).effective, isTrue);
      expect(
        LocalTemperatureSettingsDatasource.aiFromRow(<String, Object?>{
          ...on,
          'g': '{"ai":false}',
        }).platformOn,
        isFalse,
      );
      // A clinic row wins over the global row.
      expect(
        LocalTemperatureSettingsDatasource.aiFromRow(<String, Object?>{
          ...on,
          'g': '{"ai":false}',
          'c': '{"ai":true}',
        }).platformOn,
        isTrue,
      );
      expect(LocalTemperatureSettingsDatasource.aiFromRow(null), const AiRatingSwitch());
    });
  });
}
