import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_description.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/features/automation/domain/catalogue/catalogue_entry.dart';
import 'package:synapse/features/automation/domain/catalogue/variables.dart';
import 'package:synapse/features/automation/domain/entities/message_template.dart';
import 'package:synapse/features/automation/domain/rules/template_rules.dart';
import 'package:synapse/features/automation/presentation/messages/widgets/template_draft.dart';
import 'package:synapse/features/automation/presentation/messages/widgets/template_labels.dart';

/// The fields of the message editor (specs/017 ui-contract "Messages"): kind, names, category with its price,
/// language, header, text with the variables menu, footer, and a fallback per variable used.
class TemplateForm extends StatelessWidget {
  const TemplateForm({
    required this.draft,
    required this.prices,
    required this.enabled,
    required this.isNew,
    this.errors = const <String, String>{},
    super.key,
  });

  final TemplateDraft draft;

  /// The clinic's country and Meta's prices there.
  final TemplatesContext prices;
  final bool enabled;
  final bool isNew;

  /// Field → message of the last refused save.
  final Map<String, String> errors;

  @override
  Widget build(BuildContext context) {
    final bool session = draft.isSession;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s16,
      children: <Widget>[
        if (isNew)
          AppSegmented<TemplateKind>(
            key: const ValueKey<String>('msg_kind'),
            label: AutomationStrings.msgKind.tr(),
            description: TemplateLabels.kindDescription(draft.kind),
            help: AutomationStrings.msgKindHelp.tr(),
            value: draft.kind,
            onChanged: draft.setKind,
            segments: <AppSegment<TemplateKind>>[
              for (final TemplateKind k in TemplateKind.values)
                AppSegment<TemplateKind>(value: k, label: TemplateLabels.kind(k)),
            ],
          ),
        AppTextField(
          key: const ValueKey<String>('msg_name_en'),
          controller: draft.nameEn,
          label: AutomationStrings.msgNameEn.tr(),
          description: AutomationStrings.msgNameDesc.tr(),
          help: AutomationStrings.msgNameEnHelp.tr(),
          maxLength: TemplateRules.nameMax,
          errorText: errors[TemplateFields.name],
          enabled: enabled,
          autofocus: isNew,
          ltr: true,
        ),
        AppTextField(
          key: const ValueKey<String>('msg_name_ar'),
          controller: draft.nameAr,
          label: AutomationStrings.msgNameAr.tr(),
          help: AutomationStrings.msgNameArHelp.tr(),
          maxLength: TemplateRules.nameMax,
          enabled: enabled,
        ),
        AppTextField(
          controller: draft.descriptionEn,
          label: AutomationStrings.msgDescriptionEn.tr(),
          help: AutomationStrings.msgDescriptionHelp.tr(),
          kind: AppTextFieldKind.multiline,
          maxLength: TemplateRules.descriptionMax,
          enabled: enabled,
          ltr: true,
        ),
        AppTextField(
          controller: draft.descriptionAr,
          label: AutomationStrings.msgDescriptionAr.tr(),
          help: AutomationStrings.msgDescriptionHelp.tr(),
          kind: AppTextFieldKind.multiline,
          maxLength: TemplateRules.descriptionMax,
          enabled: enabled,
        ),
        if (!session) _category(),
        AppSegmented<String>(
          key: const ValueKey<String>('msg_language'),
          label: AutomationStrings.msgLanguage.tr(),
          help: AutomationStrings.msgLanguageHelp.tr(),
          value: draft.language,
          onChanged: (String l) {
            if (enabled && isNew) {
              draft.setLanguage(l);
            }
          },
          segments: <AppSegment<String>>[
            for (final String l in TemplateRules.languages)
              AppSegment<String>(value: l, label: TemplateLabels.language(l)),
          ],
        ),
        if (!session)
          AppTextField(
            key: const ValueKey<String>('msg_header'),
            controller: draft.header,
            label: AutomationStrings.msgHeader.tr(),
            help: AutomationStrings.msgHeaderHelp.tr(),
            optionalTag: AutomationStrings.msgOptional.tr(),
            maxLength: TemplateRules.headerMax,
            errorText: errors[TemplateFields.header],
            enabled: enabled,
          ),
        AppTextField(
          key: const ValueKey<String>('msg_body'),
          controller: draft.body,
          label: AutomationStrings.msgBody.tr(),
          description: AutomationStrings.msgBodyDesc.tr(),
          help: AutomationStrings.msgBodyHelp.tr(),
          kind: AppTextFieldKind.multiline,
          minLines: 4,
          maxLines: 10,
          maxLength: TemplateRules.bodyMax,
          errorText: errors[TemplateFields.body],
          enabled: enabled,
        ),
        _VariablesMenu(draft: draft, enabled: enabled),
        if (!session)
          AppTextField(
            key: const ValueKey<String>('msg_footer'),
            controller: draft.footer,
            label: AutomationStrings.msgFooter.tr(),
            help: AutomationStrings.msgFooterHelp.tr(),
            optionalTag: AutomationStrings.msgOptional.tr(),
            maxLength: TemplateRules.footerMax,
            errorText: errors[TemplateFields.footer],
            enabled: enabled,
          ),
        if (draft.variables.isNotEmpty) _Fallbacks(draft: draft, enabled: enabled),
      ],
    );
  }

  Widget _category() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: AppSizes.s8,
    children: <Widget>[
      AppSegmented<TemplateCategory>(
        key: const ValueKey<String>('msg_category'),
        label: AutomationStrings.msgCategory.tr(),
        help: AutomationStrings.msgCategoryHelp.tr(),
        value: draft.category,
        onChanged: (TemplateCategory c) {
          if (enabled) {
            draft.setCategory(c);
          }
        },
        segments: <AppSegment<TemplateCategory>>[
          for (final TemplateCategory c in TemplateCategory.values)
            AppSegment<TemplateCategory>(value: c, label: TemplateLabels.category(c)),
        ],
      ),
      AppDescription(
        '${TemplateLabels.categoryExplanation(draft.category)} ${TemplateLabels.price(prices, draft.category)}',
      ),
      if (errors[TemplateFields.category] != null) AppDescription(errors[TemplateFields.category]!),
    ],
  );
}

