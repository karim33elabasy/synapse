import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/inbox_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/inbox/domain/rules/inbox_rules.dart';
import 'package:synapse/features/inbox/presentation/manager/thread_cubit.dart';

/// The reply box (specs/016 "Composer"): grows from one to six lines, Enter sends and Shift+Enter
/// adds a line, a counter past 3,500 of 4,096. Offline it is disabled and says so; the text stays
/// as this conversation's draft. When the reply window has closed it becomes **Send by hand**.
class Composer extends StatefulWidget {
  const Composer({
    required this.block,
    required this.online,
    required this.draft,
    required this.onDraft,
    required this.onSend,
    required this.onSendByHand,
    required this.manualLeft,
    this.focusNode,
    this.onSendTemplate,
    this.onConversationMessage,
    super.key,
  });

  final ComposerBlock block;
  final bool online;

  /// The text kept for this conversation.
  final String draft;
  final ValueChanged<String> onDraft;

  /// Sends; a returned failure means the text is kept.
  final Future<Failure?> Function(String text) onSend;

  /// Null when this conversation cannot be sent by hand (nobody linked yet).
  final VoidCallback? onSendByHand;
  final int manualLeft;
  final FocusNode? focusNode;

  /// **Send a template** when the window has closed (specs/017 FR-023); null hides it.
  final VoidCallback? onSendTemplate;

  /// The "+" that sends an approved conversation message with its buttons (specs/017 R5); null hides it.
  final VoidCallback? onConversationMessage;

  @override
  State<Composer> createState() => _ComposerState();
}

class _ComposerState extends State<Composer> {
  late final TextEditingController _text = TextEditingController(text: widget.draft);
  late final FocusNode _node = widget.focusNode ?? FocusNode(debugLabel: 'composer');

  @override
  void initState() {
    super.initState();
    _node.onKeyEvent = _onKey;
  }

