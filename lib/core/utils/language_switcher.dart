import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:synapse/core/auth/domain/entities/member_gender.dart';
import 'package:synapse/core/utils/app_asset_loader.dart';

/// The languages the app offers. Arabic comes in three forms: Egyptian (the clinic's
/// everyday wording, spoken to a woman or to a man), Saudi, and standard (professional) Arabic.
///
/// A member who never chose gets Egyptian in the forms of their gender; picking one of the two
/// Egyptian entries fixes the forms whatever the gender. The choice is kept with the member's
/// account (`members.locale`, see `MemberLanguage`).
///
/// The labels are each language's own name, so they never change with the screen language.
enum AppLanguage {
  egyptian(Locale('ar', 'EG'), 'عربي مصري (مؤنث)'),
  egyptianMale(Locale('ar', 'EG'), 'عربي مصري (مذكر)', 'ar-EG-male'),
  saudi(Locale('ar', 'SA'), 'عربي سعودي'),
  standard(Locale('ar'), 'العربية الفصحى'),
  english(Locale('en'), 'English');

  const AppLanguage(this.locale, this.label, [this._tag]);

  final Locale locale;
  final String label;
  final String? _tag;

  /// True for the two Egyptian Arabic entries (same words file, female or male forms).
  bool get isEgyptian => this == egyptian || this == egyptianMale;

  /// The Egyptian forms this entry fixes: male, female, or null for any other language.
  MemberGender? get form => switch (this) {
    egyptian => MemberGender.female,
    egyptianMale => MemberGender.male,
    _ => null,
  };

  /// The entry showing now for [locale]: Egyptian in male forms reads as [egyptianMale].
  static AppLanguage shown(Locale locale) {
    final AppLanguage l = fromLocale(locale);
    return l == egyptian && AppAssetLoader.gender == MemberGender.male ? egyptianMale : l;
  }

  /// The language a clinic in [country] (ISO code, e.g. `EG`, `SA`) starts with: Egyptian for Egypt,
  /// Saudi for Saudi Arabia, standard Arabic for every other country (the Gulf and the rest).
  static AppLanguage forCountry(String? country) => switch ((country ?? '').toUpperCase()) {
    'EG' => AppLanguage.egyptian,
    'SA' => AppLanguage.saudi,
    _ => AppLanguage.standard,
  };

  /// The stored code of this language (`ar-EG`, `ar-EG-male`, `ar-SA`, `ar`, `en`).
  String get tag => _tag ?? locale.toLanguageTag();

  /// The language stored as [tag], or null for nothing or an unknown code.
  static AppLanguage? fromTag(String? tag) {
    for (final AppLanguage l in AppLanguage.values) {
      if (l.tag == tag) {
        return l;
      }
    }
    return null;
  }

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

  /// A person picked [language] from the language list. For the member working (or picked on
  /// the lock screen) it is saved to their account by [onMemberChoice].
  static Future<void> choose(BuildContext context, AppLanguage language) async {
    await onUserChoice?.call();
    await onMemberChoice?.call(language);
    final MemberGender? form = language.form;
    if (form != null) {
      AppAssetLoader.gender = form;
    }
    if (context.mounted) {
      // Changing only the Egyptian forms keeps the locale: reload the words all the same.
      await switchTo(context, language.locale);
    }
  }

  /// True while a member's own (account) language is shown: the clinic's country no longer
  /// picks the Arabic. Set by `MemberLanguage`.
  static bool memberLanguageActive = false;

  /// Follows the clinic's country until a person picks a language on this PC: Egyptian for an
  /// Egyptian clinic, Saudi for a Saudi one, standard Arabic elsewhere.
  static Future<void> applyCountry(String? country, {required bool userChose}) async {
    if (userChose || memberLanguageActive || country == null || country.isEmpty) {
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

  /// Remembers a language a person picked for the member working now (or the one chosen on the
  /// lock screen), so each person on this PC keeps their own. Set once by the app.
  static Future<void> Function(AppLanguage language)? onMemberChoice;

  /// Applies a member's wording at once: their gender (only the Egyptian Arabic forms change)
  /// and, when given, their own language. Reloads the words once, and only when something
  /// shown changes.
  static Future<void> applyMember({required MemberGender? gender, Locale? locale}) async {
    final bool genderChanged = AppAssetLoader.gender != gender;
    AppAssetLoader.gender = gender;
    final BuildContext? context = contextProvider?.call();
    if (context == null || !context.mounted) {
      return;
    }
    final Locale current = context.locale;
    final Locale target = locale ?? current;
    if (target != current ||
        (genderChanged && AppLanguage.fromLocale(target) == AppLanguage.egyptian)) {
      await switchTo(context, target);
    }
  }

  /// Applies the gender of the member who is working. It only changes the Egyptian Arabic
  /// wording; other languages are not affected.
  static Future<void> applyMemberGender(MemberGender? gender) => applyMember(gender: gender);
}