/// The variables menu: one chip per variable of the catalogue; a click puts it at the cursor of the text.
class _VariablesMenu extends StatelessWidget {
  const _VariablesMenu({required this.draft, required this.enabled});

  final TemplateDraft draft;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSizes.s8,
      children: <Widget>[
        AppInfoLabel(
          label: AutomationStrings.msgVariables.tr(),
          description: AutomationStrings.msgVariablesDesc.tr(),
          help: AutomationStrings.msgVariablesHelp.tr(),
        ),
        Wrap(
          spacing: AppSizes.s8,
          runSpacing: AppSizes.s8,
          children: <Widget>[
            for (final CatalogueEntry v in MessageVariables.all)
              AppChip(
                key: ValueKey<String>('msg_var_${v.key}'),
                label: v.name.tr(),
                selected: draft.variables.contains(v.key),
                onPressed: enabled ? () => draft.insertVariable(v.key) : null,
              ),
          ],
        ),
      ],
    );
  }
}

/// "If the value is missing, write…" for each variable the message uses.
class _Fallbacks extends StatelessWidget {
  const _Fallbacks({required this.draft, required this.enabled});

  final TemplateDraft draft;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s8,
      children: <Widget>[
        AppInfoLabel(
          label: AutomationStrings.msgFallbacks.tr(),
          description: AutomationStrings.msgFallbacksDesc.tr(),
        ),
        for (final String v in draft.variables)
          _FallbackField(
            key: ValueKey<String>('msg_fallback_$v'),
            draft: draft,
            variable: v,
            enabled: enabled,
          ),
      ],
    );
  }
}

class _FallbackField extends StatefulWidget {
  const _FallbackField({
    required this.draft,
    required this.variable,
    required this.enabled,
    super.key,
  });

  final TemplateDraft draft;
  final String variable;
  final bool enabled;

  @override
  State<_FallbackField> createState() => _FallbackFieldState();
}

class _FallbackFieldState extends State<_FallbackField> {
  late final TextEditingController _c = TextEditingController(
    text: widget.draft.fallbacks[widget.variable] ?? '',
  );

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final CatalogueEntry? v = MessageVariables.byKey(widget.variable);
    final String name = v?.name.tr() ?? widget.variable;
    return AppTextField(
      controller: _c,
      label: AutomationStrings.msgFallbackFor.tr(args: <String>[name]),
      help: AutomationStrings.msgFallbackHelp.tr(),
      // The variable's explanation from the catalogue (FR-039).
      description: v?.description.tr(),
      placeholder: AutomationStrings.msgFallbackNone.tr(),
      maxLength: TemplateRules.fallbackMax,
      enabled: widget.enabled,
      onChanged: (String t) => widget.draft.setFallback(widget.variable, t),
    );
  }
}
