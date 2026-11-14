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

  static Future<void> switchTo(BuildContext context, Locale locale) async {
    await context.setLocale(locale);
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
