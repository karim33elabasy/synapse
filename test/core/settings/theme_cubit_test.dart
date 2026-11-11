import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/settings/domain/theme_mode_setting.dart';
import 'package:synapse/core/settings/domain/theme_usecases.dart';
import 'package:synapse/core/settings/manager/theme_cubit.dart';

import '../../helpers/pump_app.dart';

ThemeCubit _cubit(FakeDeviceSettingsRepo repo) {
  return ThemeCubit(
    watchThemeModeUsecase: WatchThemeModeUsecase(repo: repo),
    setThemeModeUsecase: SetThemeModeUsecase(repo: repo),
  );
}

void main() {
  test('starts light', () {
    expect(_cubit(FakeDeviceSettingsRepo()).state, ThemeModeSetting.light);
  });

  blocTest<ThemeCubit, ThemeModeSetting>(
    'emits the stored mode when watching',
    build: () => _cubit(FakeDeviceSettingsRepo(ThemeModeSetting.dark)),
    act: (ThemeCubit c) => c.watch(),
    expect: () => <ThemeModeSetting>[ThemeModeSetting.dark],
  );

  test('setThemeMode emits and persists; toggle flips', () async {
    final FakeDeviceSettingsRepo repo = FakeDeviceSettingsRepo();
    final ThemeCubit c = _cubit(repo);
    await c.setThemeMode(ThemeModeSetting.dark);
    expect(c.state, ThemeModeSetting.dark);
    expect(repo.mode, ThemeModeSetting.dark);
    await c.toggle();
    expect(repo.mode, ThemeModeSetting.light);
    await c.close();
  });
}
