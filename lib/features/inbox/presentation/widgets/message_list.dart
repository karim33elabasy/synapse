import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/inbox_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_motion.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_message_bubble.dart';
import 'package:synapse/core/widgets/app_pressable.dart';
import 'package:synapse/features/inbox/domain/entities/message_entity.dart';
import 'package:synapse/features/inbox/presentation/widgets/inbox_labels.dart';

/// The bubbles of a thread, newest at the bottom, with day separators, "Load earlier messages" at
/// the top and a "New messages ↓" pill when something arrives while reading older messages.
class MessageList extends StatefulWidget {
  const MessageList({
    required this.messages,
    required this.now,
    required this.senderName,
    required this.online,
    required this.loadingEarlier,
    required this.earlierDone,
    required this.onLoadEarlier,
    required this.onSendAgain,
    required this.mediaBuilder,
    this.windowOpen = true,
    this.onSendTemplate,
    super.key,
  });

  /// Oldest first.
  final List<MessageEntity> messages;
  final DateTime now;
  final String senderName;
  final bool online;
  final bool loadingEarlier;
  final bool earlierDone;
  final VoidCallback onLoadEarlier;
  final ValueChanged<MessageEntity> onSendAgain;

  /// Whether the reply window is open: a failed message is retried only while it is.
  final bool windowOpen;

  /// Opens the template sheet from a failed bubble that can only go as a template; null hides it.
  final VoidCallback? onSendTemplate;
  final Widget Function(MessageEntity m) mediaBuilder;

  @override
  State<MessageList> createState() => _MessageListState();
}

class _MessageListState extends State<MessageList> {
  final ScrollController _scroll = ScrollController();
  bool _newBelow = false;

  bool get _atBottom => !_scroll.hasClients || _scroll.offset < AppSizes.s48;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_newBelow && _atBottom) {
        setState(() => _newBelow = false);
      }
    });
  }

  @override
  void didUpdateWidget(MessageList old) {
    super.didUpdateWidget(old);
    final String? before = old.messages.isEmpty ? null : old.messages.last.id;
    final String? after = widget.messages.isEmpty ? null : widget.messages.last.id;
    if (after != null && after != before && before != null && !_atBottom) {
      _newBelow = true;
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _toBottom() {
    setState(() => _newBelow = false);
    unawaited(
      _scroll.animateTo(
        0,
        duration: AppMotion.of(context, AppMotion.quick),
        curve: AppMotion.easeOut,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final String lang = Localizations.localeOf(context).languageCode;
    final List<MessageEntity> all = widget.messages;
    final DateTime localNow = widget.now.toLocal();
    return Stack(
      children: <Widget>[
        ListView.builder(
          controller: _scroll,
          reverse: true,
          padding: const EdgeInsets.all(AppSizes.s16),
          itemCount: all.length + 1,
          itemBuilder: (BuildContext context, int i) {
            if (i == all.length) {
              return _Earlier(
                online: widget.online,
                loading: widget.loadingEarlier,
                done: widget.earlierDone,
                onLoad: widget.onLoadEarlier,
              );
            }
            final int at = all.length - 1 - i;
            final MessageEntity m = all[at];
            final MessageEntity? prev = at > 0 ? all[at - 1] : null;
            final bool newDay =
                prev == null ||
                !DateUtils.isSameDay(prev.occurredAt.toLocal(), m.occurredAt.toLocal());
            final double gap = prev == null
                ? 0
                : (prev.ours == m.ours ? AppSizes.s8 : AppSizes.s16);
            return Column(
              key: ValueKey<String>('message_${m.id}'),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (newDay) _DaySeparator(label: InboxLabels.day(m.occurredAt, localNow, lang)),
                if (!newDay) SizedBox(height: gap),
                AppMessageBubble(
                  text: m.body,
                  time: InboxLabels.clock(m.occurredAt),
                  ours: m.ours,
                  status: InboxLabels.status(m),
                  byHand: m.byHand,
                  failedReason: InboxLabels.failedReason(m),
                  onSendAgain: InboxLabels.canSendAgain(m, windowOpen: widget.windowOpen)
                      ? () => widget.onSendAgain(m)
                      : null,
                  onSendTemplate:
                      widget.onSendTemplate != null &&
                          InboxLabels.offersTemplate(m, windowOpen: widget.windowOpen)
                      ? widget.onSendTemplate
                      : null,
                  senderName: widget.senderName,
                  media: m.kind.isMedia ? widget.mediaBuilder(m) : null,
                  label: InboxLabels.templateLine(m, lang),
                  buttons: m.buttons,
                ),
              ],
            );
          },
        ),
        if (_newBelow)
          PositionedDirectional(
            bottom: AppSizes.s16,
            start: 0,
            end: 0,
            child: Center(child: _NewPill(onPressed: _toBottom)),
          ),
      ],
    );
  }
}

class _DaySeparator extends StatelessWidget {
  const _DaySeparator({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(vertical: AppSizes.s16),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: context.type.caption.copyWith(color: context.colors.textMuted),
      ),
    );
  }
}

class _Earlier extends StatelessWidget {
  const _Earlier({
    required this.online,
    required this.loading,
    required this.done,
    required this.onLoad,
  });

  final bool online;
  final bool loading;
  final bool done;
  final VoidCallback onLoad;

  @override
  Widget build(BuildContext context) {
    final TextStyle muted = context.type.caption.copyWith(color: context.colors.textMuted);
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s8),
      child: Center(
        child: done
            ? Text(InboxStrings.threadStart.tr(), style: muted)
            : (online
                  ? AppButton(
                      key: const ValueKey<String>('inbox_load_earlier'),
                      label: InboxStrings.threadLoadEarlier.tr(),
                      variant: AppButtonVariant.ghost,
                      isLoading: loading,
                      onPressed: loading ? null : onLoad,
                    )
                  : Text(InboxStrings.threadLoadEarlierOffline.tr(), style: muted)),
      ),
    );
  }
}

class _NewPill extends StatelessWidget {
  const _NewPill({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final String label = InboxStrings.threadNewMessages.tr();
    return AppPressable(
      onPressed: onPressed,
      radius: AppSizes.rXl,
      semanticLabel: label,
      builder: (BuildContext context, PressState s) => Container(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSizes.s12,
          vertical: AppSizes.s4 + AppSizes.s2,
        ),
        decoration: BoxDecoration(
          color: s.hovered ? c.primaryHover : c.primary,
          borderRadius: BorderRadius.circular(AppSizes.rXl),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSizes.s4,
          children: <Widget>[
            Icon(AppIcons.chevronDown, size: AppSizes.chipIcon, color: c.onPrimary),
            Text(label, style: context.type.label.copyWith(color: c.onPrimary)),
          ],
        ),
      ),
    );
  }
}
