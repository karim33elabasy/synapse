import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:intl/date_symbol_data_local.dart';
import 'package:synapse/app.dart';
import 'package:synapse/app_providers.dart';
import 'package:synapse/core/app/app_licenses.dart';
import 'package:synapse/core/app/app_scope.dart';
import 'package:synapse/core/config/app_env.dart';
import 'package:synapse/core/config/app_version.dart';
import 'package:synapse/core/db/practice_sandbox.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/error_strings.dart';
import 'package:synapse/core/theme/app_theme.dart';
import 'package:synapse/core/utils/app_asset_loader.dart';
import 'package:synapse/core/utils/app_logger.dart';
import 'package:synapse/core/utils/member_language.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/features/shell/presentation/startup_failed_screen.dart';
import 'package:synapse/features/shell/presentation/storage_locked_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerAppLicenses();
  // This build's version (pubspec.yaml `version:`), before anything sends or compares it.
  await AppVersion.load();
  await EasyLocalization.ensureInitialized();
  await initializeDateFormatting('ar');
  await initializeDateFormatting('en');
  await initializeDateFormatting('ar_EG');
  await initializeDateFormatting('ar_SA');
  Widget home = const AppProviders(child: SynapseApp(lockEnabled: true));
  try {
    if (!AppEnv.isConfigured) {
      // Development builds without env/<name>.json: say what to do instead of failing later.
      throw const _NotConfigured();
    }
    // A practice copy left by a closed or crashed practice run is dropped before anything opens.
    await PracticeSandbox.cleanupOnStart();
    await setupLocator();
    // The sign-in screen speaks like the person who used this PC last (male or female forms).
    await getIt<MemberLanguage>().restoreLastGender();
  } on _NotConfigured {
    home = const _MessageApp(
      StartupFailedScreen(
        titleKey: ErrorStrings.notConfigured,
        bodyKey: ErrorStrings.notConfiguredBody,
      ),
    );
  } on StorageLockedException {
    // The data file exists but its key is missing or wrong: show a blocking screen.
    home = const _MessageApp(StorageLockedScreen());
  } catch (e) {
    // Anything else (for example the secure store is unavailable): a plain screen, never
    // a blank window. Only the type is logged, never the message.
    // Type (and the platform error code, which is never user data) only.
    AppLogger.error(
      'startup failed: ${e.runtimeType}${e is PlatformException ? ' ${e.code}' : ''}',
    );
    home = const _MessageApp(StartupFailedScreen());
  }
  runApp(
    EasyLocalization(
      supportedLocales: const <Locale>[
        Locale('ar', 'EG'),
        Locale('ar', 'SA'),
        Locale('ar'),
        Locale('en'),
      ],
      path: 'assets/translations',
      assetLoader: const AppAssetLoader(),
      ignorePluralRules: false,
      startLocale: const Locale('ar', 'EG'),
      fallbackLocale: const Locale('en'),
      child: AppScope(child: home),
    ),
  );
}

class _NotConfigured implements Exception {
  const _NotConfigured();
}

/// A minimal app that shows one blocking message screen.
class _MessageApp extends StatelessWidget {
  const _MessageApp(this.screen);

  final Widget screen;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      localizationsDelegates: context.localizationDelegates,
      supportedLocales: context.supportedLocales,
      locale: context.locale,
      theme: AppTheme.light(context.locale),
      home: screen,
    );
  }
}
