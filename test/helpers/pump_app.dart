import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:dartz/dartz.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
// ignore: depend_on_referenced_packages
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/single_child_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:synapse/app.dart';
import 'package:synapse/core/alerts/data/alerts_repo_impl.dart';
import 'package:synapse/core/alerts/data/alerts_service.dart';
import 'package:synapse/core/alerts/domain/alerts_usecases.dart';
import 'package:synapse/core/alerts/manager/alerts_cubit.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/settings/domain/device_settings_repo.dart';
import 'package:synapse/core/settings/domain/display_size_usecases.dart';
import 'package:synapse/core/settings/domain/effects_setting.dart';
import 'package:synapse/core/settings/domain/effects_usecases.dart';
import 'package:synapse/core/settings/domain/theme_mode_setting.dart';
import 'package:synapse/core/settings/domain/theme_usecases.dart';
import 'package:synapse/core/settings/manager/display_size_cubit.dart';
import 'package:synapse/core/settings/manager/effects_cubit.dart';
import 'package:synapse/core/settings/manager/theme_cubit.dart';
import 'package:synapse/core/theme/app_theme.dart';
import 'package:synapse/core/theme/density.dart';
import 'package:synapse/core/theme/effects/app_effects.dart';

/// Reads the real translation files from disk (tests run from the project root).
class FileAssetLoader extends AssetLoader {
  const FileAssetLoader();

  @override
  Future<Map<String, dynamic>?> load(String path, Locale locale) async {
    // Same file naming as the app: ar-EG.json for Locale('ar', 'EG'), ar.json for Locale('ar').
    final String tag = locale.countryCode == null
        ? locale.languageCode
        : '${locale.languageCode}-${locale.countryCode}';
    final File file = File('$path/$tag.json');
    final File chosen = file.existsSync() ? file : File('$path/${locale.languageCode}.json');
    return jsonDecode(chosen.readAsStringSync()) as Map<String, dynamic>;
  }
}

class FakeDeviceSettingsRepo implements DeviceSettingsRepo {
  FakeDeviceSettingsRepo([this.mode = ThemeModeSetting.light, this.displaySize]);

  ThemeModeSetting mode;

  /// The display size saved on this PC; null while none was chosen.
  int? displaySize;

  /// Visual effects and motion saved on this PC (specs/020).
  EffectsSetting effects = EffectsSetting.auto;
  bool reduceMotion = false;
  AutoEffects? autoEffects;

  @override
  Stream<Either<Failure, ThemeModeSetting>> watchThemeMode() {
    return Stream<Either<Failure, ThemeModeSetting>>.value(Right<Failure, ThemeModeSetting>(mode));
  }

  @override
  Future<Either<Failure, void>> setThemeMode({required ThemeModeSetting mode}) async {
    this.mode = mode;
    return const Right<Failure, void>(null);
  }

  @override
  Stream<Either<Failure, int?>> watchDisplaySize() {
    return Stream<Either<Failure, int?>>.value(Right<Failure, int?>(displaySize));
  }

  @override
  Future<Either<Failure, void>> setDisplaySize({required int? percent}) async {
    displaySize = percent;
    return const Right<Failure, void>(null);
  }

  @override
  Stream<Either<Failure, EffectsSetting>> watchEffectsSetting() {
    return Stream<Either<Failure, EffectsSetting>>.value(Right<Failure, EffectsSetting>(effects));
  }

  @override
  Future<Either<Failure, void>> setEffectsSetting({required EffectsSetting setting}) async {
    effects = setting;
    return const Right<Failure, void>(null);
  }

  @override
  Stream<Either<Failure, bool>> watchReduceMotion() {
    return Stream<Either<Failure, bool>>.value(Right<Failure, bool>(reduceMotion));
  }

  @override
  Future<Either<Failure, void>> setReduceMotion({required bool value}) async {
    reduceMotion = value;
    return const Right<Failure, void>(null);
  }

  @override
  Stream<Either<Failure, AutoEffects?>> watchAutoEffects() {
    return Stream<Either<Failure, AutoEffects?>>.value(Right<Failure, AutoEffects?>(autoEffects));
  }

  @override
  Future<Either<Failure, void>> saveAutoEffects({required AutoEffects auto}) async {
    autoEffects = auto;
    return const Right<Failure, void>(null);
  }
}

Future<void> setSurface(WidgetTester tester, Size size) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
}

