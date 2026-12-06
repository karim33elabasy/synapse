import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:synapse/core/config/app_version.dart';
import 'package:synapse/core/widgets/hairline/hairline_clock.dart';

import 'helpers/pubspec_version.dart';

/// Golden pictures differ by a few pixels between Flutter versions (anti-aliasing). A change
/// of up to 1% of the pixels is accepted; a real layout, colour or text change is far larger.
class TolerantGoldenComparator extends LocalFileComparator {
  TolerantGoldenComparator(super.testFile, {this.tolerance = 0.01});

  final double tolerance;

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    final ComparisonResult result = await GoldenFileComparator.compareLists(
      imageBytes,
      await getGoldenBytes(golden),
    );
    if (!result.passed && result.diffPercent > tolerance) {
      final String error = await generateFailureOutput(result, golden, basedir);
      throw FlutterError(error);
    }
    return true;
  }
}

/// Loads every bundled font (IBM Plex, Phosphor icons) so widget tests and goldens render
/// real text instead of boxes.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  goldenFileComparator = TolerantGoldenComparator(
    Uri.parse('${Directory.current.path}/test/goldens/_.dart'),
  );
  final String manifest = await rootBundle.loadString('FontManifest.json');
  final List<dynamic> families = jsonDecode(manifest) as List<dynamic>;
  for (final dynamic f in families) {
    final Map<String, dynamic> family = f as Map<String, dynamic>;
    final FontLoader loader = FontLoader(family['family'] as String);
    for (final dynamic font in family['fonts'] as List<dynamic>) {
      loader.addFont(rootBundle.load((font as Map<String, dynamic>)['asset'] as String));
    }
    await loader.load();
  }
  // Hairline figures stay at their rest pose in tests: no ticker, so goldens are deterministic and
  // `pumpAndSettle` does not wait for a figure that plays. The figure tests switch it off.
  HairlineClockScope.debugFreeze = true;
  await initializeDateFormatting('ar');
  await initializeDateFormatting('en');
  // The app reads its version from the build; tests use pubspec.yaml's, the one source of truth.
  final ({String name, String build}) version = pubspecVersion();
  AppVersion.debugSet(version.name, build: version.build);
  await testMain();
}
