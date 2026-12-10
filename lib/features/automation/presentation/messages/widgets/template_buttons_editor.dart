import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/features/automation/domain/entities/message_template.dart';
import 'package:synapse/features/automation/domain/rules/template_rules.dart';
import 'package:synapse/features/automation/presentation/messages/widgets/template_draft.dart';

/// The buttons of a message: quick replies (a template's up to ten, with links and a call; a conversation message's
/// up to three). A quick reply can be the "talk to someone" choice that hands the person to reception.
class TemplateButtonsEditor extends StatelessWidget {
  const TemplateButtonsEditor({
    required this.draft,
    required this.enabled,
    this.errorText,
    super.key,
  });

  final TemplateDraft draft;
  final bool enabled;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    final int max = draft.isSession
        ? TemplateRules.sessionButtonsMax
        : TemplateRules.templateButtonsMax;
    final bool full = draft.buttons.length >= max;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s8,
      children: <Widget>[
        AppInfoLabel(
          label: AutomationStrings.msgButtons.tr(),
          description:
              (draft.isSession
                      ? AutomationStrings.msgButtonsSessionDesc
                      : AutomationStrings.msgButtonsDesc)
                  .tr(),
          help: AutomationStrings.msgButtonsHelp.tr(),
        ),
        for (int i = 0; i < draft.buttons.length; i++)
          _ButtonRow(
            key: ValueKey<String>('msg_button_${draft.buttons[i].key ?? i}_$i'),
            draft: draft,
            index: i,
            enabled: enabled,
          ),
        if (errorText != null)
          Text(errorText!, style: context.type.caption.copyWith(color: context.colors.danger)),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: AppButton(
            key: const ValueKey<String>('msg_add_button'),
            label: AutomationStrings.msgAddButton.tr(),
            icon: AppIcons.add,
            variant: AppButtonVariant.secondary,
            onPressed: enabled && !full ? draft.addButton : null,
            disabledReason: full
                ? AutomationStrings.msgButtonsFull.counted(max)
                : AutomationStrings.msgLockedReason.tr(),
          ),
        ),
      ],
    );
  }
}

class _ButtonRow extends StatefulWidget {
  const _ButtonRow({required this.draft, required this.index, required this.enabled, super.key});

  final TemplateDraft draft;
  final int index;
  final bool enabled;

  @override
  State<_ButtonRow> createState() => _ButtonRowState();
}

class _ButtonRowState extends State<_ButtonRow> {
  late final TemplateButton _b = widget.draft.buttons[widget.index];
  late final TextEditingController _text = TextEditingController(text: _b.text);
  late final TextEditingController _target = TextEditingController(
    text: _b.type == TemplateButtonType.url ? (_b.url ?? '') : (_b.phone ?? ''),
  );

  @override
  void dispose() {
    _text.dispose();
    _target.dispose();
    super.dispose();
  }

  TemplateButton get _now => widget.draft.buttons[widget.index];

  void _set(TemplateButton b) => widget.draft.setButton(widget.index, b);

  String _typeLabel(TemplateButtonType t) => switch (t) {
    TemplateButtonType.quickReply => AutomationStrings.msgButtonQuickReply.tr(),
    TemplateButtonType.url => AutomationStrings.msgButtonUrl.tr(),
    TemplateButtonType.phone => AutomationStrings.msgButtonPhone.tr(),
  };

  @override
  Widget build(BuildContext context) {
    final TemplateButton b = _now;
    final AppColors c = context.colors;
    final int textMax = widget.draft.isSession
        ? TemplateRules.sessionButtonTextMax
        : TemplateRules.templateButtonTextMax;
    return Container(
      padding: const EdgeInsets.all(AppSizes.s12),
      decoration: BoxDecoration(
        border: Border.all(color: c.border),
        borderRadius: BorderRadius.circular(AppSizes.rMd),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s8,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: AppSizes.s8,
            children: <Widget>[
              if (!widget.draft.isSession)
                Expanded(
                  child: AppSelect<TemplateButtonType>(
                    label: AutomationStrings.msgButtonType.tr(),
                    help: AutomationStrings.msgButtonTypeHelp.tr(),
                    placeholder: AutomationStrings.msgButtonType.tr(),
                    items: TemplateButtonType.values,
                    labelOf: _typeLabel,
                    value: b.type,
                    onChanged: (TemplateButtonType t) {
                      if (widget.enabled) {
                        _target.clear();
                        _set(TemplateButton(type: t, text: b.text, key: b.key));
                      }
                    },
                  ),
                ),
              Expanded(
                flex: 2,
                child: AppTextField(
                  controller: _text,
                  label: AutomationStrings.msgButtonText.tr(),
                  help: AutomationStrings.msgButtonTextHelp.counted(textMax),
                  maxLength: textMax,
                  enabled: widget.enabled,
                  onChanged: (String v) => _set(_now.copyWith(text: v)),
                ),
              ),
              AppIconButton(
                icon: AppIcons.close,
                tooltip: AutomationStrings.msgRemoveButton.tr(),
                onPressed: widget.enabled ? () => widget.draft.removeButton(widget.index) : null,
              ),
            ],
          ),
          if (b.type == TemplateButtonType.url || b.type == TemplateButtonType.phone)
            AppTextField(
              controller: _target,
              label:
                  (b.type == TemplateButtonType.url
                          ? AutomationStrings.msgButtonUrlField
                          : AutomationStrings.msgButtonPhoneField)
                      .tr(),
              help:
                  (b.type == TemplateButtonType.url
                          ? AutomationStrings.msgButtonUrlHelp
                          : AutomationStrings.msgButtonPhoneHelp)
                      .tr(),
              ltr: true,
              enabled: widget.enabled,
              onChanged: (String v) => _set(
                b.type == TemplateButtonType.url ? _now.copyWith(url: v) : _now.copyWith(phone: v),
              ),
            ),
          if (b.type == TemplateButtonType.quickReply)
            AppCheckbox(
              value: b.key == TemplateRules.talkToSomeone,
              label: AutomationStrings.msgButtonTalk.tr(),
              help: AutomationStrings.msgButtonTalkHelp.tr(),
              onChanged: widget.enabled
                  ? (bool on) => _set(
                      TemplateButton(
                        type: TemplateButtonType.quickReply,
                        text: _now.text,
                        // Back to an ordinary choice: a fresh key (made by the draft).
                        key: on ? TemplateRules.talkToSomeone : '',
                      ),
                    )
                  : null,
            ),
        ],
      ),
    );
  }
}
