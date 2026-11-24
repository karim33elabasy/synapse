import 'package:dartz/dartz.dart' show Either;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/automation/domain/entities/message_template.dart';
import 'package:synapse/features/automation/domain/rules/template_rules.dart';
import 'package:synapse/features/automation/presentation/messages/manager/messages_cubit.dart';
import 'package:synapse/features/automation/presentation/messages/widgets/template_buttons_editor.dart';
import 'package:synapse/features/automation/presentation/messages/widgets/template_draft.dart';
import 'package:synapse/features/automation/presentation/messages/widgets/template_form.dart';
import 'package:synapse/features/automation/presentation/messages/widgets/template_labels.dart';
import 'package:synapse/features/automation/presentation/messages/widgets/template_preview.dart';

/// The message editor (`AppSideSheet` 560): fields, buttons, a phone-sized preview, **Save** (offline) and **Submit
/// to Meta** (online). Rejected: Meta's reason and **Edit and submit again**; saving an approved one makes the next
/// version while the approved one keeps being sent (research R2).
class TemplateSheet extends StatefulWidget {
  const TemplateSheet({required this.template, super.key});

  /// Null adds a new message.
  final MessageTemplateEntity? template;

  @override
  State<TemplateSheet> createState() => _TemplateSheetState();
}

class _TemplateSheetState extends State<TemplateSheet> {
  late final TemplateDraft _draft = TemplateDraft(widget.template);
  bool _busy = false;
  Map<String, String> _errors = const <String, String>{};

  MessageTemplateEntity? get _t => widget.template;

  /// A later version waits for Meta: nothing changes here until Meta answers.
  bool get _newerUnderReview => _t?.newerVersion?.status == TemplateStatus.submitted;

  bool _enabled(MessagesCubit cubit) =>
      cubit.canManage &&
      !_busy &&
      !_newerUnderReview &&
      TemplateRules.editMode(_t) != TemplateEditMode.locked;

  @override
  void dispose() {
    _draft.dispose();
    super.dispose();
  }

  void _toast(String message, {AppTone tone = AppTone.success}) =>
      mounted ? AppToast.show(context, message: message, tone: tone) : null;

  /// Saves (when something changed or the message is new), then submits when asked. Closes on success.
  Future<void> _save({required bool submit}) async {
    final MessagesCubit cubit = context.read<MessagesCubit>();
    setState(() {
      _busy = true;
      _errors = const <String, String>{};
    });
    String? id = _t?.id;
    if (_t == null || _draft.changed) {
      final Either<Failure, String> saved = await cubit.save(_draft.params());
      id = saved.fold((Failure f) {
        if (f is ValidationFailure) {
          _errors = <String, String>{f.field: f.messageKey.tr()};
        } else {
          _toast(f.messageKey.tr(), tone: AppTone.danger);
        }
        return null;
      }, (String id) => id);
    }
    if (!mounted) {
      return;
    }
    if (id == null) {
      setState(() => _busy = false);
      return;
    }
    if (!submit) {
      _toast(AutomationStrings.msgSaved.tr());
      Navigator.of(context).pop();
      return;
    }
    final Either<Failure, String> sent = await cubit.submit(id);
    if (!mounted) {
      return;
    }
    sent.fold(
      (Failure f) {
        // The text is saved; only Meta's part failed.
        _toast(
          AutomationStrings.msgSavedNotSubmitted.tr(args: <String>[f.messageKey.tr()]),
          tone: AppTone.danger,
        );
        setState(() => _busy = false);
      },
      (String status) {
        _toast(
          (status == TemplateStatus.approved.code
                  ? AutomationStrings.msgApprovedAtOnce
                  : AutomationStrings.msgSubmitted)
              .tr(),
        );
        Navigator.of(context).pop();
      },
    );
  }

  Future<void> _delete(MessageTemplateEntity t) async {
    final MessagesCubit cubit = context.read<MessagesCubit>();
    final String name = t.nameIn(context.locale.languageCode);
    final bool ok = await showAppConfirm(
      context,
      title: AutomationStrings.msgDeleteTitle.tr(args: <String>[name]),
      body:
          (t.metaTemplateId == null
                  ? AutomationStrings.msgDeleteBodyLocal
                  : AutomationStrings.msgDeleteBodyMeta)
              .tr(),
      confirmLabel: AutomationStrings.msgDelete.tr(),
      cancelLabel: CommonStrings.cancel.tr(),
      danger: true,
    );
    if (!ok || !mounted) {
      return;
    }
    setState(() => _busy = true);
    final Failure? f = await cubit.delete(t);
    if (!mounted) {
      return;
    }
    if (f != null) {
      setState(() => _busy = false);
      _toast(f.messageKey.tr(), tone: AppTone.danger);
      return;
    }
    _toast(AutomationStrings.msgDeleted.tr(args: <String>[name]));
    Navigator.of(context).pop();
  }

