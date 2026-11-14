import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:synapse/core/auth/domain/entities/member_gender.dart';
import 'package:synapse/core/utils/app_asset_loader.dart';

/// The languages the app offers. Arabic comes in three forms: Egyptian (the clinic's
/// everyday wording, male or female forms by the signed-in member's gender), Saudi, and
/// standard (professional) Arabic.
///
/// The labels are each language's own name, so they never change with the screen language.
enum AppLanguage {
  egyptian(Locale('ar', 'EG'), 'عربي مصري'),
  saudi(Locale('ar', 'SA'), 'عربي سعودي'),
  standard(Locale('ar'), 'العربية الفصحى'),
  english(Locale('en'), 'English');

  const AppLanguage(this.locale, this.label);

  final Locale locale;
  final String label;

  /// The language a clinic in [country] (ISO code, e.g. `EG`, `SA`) starts with: Egyptian for Egypt,
  /// Saudi for Saudi Arabia, standard Arabic for every other country (the Gulf and the rest).
  static AppLanguage forCountry(String? country) => switch ((country ?? '').toUpperCase()) {
    'EG' => AppLanguage.egyptian,
    'SA' => AppLanguage.saudi,
    _ => AppLanguage.standard,
  };

  /// The offered language for [locale]. Any other Arabic reads as standard Arabic.
  static AppLanguage fromLocale(Locale locale) {
    for (final AppLanguage l in AppLanguage.values) {
      if (l.locale.languageCode == locale.languageCode &&
          (l.locale.countryCode ?? '') == (locale.countryCode ?? '')) {
        return l;
      }
    }
    return locale.languageCode == 'en' ? AppLanguage.english : AppLanguage.standard;
  }
}

/// Switches the app language and then rebuilds every screen.
///
/// `.tr()` alone does not make a widget rebuild, so const screens would keep their old
/// words. After the new translations are loaded, [generation] changes; the router
/// (`core/router/app_router.dart`) wraps every page in a widget keyed by it, so each page
/// is recreated once with the new words. Every route must be created through `AppRouter._page`.
abstract class LanguageSwitcher {
  static final ValueNotifier<int> generation = ValueNotifier<int>(0);

  /// Gives a context that is still mounted, for changes made outside the widget tree (for
  /// example when a member unlocks). Set once by the app.
  static BuildContext? Function()? contextProvider;

  /// Remembers on this PC that a person picked the language themselves, so the clinic's country no
  /// longer chooses it. Set once by the app.
  static Future<void> Function()? onUserChoice;

  /// A person picked [locale] from the language list.
  static Future<void> choose(BuildContext context, Locale locale) async {
    await onUserChoice?.call();
    if (context.mounted) {
      await switchTo(context, locale);
    }
  }

  /// Follows the clinic's country until a person picks a language on this PC: Egyptian for an
  /// Egyptian clinic, Saudi for a Saudi one, standard Arabic elsewhere.
  static Future<void> applyCountry(String? country, {required bool userChose}) async {
    if (userChose || country == null || country.isEmpty) {
      return;
    }
    final BuildContext? context = contextProvider?.call();
    if (context == null || !context.mounted) {
      return;
    }
    final AppLanguage current = AppLanguage.fromLocale(context.locale);
    final AppLanguage wanted = AppLanguage.forCountry(country);
    // English stays English: the country only picks among the Arabic forms.
    if (current != AppLanguage.english && current != wanted) {
      await switchTo(context, wanted.locale);
    }
  }

  static Future<void> switchTo(BuildContext context, Locale locale) async {
    await context.setLocale(locale);
    // Default formatting stays on the plain language, so numbers keep Western digits (0-9).
    Intl.defaultLocale = locale.languageCode;
    WidgetsBinding.instance.addPostFrameCallback((_) => generation.value++);
    WidgetsBinding.instance.scheduleFrame();
  }

  /// Applies the gender of the member who just unlocked. It only changes the Egyptian
  /// Arabic wording; other languages are not affected. Reloads the words only when the
  /// Egyptian form is shown and the gender really changed.
  static Future<void> applyMemberGender(MemberGender? gender) async {
    if (AppAssetLoader.gender == gender) {
      return;
    }
    AppAssetLoader.gender = gender;
    final BuildContext? context = contextProvider?.call();
    if (context == null || !context.mounted) {
      return;
    }
    final Locale current = context.locale;
    if (AppLanguage.fromLocale(current) == AppLanguage.egyptian) {
      await switchTo(context, current);
    }
  }
}
