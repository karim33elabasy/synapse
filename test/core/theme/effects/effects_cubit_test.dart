import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/settings/domain/effects_setting.dart';
import 'package:synapse/core/settings/domain/effects_usecases.dart';
import 'package:synapse/core/settings/manager/effects_cubit.dart';

import '../../../helpers/pump_app.dart';

final DateTime _now = DateTime.utc(2026, 11, 25, 12);

EffectsCubit _cubit(FakeDeviceSettingsRepo repo) {
  return EffectsCubit(
    watchEffectsSettingUsecase: WatchEffectsSettingUsecase(repo: repo),
    setEffectsSettingUsecase: SetEffectsSettingUsecase(repo: repo),
    watchReduceMotionUsecase: WatchReduceMotionUsecase(repo: repo),
    setReduceMotionUsecase: SetReduceMotionUsecase(repo: repo),
    watchAutoEffectsUsecase: WatchAutoEffectsUsecase(repo: repo),
    saveAutoEffectsUsecase: SaveAutoEffectsUsecase(repo: repo),
    now: () => _now,
  );
}

void main() {
  test('starts Automatic at Full with motion on', () {
    final EffectsState s = _cubit(FakeDeviceSettingsRepo()).state;
    expect(s.setting, EffectsSetting.auto);
    expect(s.level, EffectsLevel.full);
    expect(s.reduceMotion, isFalse);
  });

  blocTest<EffectsCubit, EffectsState>(
    'a hand choice wins over Automatic',
    build: () => _cubit(FakeDeviceSettingsRepo()),
    act: (EffectsCubit c) async {
      await c.setSetting(EffectsSetting.light);
      await c.setReduceMotion(true);
      await c.setSetting(EffectsSetting.off);
    },
    verify: (EffectsCubit c) {
      expect(c.state.level, EffectsLevel.off);
      expect(c.state.reduceMotion, isTrue);
    },
    expect: () => <EffectsState>[
      const EffectsState(setting: EffectsSetting.light),
      const EffectsState(setting: EffectsSetting.light, reduceMotion: true),
      const EffectsState(setting: EffectsSetting.off, reduceMotion: true),
    ],
  );

  test('a step down is kept while Automatic and ignored for a hand choice', () async {
    final FakeDeviceSettingsRepo repo = FakeDeviceSettingsRepo();
    final EffectsCubit c = _cubit(repo);
    await c.recordAuto(EffectsLevel.light, AutoEffectsReason.p90Raster);
    expect(c.state.level, EffectsLevel.light);
    expect(repo.autoEffects?.level, EffectsLevel.light);
    expect(repo.autoEffects?.reason, AutoEffectsReason.p90Raster);
    expect(repo.autoEffects?.at, _now);

    final FakeDeviceSettingsRepo repo2 = FakeDeviceSettingsRepo()..effects = EffectsSetting.full;
    final EffectsCubit hand = _cubit(repo2)..watch();
    await Future<void>.delayed(Duration.zero);
    await hand.recordAuto(EffectsLevel.off, AutoEffectsReason.overBudget);
    expect(hand.state.level, EffectsLevel.full);
    expect(repo2.autoEffects, isNull);
    await c.close();
    await hand.close();
  });

  test('watching starts at the level the last session stored', () async {
    final FakeDeviceSettingsRepo repo = FakeDeviceSettingsRepo()
      ..autoEffects = AutoEffects(
        level: EffectsLevel.light,
        reason: AutoEffectsReason.overBudget,
        at: _now.subtract(const Duration(days: 2)),
      );
    final EffectsCubit c = _cubit(repo)..watch();
    await Future<void>.delayed(Duration.zero);
    expect(c.state.autoLevel, EffectsLevel.light);
    await c.close();
  });

  test('a step down older than seven days is tried one level higher', () async {
    final FakeDeviceSettingsRepo repo = FakeDeviceSettingsRepo()
      ..autoEffects = AutoEffects(
        level: EffectsLevel.off,
        reason: AutoEffectsReason.p90Raster,
        at: _now.subtract(const Duration(days: 8)),
      );
    final EffectsCubit c = _cubit(repo)..watch();
    await Future<void>.delayed(Duration.zero);
    expect(c.state.autoLevel, EffectsLevel.light);
    await c.close();
  });

  test('unknown stored codes read as the defaults', () {
    expect(EffectsSetting.fromValue('fancy'), EffectsSetting.auto);
    expect(EffectsSetting.fromValue(null), EffectsSetting.auto);
    expect(EffectsLevel.fromValue('fancy'), EffectsLevel.full);
    expect(AutoEffects.tryParse(<String, Object?>{'level': 'light'}), isNull);
  });
}
