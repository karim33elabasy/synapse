import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:synapse/app.dart';
import 'package:synapse/app_providers.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/theme/app_theme.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/features/shell/presentation/storage_locked_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await EasyLocalization.ensureInitialized();
  await initializeDateFormatting('ar');
  await initializeDateFormatting('en');
  bool locked = false;
  try {
    await setupLocator();
  } on StorageLockedException {
    // The data file exists but its key is missing or wrong: show a blocking screen.
    locked = true;
  }
  runApp(
    EasyLocalization(
      supportedLocales: const <Locale>[Locale('ar'), Locale('en')],
      path: 'assets/translations',
      startLocale: const Locale('ar'),
      fallbackLocale: const Locale('en'),
      child: locked ? const _LockedApp() : const AppProviders(child: SynapseApp()),
    ),
  );
}

class _LockedApp extends StatelessWidget {
  const _LockedApp();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      localizationsDelegates: context.localizationDelegates,
      supportedLocales: context.supportedLocales,
      locale: context.locale,
      theme: AppTheme.light(context.locale),
      home: const StorageLockedScreen(),
    );
  }
}
