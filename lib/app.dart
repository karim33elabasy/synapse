import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

/// Placeholder root until the shell is built (US1).
class SynapseApp extends StatelessWidget {
  const SynapseApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      localizationsDelegates: context.localizationDelegates,
      supportedLocales: context.supportedLocales,
      locale: context.locale,
      home: Scaffold(body: Center(child: Text('common.app_name'.tr()))),
    );
  }
}
