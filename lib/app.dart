import 'dart:async';
import 'dart:ui';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/alerts/data/alerts_service.dart';
import 'package:synapse/core/app_gate/presentation/app_gate_layer.dart';
import 'package:synapse/core/auth/manager/registration_gate.dart';
import 'package:synapse/core/router/app_router.dart';
import 'package:synapse/core/settings/domain/theme_mode_setting.dart';
import 'package:synapse/core/settings/manager/display_size_cubit.dart';
import 'package:synapse/core/settings/manager/theme_cubit.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/theme/app_theme.dart';
import 'package:synapse/core/theme/app_zoom.dart';
import 'package:synapse/core/theme/density.dart';
import 'package:synapse/core/theme/effects/app_effects.dart';
import 'package:synapse/core/theme/window_chrome.dart';
import 'package:synapse/core/utils/language_switcher.dart';
import 'package:synapse/core/utils/member_language.dart';
import 'package:synapse/core/utils/region_language.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/core/widgets/hairline/hairline_clock.dart';
import 'package:synapse/features/sign_in/presentation/lock_layer.dart';
import 'package:url_launcher/url_launcher.dart';

/// Root widget: themes from the tokens, both languages, one router.
class SynapseApp extends StatefulWidget {
  const SynapseApp({this.router, this.lockEnabled = false, super.key});

  /// Tests may pass their own router.
  final GoRouter? router;

  /// True in the real app: the lock screen sits above everything. Off in tests of single
  /// screens, which provide no session.
  final bool lockEnabled;

  @override
  State<SynapseApp> createState() => _SynapseAppState();
}

class _SynapseAppState extends State<SynapseApp> {
  late final GoRouter _router = widget.router ?? AppRouter.create(lock: widget.lockEnabled);

  /// A click on a Windows notice opens its page (a conversation of the Inbox).
  StreamSubscription<String>? _taps;

  @override
  void initState() {
    super.initState();
    LanguageSwitcher.contextProvider = () => _router.routerDelegate.navigatorKey.currentContext;
    _taps = AlertTaps.stream.listen(_router.go);
    // The clinic's country picks the Arabic until someone chooses a language on this PC.
    if (getIt.isRegistered<RegionLanguage>()) {
      getIt<RegionLanguage>().start();
    }
    // Each person on this PC keeps their own language.
    if (getIt.isRegistered<MemberLanguage>()) {
      getIt<MemberLanguage>().start();
    }
  }

  @override
  void dispose() {
    unawaited(_taps?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ThemeModeSetting mode = context.watch<ThemeCubit>().state;
    Intl.defaultLocale = context.locale.languageCode;
    // The title bar of the window follows the theme, not the system's (Windows and Linux only).
    unawaited(WindowChrome.setDark(mode == ThemeModeSetting.dark));
    return MaterialApp.router(
      onGenerateTitle: (_) => CommonStrings.appName.tr(),
      debugShowCheckedModeBanner: false,
      routerConfig: _router,
      localizationsDelegates: context.localizationDelegates,
      supportedLocales: context.supportedLocales,
      // Built-in widgets and default date/number formatting use the plain language ('ar', 'en'): the
      // Egyptian and Saudi forms only change the words, and every number stays in Western digits (0-9).
      locale: Locale(context.locale.languageCode),
      theme: AppTheme.light(context.locale),
      darkTheme: AppTheme.dark(context.locale),
      themeMode: mode == ThemeModeSetting.dark ? ThemeMode.dark : ThemeMode.light,
      scrollBehavior: const AppScrollBehavior(),
      builder: (BuildContext context, Widget? child) {
        final MediaQueryData mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(textScaler: mq.textScaler.clamp(maxScaleFactor: maxSystemTextScale)),
          // Effects level and reduce motion of this PC, read through `AppEffects.of(context)`.
          // One shared backdrop read for every blurred floating layer (`AppGlass`, specs/020 R4).
          // One shared ticker for the Hairline figures (it runs only while one moves).
          child: HairlineClockScope(
            child: BackdropGroup(
              child: EffectsScope(
                // The whole interface, lock screen, dialogs and menus included, at this PC's display
                // size (Settings › This PC).
                child: AppZoomScope(
                  chosen: context.watch<DisplaySizeCubit>().state,
                  onChanged: context.read<DisplaySizeCubit>().setSize,
                  child: DensityScope(
                    child: widget.lockEnabled
                        ? AppGateLayer(
                            onOpen: (Uri uri) async {
                              await launchUrl(uri, mode: LaunchMode.externalApplication);
                            },
                            child: LockLayer(
                              navigatorContext: () =>
                                  _router.routerDelegate.navigatorKey.currentContext,
                              backButtonDispatcher: _router.backButtonDispatcher,
                              registration: getIt.isRegistered<RegistrationGate>()
                                  ? getIt<RegistrationGate>()
                                  : null,
                              onPersonPicked: getIt.isRegistered<MemberLanguage>()
                                  ? (String id) => getIt<MemberLanguage>().follow(id)
                                  : null,
                              child: child ?? const SizedBox.shrink(),
                            ),
                          )
                        : (child ?? const SizedBox.shrink()),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// The largest system text size the app follows. Text follows the system size up to 130%
/// (design system section 3), except on Linux: GNOME's "Large text" (125%) on top of its display
/// scaling made every screen too big, so there the Display size setting (Settings › This PC) is
/// the one way to make text bigger.
double get maxSystemTextScale => defaultTargetPlatform == TargetPlatform.linux ? 1.0 : 1.3;

/// Lists also scroll by dragging with a mouse or trackpad.
class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => <PointerDeviceKind>{
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.stylus,
  };
}
