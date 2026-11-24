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
      <int>[30, 2, 3, 3, 14],
    );
    expect(EngagementSettings.defaults, const EngagementSettings());
  });

  test('every field is a whole number in its range', () {
    expect(EngagementSettings.invalid(text(<String>['30', '2', '3', '3', '14'])), isEmpty);
    expect(
      EngagementSettings.invalid(text(<String>['0', '31', '3', '21', '366'])),
      <EngagementField>{
        EngagementField.hotReplyMinutes,
        EngagementField.hotWithinDays,
        EngagementField.doesNotReadAfter,
        EngagementField.coldAfterDays,
      },
    );
    expect(EngagementSettings.invalid(text(<String>['', '2.5', 'x', '3', '14'])), hasLength(3));
    expect(
      EngagementSettings.parse(text(<String>[' 45 ', '1', '20', '1', '365'])),
      const EngagementSettings(
        hotReplyMinutes: 45,
        hotWithinDays: 1,
        readsNoReplyAfter: 20,
        doesNotReadAfter: 1,
        coldAfterDays: 365,
      ),
    );
    expect(EngagementSettings.parse(text(<String>['1441', '2', '3', '3', '14'])), isNull);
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
    });
  });
}
