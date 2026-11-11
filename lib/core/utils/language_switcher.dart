import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';

/// Switches the app language and then rebuilds every screen.
///
/// `.tr()` alone does not make a widget rebuild, so const screens would keep their old
/// words. After the new translations are loaded, [generation] changes; the router
/// (`core/router/app_router.dart`) wraps every page in a widget keyed by it, so each page
/// is recreated once with the new words. Every route must be created through `AppRouter._page`.
abstract class LanguageSwitcher {
  static final ValueNotifier<int> generation = ValueNotifier<int>(0);

  static Future<void> switchTo(BuildContext context, Locale locale) async {
    await context.setLocale(locale);
    WidgetsBinding.instance.addPostFrameCallback((_) => generation.value++);
    WidgetsBinding.instance.scheduleFrame();
  }
}
