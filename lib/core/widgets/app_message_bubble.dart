import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/inbox_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_pressable.dart';

/// Where one of our messages is (specs/016 "Bubbles").
enum AppMessageStatus { queued, sent, delivered, read, failed }

extension AppMessageStatusWord on AppMessageStatus {
  String get word => switch (this) {
    AppMessageStatus.queued => InboxStrings.messageQueued.tr(),
    AppMessageStatus.sent => InboxStrings.messageSent.tr(),
    AppMessageStatus.delivered => InboxStrings.messageDelivered.tr(),
    AppMessageStatus.read => InboxStrings.messageRead.tr(),
    AppMessageStatus.failed => InboxStrings.messageFailed.tr(),
  };
}

/// The direction a text should be laid out in, from its first strong letter: each message
/// keeps its own direction whatever the app's language.
ui.TextDirection appTextDirectionOf(String text, ui.TextDirection fallback) {
  for (final int rune in text.runes) {
    if ((rune >= 0x0590 && rune <= 0x08FF) || (rune >= 0xFB1D && rune <= 0xFEFC)) {
      return ui.TextDirection.rtl;
    }
    if ((rune >= 0x41 && rune <= 0x5A) ||
        (rune >= 0x61 && rune <= 0x7A) ||
        (rune >= 0xC0 && rune <= 0x24F)) {
      return ui.TextDirection.ltr;
    }
  }
  return fallback;
}

/// The line under a message: time, then the state as an icon and, where the contract asks,
/// a word. Queued is a clock, sent one tick, delivered two ticks, read two `primary` ticks and
/// "Read", failed a `danger` mark with the plain reason and **Send again**. A message sent by
/// hand says so and has no ticks. Screen readers always hear the word.
class AppMessageState extends StatelessWidget {
  const AppMessageState({
    required this.time,
    this.status,
    this.byHand = false,
    this.failedReason,
    this.onSendAgain,
    this.onSendTemplate,
    this.speak = true,
    super.key,
  });

  /// The time, already formatted ("12:24").
  final String time;

  /// False inside [AppMessageBubble], which says the state together with the text.
  final bool speak;

  /// Null for their messages (only the time shows).
  final AppMessageStatus? status;
  final bool byHand;

  /// The plain reason a message was not sent ("no internet"), already worded.
  final String? failedReason;
  final VoidCallback? onSendAgain;

  /// Instead of Send again when the message can only go as a template (window closed).
  final VoidCallback? onSendTemplate;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final AppMessageStatus? st = status;
    final bool failed = st == AppMessageStatus.failed;
    final Color muted = failed ? c.danger : c.textMuted;
    final TextStyle small = t.caption.copyWith(color: muted);
    final List<Widget> parts = <Widget>[];
    if (failed) {
      final String? reason = failedReason;
      final String said = reason == null
          ? InboxStrings.messageFailed.tr()
          : InboxStrings.messageFailedReason.tr(args: <String>[reason]);
      parts.addAll(<Widget>[
        Icon(AppIcons.error, size: AppSizes.chipIcon, color: c.danger),
        Text(said, style: small),
        if (onSendAgain != null)
          _SendAgain(onPressed: onSendAgain!)
        else if (onSendTemplate != null)
          _SendAgain(onPressed: onSendTemplate!, label: InboxStrings.messageSendTemplate.tr()),
      ]);
    } else {
      parts.add(Text(time, textDirection: ui.TextDirection.ltr, style: t.numeric(small)));
      if (byHand) {
        parts.addAll(<Widget>[
          Icon(AppIcons.byHand, size: AppSizes.chipIcon, color: c.textMuted),
          Text(InboxStrings.messageByHand.tr(), style: small),
        ]);
      } else if (st != null) {
        parts.add(_ticks(context, st));
      }
    }
    return Semantics(
      label: speak ? _spoken() : null,
      container: speak,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSizes.s4 + AppSizes.s2,
        children: <Widget>[
          for (final Widget p in parts)
            switch (p) {
              _SendAgain() => p,
              Text() when failed => Flexible(child: ExcludeSemantics(child: p)),
              _ => ExcludeSemantics(child: p),
            },
        ],
      ),
    );
  }

  String _spoken() {
    final AppMessageStatus? st = status;
    if (st == AppMessageStatus.failed) {
      final String? reason = failedReason;
      return reason == null
          ? InboxStrings.messageFailed.tr()
          : InboxStrings.messageFailedReason.tr(args: <String>[reason]);
    }
    final String state = byHand ? InboxStrings.messageByHand.tr() : (st?.word ?? '');
    return state.isEmpty ? time : '$time, $state';
  }

  Widget _ticks(BuildContext context, AppMessageStatus st) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final IconData icon = switch (st) {
      AppMessageStatus.queued => AppIcons.clock,
      AppMessageStatus.sent => AppIcons.tick,
      AppMessageStatus.delivered || AppMessageStatus.read => AppIcons.doubleTick,
      AppMessageStatus.failed => AppIcons.error,
    };
    final bool read = st == AppMessageStatus.read;
    final Color color = read ? c.primary : c.textMuted;
    return Tooltip(
      message: st.word,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSizes.s2 + 1,
        children: <Widget>[
          Icon(icon, size: AppSizes.chipIcon + 1, color: color),
          if (read)
            Text(
              st.word,
              style: t.caption.copyWith(color: color, fontWeight: FontWeight.w500),
            ),
        ],
      ),
    );
  }
}

class _SendAgain extends StatelessWidget {
  const _SendAgain({required this.onPressed, this.label});

