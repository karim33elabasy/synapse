import 'dart:convert';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:synapse/core/auth/domain/entities/member_gender.dart';

/// Loads the words for each language from `assets/translations/`.
///
/// Each language has one file named like its locale (`ar.json`, `ar-SA.json`, `en.json`).
/// Egyptian Arabic has `ar-EG.json` (the female forms, the wording the clinic already used)
/// and, for a male signed-in member, `ar-EG-male.json`: only the words whose wording
/// changes, merged over the base. With no gender set, the base is shown.
class AppAssetLoader extends AssetLoader {
  const AppAssetLoader();

  /// The gender of the member who is signed in, set by `LanguageSwitcher`. Null shows the
  /// base (female) forms, as before gender was recorded.
  static MemberGender? gender;

  static const String _maleOverlay = 'ar-EG-male.json';

  @override
  Future<Map<String, dynamic>?> load(String path, Locale locale) async {
    final Map<String, dynamic> words = await _read(
      '$path/${locale.toString().replaceAll('_', '-')}.json',
    );
    final bool egyptian = locale.languageCode == 'ar' && locale.countryCode == 'EG';
    if (egyptian && gender == MemberGender.male) {
      _merge(words, await _read('$path/$_maleOverlay'));
    }
    return words;
  }

  static Future<Map<String, dynamic>> _read(String assetPath) async {
    return Map<String, dynamic>.from(json.decode(await rootBundle.loadString(assetPath)) as Map);
  }

  /// Copies every value of [overlay] over [base], nested maps included.
  static void _merge(Map<String, dynamic> base, Map<String, dynamic> overlay) {
    overlay.forEach((String key, dynamic value) {
      final dynamic existing = base[key];
      if (value is Map<String, dynamic> && existing is Map<String, dynamic>) {
        _merge(existing, value);
      } else {
        base[key] = value;
      }
    });
  }
}
