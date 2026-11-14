import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/widgets.dart' as pw;

/// The fonts printed documents use: IBM Plex Sans for English, IBM Plex Sans Arabic for Arabic.
class DocumentFonts {
  const DocumentFonts({
    required this.latin,
    required this.latinBold,
    required this.arabic,
    required this.arabicBold,
  });

  final pw.Font latin;
  final pw.Font latinBold;
  final pw.Font arabic;
  final pw.Font arabicBold;

  static DocumentFonts? _cache;

  static Future<DocumentFonts> load() async {
    final DocumentFonts? hit = _cache;
    if (hit != null) {
      return hit;
    }
    Future<pw.Font> font(String file) async =>
        pw.Font.ttf(await rootBundle.load('assets/fonts/$file'));
    final DocumentFonts loaded = DocumentFonts(
      latin: await font('IBMPlexSans-Regular.ttf'),
      latinBold: await font('IBMPlexSans-SemiBold.ttf'),
      arabic: await font('IBMPlexSansArabic-Regular.ttf'),
      arabicBold: await font('IBMPlexSansArabic-SemiBold.ttf'),
    );
    _cache = loaded;
    return loaded;
  }

  /// The theme for a page in [languageCode]; the other script is the fallback so mixed text prints.
  pw.ThemeData themeFor(String languageCode) {
    final bool ar = languageCode == 'ar';
    return pw.ThemeData.withFont(
      base: ar ? arabic : latin,
      bold: ar ? arabicBold : latinBold,
      fontFallback: <pw.Font>[ar ? latin : arabic],
    );
  }
}

/// The clinic logo as a PDF image, or null when there is none or its bytes are not a readable image: a bad
/// file must never stop a receipt or a closing report from printing.
pw.ImageProvider? pdfLogo(List<int>? bytes) {
  if (bytes == null || bytes.isEmpty) {
    return null;
  }
  try {
    return pw.MemoryImage(Uint8List.fromList(bytes));
  } on Object {
    return null;
  }
}
