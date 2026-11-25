import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

/// The bundled interface fonts and their licence files (SIL Open Font License 1.1).
/// IBM Plex (printed documents and the fallback) keeps its own `OFL.txt`.
const List<({List<String> packages, String asset})> fontLicenseFiles =
    <({List<String> packages, String asset})>[
      (packages: <String>['Space Grotesk'], asset: 'assets/fonts/OFL-SpaceGrotesk.txt'),
      (packages: <String>['Inter'], asset: 'assets/fonts/OFL-Inter.txt'),
      (packages: <String>['Noto Kufi Arabic'], asset: 'assets/fonts/OFL-NotoKufiArabic.txt'),
      (packages: <String>['JetBrains Mono'], asset: 'assets/fonts/OFL-JetBrainsMono.txt'),
      (packages: <String>['IBM Plex Sans', 'IBM Plex Sans Arabic'], asset: 'assets/fonts/OFL.txt'),
    ];

/// Adds the font licences to Flutter's licence page. Call once before `runApp`.
/// A licence file that cannot be read is skipped (the page then lacks that notice, nothing else breaks).
void registerAppLicenses() {
  LicenseRegistry.addLicense(() async* {
    for (final ({List<String> packages, String asset}) entry in fontLicenseFiles) {
      String text;
      try {
        text = await rootBundle.loadString(entry.asset);
      } catch (_) {
        continue;
      }
      yield LicenseEntryWithLineBreaks(entry.packages, text);
    }
  });
}