  final VoidCallback onPressed;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final String label = this.label ?? InboxStrings.messageSendAgain.tr();
    return AppPressable(
      onPressed: onPressed,
      radius: AppSizes.rSm,
      semanticLabel: label,
      builder: (BuildContext context, PressState s) => Container(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSizes.s4 + AppSizes.s2,
          vertical: AppSizes.s2,
        ),
        decoration: BoxDecoration(
          color: s.hovered ? c.surface : AppColors.transparent,
          borderRadius: BorderRadius.circular(AppSizes.rSm),
        ),
        child: Text(
          label,
          style: context.type.caption.copyWith(color: c.danger, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

/// One message (specs/016 "Bubbles"). Theirs sits on the start side on `surface` with a
/// border; ours on the end side on `primarySoft`. At most 560 wide, radius `r12`, selectable
/// text in its own direction, and [AppMessageState] under it. A failed message of ours turns
/// `dangerSoft` with a `danger` border and says why in words.
///
/// The thread spaces bubbles: 8 between bubbles of one sender, 16 between senders.
class AppMessageBubble extends StatelessWidget {
  const AppMessageBubble({
    required this.text,
    required this.time,
    required this.ours,
    this.status,
    this.byHand = false,
    this.failedReason,
    this.onSendAgain,
    this.onSendTemplate,
    this.senderName,
    this.media,
    this.label,
    this.buttons = const <String>[],
    super.key,
  });

  /// A small line above the text naming where it came from ("Template · Crown reminder", specs/017).
  final String? label;

  /// The titles of its reply buttons, shown under the text as the person sees them (not pressable here).
  final List<String> buttons;

  /// The message text; empty for a media message without a caption.
  final String text;

  /// The time, already formatted ("12:24").
  final String time;
  final bool ours;
  final AppMessageStatus? status;
  final bool byHand;
  final String? failedReason;
  final VoidCallback? onSendAgain;
  final VoidCallback? onSendTemplate;

  /// Who wrote their message, for screen readers.
  final String? senderName;

  /// A media tile shown above the text (kind, size, Open).
  final Widget? media;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final bool failed = ours && status == AppMessageStatus.failed;
    final ui.TextDirection appDir = Directionality.of(context);
    final ui.TextDirection textDir = appTextDirectionOf(text, appDir);
    // Ours: the page's `.bub.out`, primary 26% sliding to accent 16%, laid on the surface so the
    // bubble stays opaque and the text contrast is the plain one.
    final bool tinted = ours && !failed;
    final Color bg = failed ? c.dangerSoft : (ours ? c.primarySoft : c.surfaceRaised);
    final Gradient? tint = tinted
        ? LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            colors: <Color>[
              Color.alphaBlend(c.primary.withValues(alpha: 0.26), c.surface),
              Color.alphaBlend(c.accent.withValues(alpha: 0.16), c.surface),
            ],
          )
        : null;
    final Color border = failed ? c.danger : (ours ? AppColors.transparent : c.border);
    final AppMessageState state = AppMessageState(
      time: time,
      status: ours ? status : null,
      byHand: ours && byHand,
      failedReason: failedReason,
      onSendAgain: onSendAgain,
      onSendTemplate: onSendTemplate,
      speak: false,
    );
    final String said = <String>[
      ?label,
      text,
      ...buttons,
    ].where((String s) => s.isNotEmpty).join('. ');
    final String spoken = ours
        ? InboxStrings.messageSemanticsOurs.tr(args: <String>[said, state._spoken()])
        : InboxStrings.messageSemanticsTheirs.tr(args: <String>[senderName ?? '', said]);
    final Widget? m = media;
    return Align(
      alignment: ours ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppSizes.bubbleMax),
        child: Semantics(
          label: spoken,
          container: true,
          child: Container(
            padding: const EdgeInsetsDirectional.fromSTEB(
              AppSizes.s12,
              AppSizes.s8,
              AppSizes.s12,
              AppSizes.s4 + AppSizes.s2,
            ),
            decoration: BoxDecoration(
              color: tint == null ? bg : null,
              gradient: tint,
              borderRadius: BorderRadius.circular(AppSizes.rLg),
              border: Border.all(color: border),
              boxShadow: ours
                  ? null
                  : <BoxShadow>[
                      BoxShadow(
                        color: c.shadow.withValues(alpha: 0.06),
                        blurRadius: AppSizes.s12,
                        offset: const Offset(0, 2),
                      ),
                    ],
            ),
            child: IntrinsicWidth(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  if (m != null) ...<Widget>[m, const SizedBox(height: AppSizes.s4)],
                  if (label != null && label!.isNotEmpty)
                    ExcludeSemantics(
                      child: Text(label!, style: t.caption.copyWith(color: c.textMuted)),
                    ),
                  if (text.isNotEmpty)
                    ExcludeSemantics(
                      child: SelectableText(
                        text,
                        textDirection: textDir,
                        textAlign: TextAlign.start,
                        style: t.body.copyWith(color: c.textPrimary),
                      ),
                    ),
                  for (final String b in buttons)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(top: AppSizes.s4),
                      child: ExcludeSemantics(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            vertical: AppSizes.s4,
                            horizontal: AppSizes.s8,
                          ),
                          decoration: BoxDecoration(
                            color: c.surface,
                            borderRadius: BorderRadius.circular(AppSizes.rMd),
                            border: Border.all(color: c.border),
                          ),
                          child: Text(
                            b,
                            textAlign: TextAlign.center,
                            style: t.caption.copyWith(color: c.primary),
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: AppSizes.s2),
                  Align(alignment: AlignmentDirectional.centerEnd, child: state),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