  /// The state line: under review, a newer version waiting, rejected (Meta's reason), or the next version.
  Widget? _banner(BuildContext context) {
    final MessageTemplateEntity? t = _t;
    final AppColors c = context.colors;
    if (t == null) {
      return null;
    }
    final MessageTemplateEntity? newer = t.newerVersion;
    final (String, bool)? line = switch (TemplateRules.editMode(t)) {
      _ when newer != null && newer.status == TemplateStatus.submitted => (
        AutomationStrings.msgNoteNewerUnderReview.tr(
          args: <String>['${newer.version}', '${t.version}'],
        ),
        false,
      ),
      TemplateEditMode.locked => (AutomationStrings.msgLockedReason.tr(), false),
      TemplateEditMode.newVersion => (
        AutomationStrings.msgNewVersionNote.tr(args: <String>['${t.version + 1}', '${t.version}']),
        false,
      ),
      TemplateEditMode.inPlace when t.status == TemplateStatus.rejected => (
        TemplateLabels.note(t) ?? '',
        true,
      ),
      TemplateEditMode.inPlace => null,
    };
    if (line == null || line.$1.isEmpty) {
      return null;
    }
    return AppBanner(
      message: line.$1,
      icon: line.$2 ? AppIcons.error : AppIcons.info,
      fg: line.$2 ? c.danger : c.textSecondary,
      bg: line.$2 ? c.dangerSoft : c.surfaceSunken,
    );
  }

  @override
  Widget build(BuildContext context) {
    final MessagesCubit cubit = context.watch<MessagesCubit>();
    final TemplatesContext ctx = cubit.state.context;
    final MessageTemplateEntity? t = _t;
    final bool enabled = _enabled(cubit);
    return AppSideSheet(
      title: t == null ? AutomationStrings.msgNew.tr() : t.nameIn(context.locale.languageCode),
      closeTooltip: CommonStrings.close.tr(),
      onCloseRequested: () => Navigator.of(context).pop(),
      footer: ListenableBuilder(
        listenable: _draft,
        builder: (BuildContext context, _) => _footer(cubit, ctx),
      ),
      child: ListenableBuilder(
        listenable: _draft,
        builder: (BuildContext context, _) {
          final Widget? banner = _banner(context);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSizes.s16,
            children: <Widget>[
              ?banner,
              TemplateForm(
                draft: _draft,
                prices: ctx,
                enabled: enabled,
                isNew: t == null,
                errors: _errors,
              ),
              TemplateButtonsEditor(
                draft: _draft,
                enabled: enabled,
                errorText: _errors[TemplateFields.buttons],
              ),
              TemplatePreview(
                language: _draft.language,
                header: _draft.isSession ? '' : _draft.header.text,
                body: _draft.body.text,
                footer: _draft.isSession ? '' : _draft.footer.text,
                buttons: _draft.buttons,
                fallbacks: _draft.fallbacks,
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _footer(MessagesCubit cubit, TemplatesContext ctx) {
    final MessageTemplateEntity? t = _t;
    final bool enabled = _enabled(cubit);
    final TemplateEditMode mode = TemplateRules.editMode(t);
    final bool canSend =
        !_draft.isSession &&
        (t == null || TemplateRules.canSubmit(t) || mode == TemplateEditMode.newVersion);
    final String? sendBlocked = !ctx.online
        ? AutomationStrings.msgNeedsInternet.tr()
        : (!ctx.connected ? AutomationStrings.msgErrNotConnected.tr() : null);
    final String lockedReason = !cubit.canManage
        ? AutomationStrings.msgNoPermission.tr()
        : (_busy ? AutomationStrings.msgSaving.tr() : AutomationStrings.msgLockedReason.tr());
    return Wrap(
      spacing: AppSizes.s8,
      runSpacing: AppSizes.s8,
      alignment: WrapAlignment.end,
      children: <Widget>[
        if (t != null && cubit.canManage && t.status != TemplateStatus.submitted)
          AppButton(
            key: const ValueKey<String>('msg_delete'),
            label: AutomationStrings.msgDelete.tr(),
            variant: AppButtonVariant.danger,
            onPressed: _busy ? null : () => _delete(t),
            disabledReason: AutomationStrings.msgSaving.tr(),
          ),
        AppButton(
          label: CommonStrings.cancel.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
        ),
        AppButton(
          key: const ValueKey<String>('msg_save'),
          label:
              (mode == TemplateEditMode.newVersion
                      ? AutomationStrings.msgSaveNewVersion
                      : AutomationStrings.msgSave)
                  .tr(),
          variant: canSend ? AppButtonVariant.secondary : AppButtonVariant.primary,
          isLoading: _busy,
          onPressed: enabled && (t == null || _draft.changed) ? () => _save(submit: false) : null,
          disabledReason: enabled ? AutomationStrings.msgNothingChanged.tr() : lockedReason,
        ),
        if (canSend)
          AppButton(
            key: const ValueKey<String>('msg_submit'),
            label:
                (t?.status == TemplateStatus.rejected
                        ? AutomationStrings.msgSubmitAgain
                        : AutomationStrings.msgSubmit)
                    .tr(),
            icon: AppIcons.send,
            onPressed: enabled && sendBlocked == null ? () => _save(submit: true) : null,
            disabledReason: enabled ? sendBlocked : lockedReason,
          ),
      ],
    );
  }
}