/// Pumps the whole app (shell and router) with real translations.
Future<void> pumpApp(
  WidgetTester tester, {
  required GoRouter router,
  Locale locale = const Locale('en'),
  ThemeModeSetting mode = ThemeModeSetting.light,
  Size size = const Size(1366, 768),
  List<SingleChildWidget> providers = const <SingleChildWidget>[],

  /// False for screens with endless animations (spinners in the gallery).
  bool settle = true,

  /// True to put the lock screen above the app (the caller provides the session cubits).
  bool lockEnabled = false,

  /// The settings saved on this PC (theme and display size); a fresh one by default.
  FakeDeviceSettingsRepo? deviceSettings,
}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  await tester.runAsync(EasyLocalization.ensureInitialized);
  await setSurface(tester, size);
  final FakeDeviceSettingsRepo repo = deviceSettings ?? FakeDeviceSettingsRepo(mode);
  await tester.pumpWidget(
    EasyLocalization(
      supportedLocales: const <Locale>[
        Locale('ar', 'EG'),
        Locale('ar', 'SA'),
        Locale('ar'),
        Locale('en'),
      ],
      path: 'assets/translations',
      ignorePluralRules: false,
      startLocale: locale,
      fallbackLocale: const Locale('en'),
      saveLocale: false,
      assetLoader: const FileAssetLoader(),
      child: MultiBlocProvider(
        providers: <SingleChildWidget>[
          BlocProvider<AlertsCubit>(
            create: (_) {
              final AlertsRepoImpl alertsRepo = AlertsRepoImpl(service: _NoToastService());
              return AlertsCubit(
                watchAlertsUsecase: WatchAlertsUsecase(repo: alertsRepo),
                raiseAlertUsecase: RaiseAlertUsecase(repo: alertsRepo),
                markAlertsReadUsecase: MarkAlertsReadUsecase(repo: alertsRepo),
              )..watch();
            },
          ),
          BlocProvider<ThemeCubit>(
            create: (_) => ThemeCubit(
              watchThemeModeUsecase: WatchThemeModeUsecase(repo: repo),
              setThemeModeUsecase: SetThemeModeUsecase(repo: repo),
            )..watch(),
          ),
          BlocProvider<DisplaySizeCubit>(
            create: (_) => DisplaySizeCubit(
              watchDisplaySizeUsecase: WatchDisplaySizeUsecase(repo: repo),
              setDisplaySizeUsecase: SetDisplaySizeUsecase(repo: repo),
            )..watch(),
          ),
          BlocProvider<EffectsCubit>(
            create: (_) => EffectsCubit(
              watchEffectsSettingUsecase: WatchEffectsSettingUsecase(repo: repo),
              setEffectsSettingUsecase: SetEffectsSettingUsecase(repo: repo),
              watchReduceMotionUsecase: WatchReduceMotionUsecase(repo: repo),
              setReduceMotionUsecase: SetReduceMotionUsecase(repo: repo),
              watchAutoEffectsUsecase: WatchAutoEffectsUsecase(repo: repo),
              saveAutoEffectsUsecase: SaveAutoEffectsUsecase(repo: repo),
            )..watch(),
          ),
          ...providers,
        ],
        child: SynapseApp(router: router, lockEnabled: lockEnabled),
      ),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }
}

/// Pumps one component with the real theme, for component tests and goldens.
Future<void> pumpComponent(
  WidgetTester tester,
  Widget child, {
  Locale locale = const Locale('en'),
  bool dark = false,
  Size size = const Size(800, 600),
  bool touch = false,

  /// The effects level the component is drawn at (Full unless a test asks otherwise).
  EffectsLevel effects = EffectsLevel.full,

  /// True to draw with "Reduce motion" on.
  bool reduceMotion = false,
}) async {
  await setSurface(tester, size);
  final bool rtl = locale.languageCode == 'ar';
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: dark ? AppTheme.dark(locale) : AppTheme.light(locale),
      home: Localizations(
        locale: locale,
        delegates: const <LocalizationsDelegate<dynamic>>[
          GlobalWidgetsLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
        ],
        child: Directionality(
          textDirection: rtl ? ui.TextDirection.rtl : ui.TextDirection.ltr,
          child: AppEffects(
            level: effects,
            reduceMotion: reduceMotion,
            child: AppDensity(
              isTouch: touch,
              child: Builder(
                builder: (BuildContext context) => Material(
                  color: Theme.of(context).scaffoldBackgroundColor,
                  child: Padding(padding: const EdgeInsets.all(24), child: child),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

/// Like [pumpComponent], with the real translation files loaded, for components that word
/// themselves with `.tr()` (the Inbox chips and bubbles). Arabic loads the Egyptian file.
Future<void> pumpTranslatedComponent(
  WidgetTester tester,
  Widget child, {
  Locale locale = const Locale('en'),
  bool dark = false,
  Size size = const Size(800, 600),
}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  await tester.runAsync(EasyLocalization.ensureInitialized);
  await setSurface(tester, size);
  final bool rtl = locale.languageCode == 'ar';
  final Locale start = rtl ? const Locale('ar', 'EG') : locale;
  await tester.pumpWidget(
    EasyLocalization(
      supportedLocales: const <Locale>[Locale('ar', 'EG'), Locale('ar'), Locale('en')],
      path: 'assets/translations',
      ignorePluralRules: false,
      startLocale: start,
      fallbackLocale: const Locale('en'),
      saveLocale: false,
      assetLoader: const FileAssetLoader(),
      child: Builder(
        builder: (BuildContext context) => MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: dark ? AppTheme.dark(locale) : AppTheme.light(locale),
          locale: context.locale,
          supportedLocales: context.supportedLocales,
          localizationsDelegates: context.localizationDelegates,
          home: Directionality(
            textDirection: rtl ? ui.TextDirection.rtl : ui.TextDirection.ltr,
            child: AppDensity(
              isTouch: false,
              child: Builder(
                builder: (BuildContext context) => Material(
                  color: Theme.of(context).scaffoldBackgroundColor,
                  child: Padding(padding: const EdgeInsets.all(24), child: child),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
}

/// The four combinations every shared component must look right in.
const List<({String name, Locale locale, bool dark})> fourCombos =
    <({String name, Locale locale, bool dark})>[
      (name: 'light_en', locale: Locale('en'), dark: false),
      (name: 'light_ar', locale: Locale('ar'), dark: false),
      (name: 'dark_en', locale: Locale('en'), dark: true),
      (name: 'dark_ar', locale: Locale('ar'), dark: true),
    ];

class _NoToastService implements AlertsService {
  @override
  Future<void> show({required int id, required String title, String? body, String? route}) async {}
}