  @override
  void dispose() {
    _node.onKeyEvent = null;
    if (widget.focusNode == null) {
      _node.dispose();
    }
    _text.dispose();
    super.dispose();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    if (e is KeyDownEvent &&
        (e.logicalKey == LogicalKeyboardKey.enter ||
            e.logicalKey == LogicalKeyboardKey.numpadEnter) &&
        !HardwareKeyboard.instance.isShiftPressed) {
      unawaited(_send());
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  /// "Not connected" only warns: the server decides on send, so a renewed key works at once
  /// even before the new status has synced to this PC.
  bool get _canType =>
      (widget.block == ComposerBlock.none || widget.block == ComposerBlock.notConnected) &&
      widget.online;

  /// Clears at once and never waits: each message is queued in order with its own bubble
  /// (sending, sent, failed with **Send again**). Only "no internet" gives the text back.
  Future<void> _send() async {
    final String text = _text.text;
    if (!_canType || !InboxRules.canSend(text)) {
      return;
    }
    _text.clear();
    widget.onDraft('');
    final Failure? f = await widget.onSend(text);
    if (!mounted || f == null) {
      return;
    }
    final bool offline = f is NeedsInternetFailure;
    if (offline && _text.text.isEmpty) {
      _text.text = text;
      widget.onDraft(text);
    }
    AppToast.show(
      context,
      message: offline ? InboxStrings.composerOffline.tr() : f.messageKey.tr(),
      tone: offline ? AppTone.info : AppTone.danger,
    );
  }

  String? _blockedText() => switch (widget.block) {
    ComposerBlock.noPermission => InboxStrings.composerNoPermission.tr(),
    ComposerBlock.doNotMessage => InboxStrings.composerDoNotMessage.tr(),
    ComposerBlock.noWhatsapp => InboxStrings.composerNoWhatsapp.tr(),
    ComposerBlock.metaWindowClosed => InboxStrings.composerMetaWindowClosed.tr(),
    ComposerBlock.notConnected || ComposerBlock.windowClosed || ComposerBlock.none => null,
  };

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final String? blocked = _blockedText();
    return Container(
      padding: const EdgeInsets.all(AppSizes.s12),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: c.border)),
      ),
      child: blocked != null
          ? AppBanner(
              message: blocked,
              icon: AppIcons.info,
              fg: c.textSecondary,
              bg: c.surfaceSunken,
            )
          : widget.block == ComposerBlock.windowClosed
          ? _byHand(context)
          : widget.block == ComposerBlock.notConnected
          ? Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                AppBanner(
                  message: InboxStrings.composerNotConnected.tr(),
                  icon: AppIcons.warning,
                  fg: c.warning,
                  bg: c.warningSoft,
                ),
                const SizedBox(height: AppSizes.s8),
                _field(context),
              ],
            )
          : _field(context),
    );
  }

  Widget _byHand(BuildContext context) {
    final bool none = widget.manualLeft <= 0;
    final VoidCallback? go = widget.onSendByHand;
    final VoidCallback? template = widget.onSendTemplate;
    return Row(
      spacing: AppSizes.s12,
      children: <Widget>[
        if (template != null)
          AppButton(
            key: const ValueKey<String>('inbox_send_template'),
            label: InboxStrings.templateSendButton.tr(),
            icon: AppIcons.send,
            onPressed: widget.online ? template : null,
            disabledReason: InboxStrings.composerOffline.tr(),
          ),
        Expanded(
          child: Text(
            none
                ? InboxStrings.manualLimitReached.tr()
                : InboxStrings.manualLeftToday.tr(args: <String>['${widget.manualLeft}']),
            style: context.type.caption.copyWith(color: context.colors.textMuted),
          ),
        ),
        AppButton(
          key: const ValueKey<String>('inbox_send_by_hand'),
          label: InboxStrings.manualButton.tr(),
          icon: AppIcons.byHand,
          variant: template != null ? AppButtonVariant.secondary : AppButtonVariant.primary,
          onPressed: none || go == null ? null : go,
          disabledReason: none
              ? InboxStrings.manualLimitReached.tr()
              : InboxStrings.manualNeedsPerson.tr(),
        ),
      ],
    );
  }

  Widget _field(BuildContext context) {
    final AppColors c = context.colors;
    final bool offline = !widget.online;
    return ListenableBuilder(
      listenable: _text,
      builder: (BuildContext context, Widget? _) {
        final int n = _text.text.length;
        final bool tooLong = n > InboxRules.maxText;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          spacing: AppSizes.s4,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              spacing: AppSizes.s8,
              children: <Widget>[
                if (widget.onConversationMessage != null)
                  AppIconButton(
                    key: const ValueKey<String>('inbox_conversation_message'),
                    icon: AppIcons.add,
                    tooltip: InboxStrings.templateSessionTitle.tr(),
                    onPressed: offline ? null : widget.onConversationMessage,
                  ),
                Expanded(
                  child: AppTextField(
                    key: const ValueKey<String>('inbox_composer'),
                    controller: _text,
                    focusNode: _node,
                    kind: AppTextFieldKind.multiline,
                    minLines: 1,
                    maxLines: 6,
                    enabled: !offline,
                    placeholder: offline
                        ? InboxStrings.composerOffline.tr()
                        : InboxStrings.composerHint.tr(),
                    help: InboxStrings.composerKeys.tr(),
                    onChanged: widget.onDraft,
                  ),
                ),
                AppButton(
                  key: const ValueKey<String>('inbox_send'),
                  label: InboxStrings.composerSend.tr(),
                  icon: AppIcons.send,
                  onPressed: offline || tooLong || _text.text.trim().isEmpty
                      ? null
                      : () => unawaited(_send()),
                  disabledReason: offline
                      ? InboxStrings.composerOffline.tr()
                      : (tooLong ? InboxStrings.composerTooLong.tr() : null),
                ),
              ],
            ),
            if (offline)
              Text(
                InboxStrings.composerDraftKept.tr(),
                style: context.type.caption.copyWith(color: c.textMuted),
              )
            else if (n > InboxRules.counterFrom)
              Text(
                InboxStrings.composerCounter.tr(args: <String>['$n', '${InboxRules.maxText}']),
                textAlign: TextAlign.end,
                style: context.type.caption.copyWith(color: tooLong ? c.danger : c.textMuted),
              ),
          ],
        );
      },
    );
  }
}
