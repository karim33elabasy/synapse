import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/db/cols/engine_cols.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_description.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/features/automation/domain/entities/flow_editor_data.dart';
import 'package:synapse/features/automation/domain/entities/flow_step.dart';
import 'package:synapse/features/automation/domain/entities/message_template.dart';
import 'package:synapse/features/automation/presentation/flows/step_sheets/step_fields.dart';
import 'package:synapse/features/automation/presentation/flows/widgets/flow_labels.dart';
import 'package:synapse/features/automation/presentation/messages/widgets/template_labels.dart';
import 'package:synapse/features/automation/presentation/messages/widgets/template_preview.dart';

/// A message step (ui-contract "Step editors · Message"): how it is sent and the two fallbacks (SMS and e-mail are
/// listed as not ready yet), the template, the conversation message used while the window is open, "not after",
/// and a preview with the fallback texts.
class MessageStepForm extends StatelessWidget {
  const MessageStepForm({
    required this.step,
    required this.data,
    required this.onChanged,
    required this.enabled,
    super.key,
  });

  final StepDraft step;
  final FlowEditorData data;
  final ValueChanged<StepDraft> onChanged;
  final bool enabled;

  static const List<String> methods = <String>['wa_auto', 'wa_manual', 'call_task', 'sms', 'email'];
  static const String _none = '';

  void _set(String col, Object? v) {
    if (enabled) {
      onChanged(step.withField(col, v));
    }
  }

  Widget _method(String col, String label, String help, {required bool optional}) =>
      AppSelect<String>(
        key: ValueKey<String>('step_$col'),
        label: label,
        help: help,
        items: <String>[if (optional) _none, ...methods],
        labelOf: (String m) =>
            m == _none ? AutomationStrings.flowNoFallback.tr() : FlowLabels.method(m),
        value: step.text(col) ?? (optional ? _none : null),
        placeholder: AutomationStrings.flowChoose.tr(),
        onChanged: (String m) {
          // SMS and e-mail are shown but not ready yet (FR-019): they cannot be chosen.
          if (m != 'sms' && m != 'email') {
            _set(col, m == _none ? null : m);
          }
        },
      );

  @override
  Widget build(BuildContext context) {
    final String lang = context.locale.languageCode;
    final List<MessageTemplateEntity> templates = <MessageTemplateEntity>[
      for (final MessageTemplateEntity t in data.templates)
        if (!t.isSession) t,
    ];
    final List<MessageTemplateEntity> sessions = <MessageTemplateEntity>[
      for (final MessageTemplateEntity t in data.templates)
        if (t.isSession) t,
    ];
    final MessageTemplateEntity? chosen =
        FlowLabels.template(data.templates, step.text(FlowStepsCols.templateId)) ??
        FlowLabels.template(data.templates, step.text(FlowStepsCols.sessionTemplateId));
    String name(MessageTemplateEntity t) =>
        '${t.nameIn(lang)} · v${t.version} · '
        '${t.isSession ? AutomationStrings.categoryService.tr() : TemplateLabels.category(t.category)} · '
        '${TemplateLabels.status(t.status).word}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s16,
      children: <Widget>[
        _method(
          FlowStepsCols.method,
          AutomationStrings.flowMethod.tr(),
          AutomationStrings.flowMethodHelp.tr(),
          optional: false,
        ),
        _method(
          FlowStepsCols.fallback1,
          AutomationStrings.flowFallback1.tr(),
          AutomationStrings.flowFallbackHelp.tr(),
          optional: true,
        ),
        _method(
          FlowStepsCols.fallback2,
          AutomationStrings.flowFallback2.tr(),
          AutomationStrings.flowFallbackHelp.tr(),
          optional: true,
        ),
        AppSelect<String>(
          key: const ValueKey<String>('step_template'),
          label: AutomationStrings.flowTemplate.tr(),
          description: AutomationStrings.flowTemplateDesc.tr(),
          help: AutomationStrings.flowTemplateHelp.tr(),
          items: <String>[_none, for (final MessageTemplateEntity t in templates) t.id],
          labelOf: (String id) => id == _none
              ? AutomationStrings.flowNone.tr()
              : name(templates.firstWhere((MessageTemplateEntity t) => t.id == id)),
          value: step.text(FlowStepsCols.templateId) ?? _none,
          placeholder: AutomationStrings.flowChoose.tr(),
          onChanged: (String id) => _set(FlowStepsCols.templateId, id == _none ? null : id),
        ),
        AppSelect<String>(
          key: const ValueKey<String>('step_session'),
          label: AutomationStrings.flowSession.tr(),
          description: AutomationStrings.flowSessionDesc.tr(),
          help: AutomationStrings.flowSessionHelp.tr(),
          items: <String>[_none, for (final MessageTemplateEntity t in sessions) t.id],
          labelOf: (String id) => id == _none
              ? AutomationStrings.flowNone.tr()
              : name(sessions.firstWhere((MessageTemplateEntity t) => t.id == id)),
          value: step.text(FlowStepsCols.sessionTemplateId) ?? _none,
          placeholder: AutomationStrings.flowChoose.tr(),
          onChanged: (String id) => _set(FlowStepsCols.sessionTemplateId, id == _none ? null : id),
        ),
        DurationField(
          key: ValueKey<String>('not_after_${step.id}'),
          label: AutomationStrings.flowNotAfter.tr(),
          description: AutomationStrings.flowNotAfterDesc.tr(),
          help: AutomationStrings.flowNotAfterHelp.tr(),
          minutes: step.number(FlowStepsCols.notAfterMinutes),
          enabled: enabled,
          onChanged: (int? m) => onChanged(
            step.withFields(<String, Object?>{
              FlowStepsCols.notAfterMinutes: m == null || m < 1 ? null : m,
              FlowStepsCols.notAfterAnchor: m == null
                  ? null
                  : (step.text(FlowStepsCols.notAfterAnchor) ?? 'due'),
            }),
          ),
        ),
        if (step.number(FlowStepsCols.notAfterMinutes) != null)
          AppSegmented<String>(
            label: AutomationStrings.flowNotAfterAnchor.tr(),
            help: AutomationStrings.flowNotAfterAnchorHelp.tr(),
            value: step.text(FlowStepsCols.notAfterAnchor) ?? 'due',
            onChanged: (String a) => _set(FlowStepsCols.notAfterAnchor, a),
            segments: <AppSegment<String>>[
              AppSegment<String>(value: 'due', label: AutomationStrings.flowAnchorDue.tr()),
              AppSegment<String>(value: 'subject', label: AutomationStrings.flowAnchorSubject.tr()),
            ],
          ),
        if (chosen == null)
          AppDescription(AutomationStrings.flowPickTemplate.tr())
        else
          TemplatePreview(
            language: chosen.language,
            header: chosen.headerText ?? '',
            body: chosen.body,
            footer: chosen.footer ?? '',
            buttons: chosen.buttons,
            fallbacks: chosen.variableFallbacks,
          ),
      ],
    );
  }
}
