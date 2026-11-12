import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/shell_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/language_switcher.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_icons.dart';

/// The frame of every screen a PC shows before it belongs to a clinic: the product name,
/// one card, and the language switch. No rail, no patients.
class WelcomeFrame extends StatelessWidget {
  const WelcomeFrame({required this.title, required this.child, this.intro, super.key});

  final String title;
  final String? intro;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final bool isArabic = context.locale.languageCode == 'ar';
    return Material(
      color: c.canvas,
      child: SafeArea(
        child: Column(
          children: <Widget>[
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: Padding(
                padding: const EdgeInsets.all(AppSizes.s16),
                child: AppButton(
                  key: const ValueKey<String>('language_switch'),
                  label: ShellStrings.languageSwitch.tr(),
                  icon: AppIcons.language,
                  variant: AppButtonVariant.ghost,
                  onPressed: () =>
                      LanguageSwitcher.switchTo(context, Locale(isArabic ? 'en' : 'ar')),
                ),
              ),
            ),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(AppSizes.s24),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: AppSizes.sheetNarrow),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Text(
                          CommonStrings.appName.tr(),
                          textAlign: TextAlign.center,
                          style: context.type.display.copyWith(color: c.primary),
                        ),
                        const SizedBox(height: AppSizes.s24),
                        AppCard(
                          padding: const EdgeInsets.all(AppSizes.s24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              Text(
                                title,
                                style: context.type.headline.copyWith(color: c.textPrimary),
                              ),
                              if (intro != null) ...<Widget>[
                                const SizedBox(height: AppSizes.s4),
                                Text(
                                  intro!,
                                  style: context.type.body.copyWith(color: c.textSecondary),
                                ),
                              ],
                              const SizedBox(height: AppSizes.s20),
                              child,
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
