import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/inbox_strings.dart';
import 'package:synapse/core/strings/inbox_team_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_pressable.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/inbox/domain/rules/inbox_rules.dart';
import 'package:synapse/features/inbox/presentation/manager/thread_cubit.dart';

/// One saved reply (`/shortcut` in the composer, specs/028 round 2).
typedef SavedReply = ({String shortcut, String title, String body});

/// The reply box (specs/016 "Composer"): grows from one to six lines, Enter sends and Shift+Enter
/// adds a line, a counter past 3,500 of 4,096. Typing `/` lists the clinic's saved replies: arrows pick,
/// Enter or Tab puts the text in with its variables filled ({name}, {clinic}), Esc closes the list. Offline it is disabled and says so; the text stays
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
    this.savedReplies,
    this.fillVariables,
    this.onManageReplies,
    this.onAttach,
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

  /// The clinic's saved replies, read when `/` is first typed; null turns the feature off.
  final Future<List<SavedReply>> Function()? savedReplies;

  /// Fills {name}, {clinic}... in a saved reply for this conversation.
  final Future<String> Function(String body)? fillVariables;

  /// Opens the saved replies list to add or edit one; null hides the link.
  final VoidCallback? onManageReplies;

  /// The paper-clip: pick a photo or PDF and send it; null hides it.
  final VoidCallback? onAttach;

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

  List<SavedReply>? _replies;
  bool _loadingReplies = false;
  int _pick = 0;

  /// The saved replies matching what follows `/` (nothing when the text is not a `/` query).
  List<SavedReply> get _matches {
    final String t = _text.text;
    if (widget.savedReplies == null || !t.startsWith('/') || t.contains(RegExp(r'\s'))) {
      return const <SavedReply>[];
    }
    final String q = t.substring(1).toLowerCase();
    return (_replies ?? const <SavedReply>[])
        .where(
          (SavedReply r) =>
              r.shortcut.toLowerCase().startsWith(q) || r.title.toLowerCase().contains(q),
        )
        .take(6)
        .toList();
  }

  bool get _slash =>
      widget.savedReplies != null &&
      _text.text.startsWith('/') &&
      !_text.text.contains(RegExp(r'\s'));

  Future<void> _ensureReplies() async {
    if (_replies != null || _loadingReplies || widget.savedReplies == null) {
      return;
    }
    _loadingReplies = true;
    try {
      final List<SavedReply> r = await widget.savedReplies!();
      if (mounted) setState(() => _replies = r);
    } on Object {
      if (mounted) setState(() => _replies = const <SavedReply>[]);
    } finally {
      _loadingReplies = false;
    }
  }

  Future<void> _insert(SavedReply r) async {
    String body = r.body;
    try {
      body = await widget.fillVariables?.call(r.body) ?? r.body;
    } on Object {
      body = r.body;
    }
    if (!mounted) {
      return;
    }
    _text.value = TextEditingValue(
      text: body,
      selection: TextSelection.collapsed(offset: body.length),
    );
    widget.onDraft(body);
    _pick = 0;
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    final List<SavedReply> m = _matches;
    if (m.isNotEmpty && (e is KeyDownEvent || e is KeyRepeatEvent)) {
      if (e.logicalKey == LogicalKeyboardKey.arrowDown) {
        setState(() => _pick = (_pick + 1) % m.length);
        return KeyEventResult.handled;
      }
      if (e.logicalKey == LogicalKeyboardKey.arrowUp) {
        setState(() => _pick = (_pick - 1 + m.length) % m.length);
        return KeyEventResult.handled;
      }
      if (e.logicalKey == LogicalKeyboardKey.enter ||
          e.logicalKey == LogicalKeyboardKey.numpadEnter ||
          e.logicalKey == LogicalKeyboardKey.tab) {
        unawaited(_insert(m[_pick.clamp(0, m.length - 1)]));
        return KeyEventResult.handled;
      }
      if (e.logicalKey == LogicalKeyboardKey.escape) {
        _text.clear();
        widget.onDraft('');
        return KeyEventResult.handled;
      }
    }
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
    final TextStyle muted = context.type.caption.copyWith(color: context.colors.textMuted);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s8,
      children: <Widget>[
        // Why there is no typing box, and what to do instead.
        Text(
          template == null
              ? '${InboxStrings.composerWindowClosedWhy.tr()} '
                    '${InboxStrings.composerWindowClosedNoTemplates.tr()}'
              : InboxStrings.composerWindowClosedWhy.tr(),
          key: const ValueKey<String>('inbox_window_closed_why'),
          style: muted,
        ),
        Row(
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
                    : InboxStrings.manualLeftToday.counted(widget.manualLeft),
                style: muted,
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
            if (_slash) _replyList(context),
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
                if (widget.onAttach != null)
                  AppIconButton(
                    key: const ValueKey<String>('inbox_attach'),
                    icon: AppIcons.image,
                    tooltip: InboxTeamStrings.attach.tr(),
                    onPressed: offline ? null : widget.onAttach,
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
                    help: widget.savedReplies == null
                        ? InboxStrings.composerKeys.tr()
                        : '${InboxStrings.composerKeys.tr()} · ${InboxTeamStrings.repliesHint.tr()}',
                    onChanged: (String v) {
                      widget.onDraft(v);
                      if (v.startsWith('/')) {
                        _pick = 0;
                        unawaited(_ensureReplies());
                      }
                    },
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

  Widget _replyList(BuildContext context) {
    final AppColors c = context.colors;
    final List<SavedReply> m = _matches;
    return Container(
      key: const ValueKey<String>('inbox_saved_replies'),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border.all(color: c.border),
        borderRadius: BorderRadius.circular(AppSizes.rMd),
      ),
      padding: const EdgeInsets.all(AppSizes.s4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (m.isEmpty)
            Padding(
              padding: const EdgeInsets.all(AppSizes.s8),
              child: Text(InboxTeamStrings.repliesNone.tr(), style: context.type.caption),
            ),
          for (int i = 0; i < m.length; i++)
            AppPressable(
              key: ValueKey<String>('saved_reply_${m[i].shortcut}'),
              onPressed: () => unawaited(_insert(m[i])),
              builder: (BuildContext context, PressState _) => Container(
                color: i == _pick ? c.surfaceSunken : AppColors.transparent,
                padding: const EdgeInsets.all(AppSizes.s8),
                child: Text(
                  '/${m[i].shortcut}  ${m[i].title}\n${m[i].body}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.caption,
                ),
              ),
            ),
          if (widget.onManageReplies != null)
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: AppButton(
                label: InboxTeamStrings.repliesManage.tr(),
                variant: AppButtonVariant.ghost,
                onPressed: widget.onManageReplies,
              ),
            ),
        ],
      ),
    );
  }
}
