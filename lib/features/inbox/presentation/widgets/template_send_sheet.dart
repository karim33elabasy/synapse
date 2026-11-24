import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/inbox_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_description.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_message_bubble.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/automation/domain/catalogue/variables.dart';
import 'package:synapse/features/automation/domain/entities/message_template.dart';
import 'package:synapse/features/automation/domain/rules/template_rules.dart';
import 'package:synapse/features/inbox/domain/rules/inbox_rules.dart';
import 'package:synapse/features/inbox/presentation/manager/thread_cubit.dart';

/// Opens the send sheet: an approved template when the reply window is closed ([TemplateKind.template],
/// specs/017 FR-023), or a conversation message with reply buttons while it is open ([TemplateKind.session]).
Future<void> showTemplateSendSheet(
  BuildContext context, {
  required ThreadCubit cubit,
  required TemplateKind kind,
}) => showAppSideSheet<void>(
  context,
  builder: (_) => TemplateSendSheet(cubit: cubit, kind: kind),
);

class TemplateSendSheet extends StatefulWidget {
  const TemplateSendSheet({required this.cubit, required this.kind, super.key});

  final ThreadCubit cubit;
  final TemplateKind kind;

  @override
  State<TemplateSendSheet> createState() => _TemplateSendSheetState();
}

class _TemplateSendSheetState extends State<TemplateSendSheet> {
  StreamSubscription<List<MessageTemplateEntity>>? _sub;
  List<MessageTemplateEntity> _templates = const <MessageTemplateEntity>[];
  bool _loaded = false;
  MessageTemplateEntity? _picked;
  Map<String, String> _prefill = const <String, String>{};
  final Map<String, TextEditingController> _values = <String, TextEditingController>{};
  final TextEditingController _text = TextEditingController();
  bool _sending = false;

  bool get _session => widget.kind == TemplateKind.session;

  @override
  void initState() {
    super.initState();
    _sub = widget.cubit.templates(widget.kind).listen((List<MessageTemplateEntity> t) {
      if (mounted) {
        setState(() {
          _templates = t;
          _loaded = true;
        });
      }
    });
    unawaited(
      widget.cubit.templateValues().then((Map<String, String> v) {
        if (mounted) {
          setState(() => _prefill = v);
          final MessageTemplateEntity? p = _picked;
          if (p != null) {
            _pick(p);
          }
        }
      }),
    );
  }

  @override
  void dispose() {
    _sub?.cancel();
    for (final TextEditingController c in _values.values) {
      c.dispose();
    }
    _text.dispose();
    super.dispose();
  }

  List<String> _variables(MessageTemplateEntity t) =>
      TemplateRules.variablesOf(header: t.headerText, body: t.body, footer: t.footer);

  /// Picks a message: its variables prefilled with the person's values (editable); a conversation message's
  /// text filled in, ready to edit.
  void _pick(MessageTemplateEntity t) {
    for (final TextEditingController c in _values.values) {
      c.dispose();
    }
    _values
      ..clear()
      ..addAll(<String, TextEditingController>{
        for (final String v in _variables(t)) v: TextEditingController(text: _prefill[v] ?? ''),
      });
    _text.text = TemplateRules.render(t.body, _prefill, t.variableFallbacks);
    setState(() => _picked = t);
  }

  Map<String, String> get _filled => <String, String>{
    for (final MapEntry<String, TextEditingController> e in _values.entries)
      e.key: e.value.text.trim(),
  };

  /// A variable with neither a value nor a fallback (Meta refuses an empty value).
  bool _missing(MessageTemplateEntity t) => _values.entries.any(
    (MapEntry<String, TextEditingController> e) =>
        e.value.text.trim().isEmpty && (t.variableFallbacks[e.key] ?? '').trim().isEmpty,
  );

  String _preview(MessageTemplateEntity t) => _session
      ? _text.text.trim()
      : TemplateRules.render(
          <String?>[
            t.headerText,
            t.body,
            t.footer,
          ].whereType<String>().where((String s) => s.trim().isNotEmpty).join('\n'),
          _filled,
          t.variableFallbacks,
        );

  Future<void> _send(MessageTemplateEntity t) async {
    setState(() => _sending = true);
    final Failure? f = _session
        ? await widget.cubit.sendSession(t, _text.text)
        : await widget.cubit.sendTemplate(t, _filled, _preview(t));
    if (!mounted) {
      return;
    }
    if (f != null) {
      setState(() => _sending = false);
      AppToast.show(context, message: f.messageKey.tr(), tone: AppTone.danger);
      return;
    }
    Navigator.of(context).pop();
  }

