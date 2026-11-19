import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/shell_strings.dart';
import 'package:synapse/core/utils/language_switcher.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';

/// Opens the list of languages (Egyptian female or male forms, Saudi, standard Arabic, English)
/// and switches to the one chosen; the choice is saved to the member's account. Used on the sign-in screen and in the top bar.
class LanguagePickerButton extends StatelessWidget {
  const LanguagePickerButton({super.key});

  @override
  Widget build(BuildContext context) {
    final AppLanguage current = AppLanguage.shown(context.locale);
    return PopupMenuButton<AppLanguage>(
      key: const ValueKey<String>('language_switch'),
      tooltip: ShellStrings.languageSwitch.tr(),
      initialValue: current,
      onSelected: (AppLanguage language) => LanguageSwitcher.choose(context, language),
      itemBuilder: (BuildContext context) => <PopupMenuEntry<AppLanguage>>[
        for (final AppLanguage language in AppLanguage.values)
          CheckedPopupMenuItem<AppLanguage>(
            key: ValueKey<String>('language_${language.name}'),
            value: language,
            checked: language == current,
            child: Text(language.label),
          ),
      ],
      // The button itself does not take the tap: the menu opens from this widget.
      child: IgnorePointer(
        child: AppButton(
          label: ShellStrings.languageSwitch.tr(),
          icon: AppIcons.language,
          variant: AppButtonVariant.ghost,
          onPressed: () {},
        ),
      ),
    );
  }
}
