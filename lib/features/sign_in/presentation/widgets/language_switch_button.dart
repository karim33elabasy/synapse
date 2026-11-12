import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/shell_strings.dart';
import 'package:synapse/core/utils/language_switcher.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';

/// Switches between Arabic and English on screens that have no top bar.
class LanguageSwitchButton extends StatelessWidget {
  const LanguageSwitchButton({super.key});

  @override
  Widget build(BuildContext context) {
    final bool isArabic = context.locale.languageCode == 'ar';
    return AppButton(
      key: const ValueKey<String>('language_switch'),
      label: ShellStrings.languageSwitch.tr(),
      icon: AppIcons.language,
      variant: AppButtonVariant.ghost,
      onPressed: () => LanguageSwitcher.switchTo(context, Locale(isArabic ? 'en' : 'ar')),
    );
  }
}