  String? _blocked(MessageTemplateEntity? t) {
    if (!widget.cubit.state.online) {
      return InboxStrings.composerOffline.tr();
    }
    if (t == null) {
      return InboxStrings.templatePickFirst.tr();
    }
    if (_session &&
        (_text.text.trim().isEmpty || _text.text.trim().length > TemplateRules.bodyMax)) {
      return InboxStrings.templateTextNeeded.tr();
    }
    if (!_session && _missing(t)) {
      return InboxStrings.templateMissingValue.tr();
    }
    return _sending ? InboxStrings.templateSending.tr() : null;
  }

  @override
  Widget build(BuildContext context) {
    final String lang = context.locale.languageCode;
    final MessageTemplateEntity? t = _picked;
    return AppSideSheet(
      title: (_session ? InboxStrings.templateSessionTitle : InboxStrings.templateSendTitle).tr(),
      closeTooltip: CommonStrings.close.tr(),
      onCloseRequested: () => Navigator.of(context).pop(),
      footer: ListenableBuilder(
        listenable: Listenable.merge(<Listenable>[_text, ..._values.values]),
        builder: (BuildContext context, _) {
          final String? blocked = _blocked(t);
          return Row(
            mainAxisAlignment: MainAxisAlignment.end,
            spacing: AppSizes.s8,
            children: <Widget>[
              AppButton(
                label: CommonStrings.cancel.tr(),
                variant: AppButtonVariant.ghost,
                onPressed: _sending ? null : () => Navigator.of(context).pop(),
              ),
              AppButton(
                key: const ValueKey<String>('inbox_template_send'),
                label: InboxStrings.templateSend.tr(),
                icon: AppIcons.send,
                isLoading: _sending,
                onPressed: blocked == null && t != null ? () => unawaited(_send(t)) : null,
                disabledReason: blocked,
              ),
            ],
          );
        },
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s16,
        children: <Widget>[
          AppDescription(
            (_session ? InboxStrings.templateSessionDesc : InboxStrings.templateSendDesc).tr(),
          ),
          if (_loaded && _templates.isEmpty)
            AppDescription(
              (_session ? InboxStrings.templateNoSession : InboxStrings.templateNone).tr(),
            )
          else
            AppSelect<String>(
              key: const ValueKey<String>('inbox_template_pick'),
              label: InboxStrings.templatePick.tr(),
              help: InboxStrings.templatePickHelp.tr(),
              placeholder: InboxStrings.templatePickFirst.tr(),
              items: <String>[for (final MessageTemplateEntity x in _templates) x.id],
              labelOf: (String id) =>
                  _templates
                      .where((MessageTemplateEntity x) => x.id == id)
                      .firstOrNull
                      ?.nameIn(lang) ??
                  '',
              value: t?.id,
              onChanged: (String id) {
                final MessageTemplateEntity? x = _templates
                    .where((MessageTemplateEntity y) => y.id == id)
                    .firstOrNull;
                if (x != null) {
                  _pick(x);
                }
              },
            ),
          if (t != null) ..._fields(t),
          if (t != null)
            ListenableBuilder(
              listenable: Listenable.merge(<Listenable>[_text, ..._values.values]),
              builder: (BuildContext context, _) => AppMessageBubble(
                text: _preview(t),
                time: InboxStrings.templatePreviewTime.tr(),
                ours: true,
                label: t.nameIn(lang),
                buttons: <String>[
                  for (final TemplateButton b in t.buttons)
                    if (b.type == TemplateButtonType.quickReply) b.text,
                ],
              ),
            ),
        ],
      ),
    );
  }

  List<Widget> _fields(MessageTemplateEntity t) {
    if (_session) {
      return <Widget>[
        AppTextField(
          key: const ValueKey<String>('inbox_session_text'),
          controller: _text,
          label: InboxStrings.templateText.tr(),
          help: InboxStrings.templateTextHelp.tr(),
          kind: AppTextFieldKind.multiline,
          minLines: 3,
          maxLines: 8,
          maxLength: InboxRules.maxText < TemplateRules.bodyMax
              ? InboxRules.maxText
              : TemplateRules.bodyMax,
        ),
      ];
    }
    return <Widget>[
      for (final MapEntry<String, TextEditingController> e in _values.entries)
        AppTextField(
          key: ValueKey<String>('inbox_template_value_${e.key}'),
          controller: e.value,
          label: MessageVariables.byKey(e.key)?.name.tr() ?? e.key,
          help:
              MessageVariables.byKey(e.key)?.description.tr() ??
              InboxStrings.templateValueHelp.tr(),
          placeholder: (t.variableFallbacks[e.key] ?? '').isEmpty
              ? InboxStrings.templateValueNeeded.tr()
              : InboxStrings.templateValueFallback.tr(args: <String>[t.variableFallbacks[e.key]!]),
          maxLength: 200,
        ),
    ];
  }
}
