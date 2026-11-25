import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/features/automation/domain/catalogue/catalogue_entry.dart';
import 'package:synapse/features/automation/domain/catalogue/variables.dart';
import 'package:synapse/features/automation/domain/entities/message_template.dart';
import 'package:synapse/features/automation/domain/rules/template_rules.dart';

/// A phone-sized picture of the message as the person sees it: header, text, footer and buttons, with example values
/// in place of the variables (a missing one shows its fallback), laid out in the message's own language direction.
class TemplatePreview extends StatelessWidget {
  const TemplatePreview({
    required this.language,
    required this.header,
    required this.body,
    required this.footer,
    required this.buttons,
    required this.fallbacks,
    this.values,
    super.key,
  });

  final String language;
  final String header;
  final String body;
  final String footer;
  final List<TemplateButton> buttons;
  final Map<String, String> fallbacks;

  /// The person's values; null shows the catalogue's examples.
  final Map<String, String>? values;

  /// Phone width of the preview.
  static const double width = 320;

  Map<String, String> _examples() => <String, String>{
    for (final String k in TemplateRules.variablesOf(header: header, body: body, footer: footer))
      if (MessageVariables.byKey(k) case final CatalogueEntry e?) k: e.example.tr(),
  };

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final Map<String, String> v = values ?? _examples();
    String fill(String s) =>
        TemplateRules.render(s, v, fallbacks, missing: AutomationStrings.msgPreviewMissing.tr());
    final ui.TextDirection dir = language.startsWith('ar')
        ? ui.TextDirection.rtl
        : ui.TextDirection.ltr;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSizes.s8,
      children: <Widget>[
        AppInfoLabel(
          label: AutomationStrings.msgPreview.tr(),
          description: values == null ? AutomationStrings.msgPreviewDesc.tr() : null,
        ),
        Center(
          child: Container(
            width: width,
            padding: const EdgeInsets.all(AppSizes.s12),
            decoration: BoxDecoration(
              color: c.surfaceSunken,
              borderRadius: BorderRadius.circular(AppSizes.rLg),
              border: Border.all(color: c.border),
            ),
            child: Directionality(
              textDirection: dir,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSizes.s4,
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.all(AppSizes.s12),
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: BorderRadius.circular(AppSizes.rLg),
                      border: Border.all(color: c.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: AppSizes.s4,
                      children: <Widget>[
                        if (header.trim().isNotEmpty) Text(fill(header), style: t.bodyStrong),
                        Text(
                          body.trim().isEmpty ? AutomationStrings.msgPreviewEmpty.tr() : fill(body),
                          style: t.body.copyWith(
                            color: body.trim().isEmpty ? c.textMuted : c.textPrimary,
                          ),
                        ),
                        if (footer.trim().isNotEmpty)
                          Text(fill(footer), style: t.caption.copyWith(color: c.textMuted)),
                      ],
                    ),
                  ),
                  for (final TemplateButton b in buttons)
                    if (b.text.trim().isNotEmpty) _PreviewButton(button: b),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _PreviewButton extends StatelessWidget {
  const _PreviewButton({required this.button});

  final TemplateButton button;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final IconData icon = switch (button.type) {
      TemplateButtonType.quickReply => AppIcons.undo,
      TemplateButtonType.url => AppIcons.next(context),
      TemplateButtonType.phone => AppIcons.phone,
    };
    return Container(
      padding: const EdgeInsets.symmetric(vertical: AppSizes.s8),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(AppSizes.rMd),
        border: Border.all(color: c.border),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: AppSizes.s4,
        children: <Widget>[
          Icon(icon, size: AppSizes.s16, color: c.primary),
          Flexible(
            child: Text(
              button.text.trim(),
              style: context.type.bodyStrong.copyWith(color: c.primary),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
