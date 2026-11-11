import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

/// Loads every bundled font (IBM Plex, Phosphor icons) so widget tests and goldens render
/// real text instead of boxes.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final String manifest = await rootBundle.loadString('FontManifest.json');
  final List<dynamic> families = jsonDecode(manifest) as List<dynamic>;
  for (final dynamic f in families) {
    final Map<String, dynamic> family = f as Map<String, dynamic>;
    final FontLoader loader = FontLoader(family['family'] as String);
    for (final dynamic font in family['fonts'] as List<dynamic>) {
      loader.addFont(
        rootBundle.load((font as Map<String, dynamic>)['asset'] as String),
      );
    }
    await loader.load();
  }
  await initializeDateFormatting('ar');
  await initializeDateFormatting('en');
  await testMain();
}
