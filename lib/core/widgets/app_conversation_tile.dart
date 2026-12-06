import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/messaging/window_rules.dart';
import 'package:synapse/core/strings/inbox_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_motion.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/theme/density.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_list_tile.dart';
import 'package:synapse/core/widgets/app_pressable.dart';
import 'package:synapse/core/widgets/app_temperature_chip.dart';
import 'package:synapse/core/widgets/app_value_text.dart';
import 'package:synapse/core/widgets/app_window_chip.dart';

/// What a media message is, shown as a word with an icon ("Photo", "Voice note").
enum AppMediaKind { photo, voice, video, document, sticker, location, contact, other }

extension AppMediaKindLook on AppMediaKind {
  String get word => switch (this) {
    AppMediaKind.photo => InboxStrings.listMediaPhoto.tr(),
    AppMediaKind.voice => InboxStrings.listMediaVoice.tr(),
    AppMediaKind.video => InboxStrings.listMediaVideo.tr(),
    AppMediaKind.document => InboxStrings.listMediaDocument.tr(),
    AppMediaKind.sticker => InboxStrings.listMediaSticker.tr(),
    AppMediaKind.location => InboxStrings.listMediaLocation.tr(),
    AppMediaKind.contact => InboxStrings.listMediaContact.tr(),
    AppMediaKind.other => InboxStrings.listMediaOther.tr(),
  };

  IconData get icon => switch (this) {
    AppMediaKind.photo => AppIcons.image,
    AppMediaKind.voice => AppIcons.voice,
    AppMediaKind.video => AppIcons.video,
    AppMediaKind.document => AppIcons.file,
    AppMediaKind.sticker => AppIcons.sticker,
    AppMediaKind.location => AppIcons.location,
    AppMediaKind.contact => AppIcons.contactCard,
    AppMediaKind.other => AppIcons.chat,
  };
}

/// One conversation in the Inbox list (specs/016 "Conversation list").
///
/// Avatar (initials tinted from the name, or `#` for an unknown number), the name or the
/// number (left-to-right), the last message on one muted line ("You: …" when ours; media as a
/// word with an icon), the time of the last message, the unread count, then the temperature
/// chip and one window chip: how long the person has waited ([waitingFor], `warning`) or the
/// reply window ([window]). States: default, hover (`surfaceSunken`), selected (`primarySoft`
/// with a 3 px `primary` bar on the start side), unread (name in `bodyStrong`).
class AppConversationTile extends StatelessWidget {
  const AppConversationTile({
    required this.time,
    this.name,
    this.phone,
    this.preview = '',
    this.ours = false,
    this.media,
    this.unreadCount = 0,
    this.temperature,
    this.temperatureReason,
    this.window,
    this.waitingFor,
    this.selected = false,
    this.badges = const <Widget>[],
    this.onPressed,
    super.key,
  }) : assert(name != null || phone != null, 'A conversation shows a name or a number');

  /// The person's name; null when the number is not linked to anyone yet.
  final String? name;

  /// The number in E.164, shown when there is no [name].
  final String? phone;

  /// The last message's text (or its caption).
  final String preview;

  /// The last message is ours: it starts with "You:".
  final bool ours;

  /// Set when the last message is a photo, voice note…
  final AppMediaKind? media;

  /// The time of the last message, already formatted (time today, day name this week, date).
  final String time;
  final int unreadCount;
  final AppTemperature? temperature;

  /// The temperature's one-line reason (hover and screen readers).
  final String? temperatureReason;

  /// The reply window, from [WindowRules.at]; shown when [waitingFor] is null.
  final WindowState? window;

  /// How long the person has waited for a reply; replaces the window chip.
  final Duration? waitingFor;
  final bool selected;

  /// Chips before the temperature: the lead chip, the channel (Messenger, Instagram).
  final List<Widget> badges;
  final VoidCallback? onPressed;

  /// The layer that carries the hover tint; tests read its colour.
  static const Key hoverLayerKey = ValueKey<String>('conversation_hover');

  String _previewText() {
    final AppMediaKind? m = media;
    final String body = m == null ? preview : (preview.isEmpty ? m.word : '${m.word} · $preview');
    return ours ? InboxStrings.listOurs.tr(args: <String>[body]) : body;
  }

  String _spoken(String who) {
    final AppMediaKind? m = media;
    final String body = m == null ? preview : (preview.isEmpty ? m.word : '${m.word}, $preview');
    final List<String> parts = <String>[
      who,
      if (ours) InboxStrings.listOursSemantics.tr(args: <String>[body]) else body,
      time,
      if (unreadCount > 0) InboxStrings.listUnread.tr(args: <String>['$unreadCount']),
      if (temperature != null)
        InboxStrings.temperatureSemantics.tr(args: <String>[temperature!.word]),
      if (waitingFor != null)
        InboxStrings.listWaitingFor.tr(args: <String>[appWindowDuration(waitingFor!)]),
    ];
    return parts.where((String p) => p.isNotEmpty).join(', ');
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final bool unread = unreadCount > 0;
    final String? n = name;
    final double minHeight = AppDensity.isTouchOf(context)
        ? AppSizes.conversationRowTouch
        : AppSizes.conversationRowDesktop;
    final TextStyle nameStyle =
        (unread ? t.bodyStrong : t.body.copyWith(fontWeight: FontWeight.w500)).copyWith(
          color: c.textPrimary,
        );
    final Duration? waited = waitingFor;
    final WindowState? w = window;
    final List<Widget> chips = <Widget>[
      ...badges,
      if (temperature != null) AppTemperatureChip(temperature!, reason: temperatureReason),
      if (waited != null)
        AppStatusChip(
          label: InboxStrings.listWaitingFor.tr(args: <String>[appWindowDuration(waited)]),
          tone: AppTone.warning,
          icon: AppIcons.clock,
        )
      else if (w != null)
        AppWindowChip(state: w, compact: true),
    ];
    return AppPressable(
      onPressed: onPressed,
      radius: 0,
      semanticLabel: _spoken(n ?? phone ?? ''),
      builder: (BuildContext context, PressState s) {
        // Only the selection fades. The hover tint follows the pointer at once: when it faded
        // out over `AppMotion.quick` the row the pointer had just left stayed lit while the next
        // one lit up, so two rows (the one under the pointer and its neighbour) showed as hovered.
        final bool hoverTint = s.hovered && !selected;
        return ExcludeSemantics(
          child: AnimatedContainer(
            duration: AppMotion.of(context, AppMotion.quick),
            curve: AppMotion.easeOut,
            constraints: BoxConstraints(minHeight: minHeight),
            decoration: BoxDecoration(
              color: selected ? c.primarySoft : AppColors.transparent,
              border: Border(bottom: BorderSide(color: c.border)),
            ),
            child: ColoredBox(
              key: hoverLayerKey,
              color: hoverTint ? c.surfaceSunken : AppColors.transparent,
              child: Stack(
                children: <Widget>[
                  if (selected)
                    PositionedDirectional(
                      start: 0,
                      top: AppSizes.s8,
                      bottom: AppSizes.s8,
                      width: AppSizes.selectionBar,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: c.primary,
                          borderRadius: BorderRadius.circular(AppSizes.selectionBar),
                        ),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: AppSizes.s16,
                      vertical: AppSizes.s12,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: AppSizes.s12,
                      children: <Widget>[
                        SizedBox(
                          width: AppSizes.s40,
                          child: Align(
                            alignment: AlignmentDirectional.topStart,
                            child: n == null
                                ? _UnknownAvatar(color: c)
                                : AppAvatar(name: n, size: AppSizes.s32),
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              if (n != null)
                                Text(
                                  n,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: nameStyle,
                                )
                              else
                                AppPhoneText(phone!, style: nameStyle),
                              Row(
                                spacing: AppSizes.s4,
                                children: <Widget>[
                                  if (media != null)
                                    Icon(media!.icon, size: AppSizes.chipIcon, color: c.textMuted),
                                  Flexible(
                                    child: Text(
                                      _previewText(),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: t.label.copyWith(
                                        color: c.textMuted,
                                        fontWeight: FontWeight.w400,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if (chips.isNotEmpty) ...<Widget>[
                                const SizedBox(height: AppSizes.s4 + AppSizes.s2),
                                Wrap(
                                  spacing: AppSizes.s4 + AppSizes.s2,
                                  runSpacing: AppSizes.s4,
                                  children: chips,
                                ),
                              ],
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          mainAxisSize: MainAxisSize.min,
                          spacing: AppSizes.s4,
                          children: <Widget>[
                            Text(
                              time,
                              maxLines: 1,
                              style: t.numeric(t.caption.copyWith(color: c.textMuted)),
                            ),
                            if (unread) _CountPill(count: unreadCount),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _UnknownAvatar extends StatelessWidget {
  const _UnknownAvatar({required this.color});

  final AppColors color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: AppSizes.s32,
      height: AppSizes.s32,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: color.surfaceSunken, shape: BoxShape.circle),
      child: Icon(AppIcons.unknownNumber, size: AppSizes.chipIcon, color: color.textSecondary),
    );
  }
}

class _CountPill extends StatelessWidget {
  const _CountPill({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    return Container(
      constraints: const BoxConstraints(
        minWidth: AppSizes.countPill,
        minHeight: AppSizes.countPill,
      ),
      padding: const EdgeInsetsDirectional.symmetric(horizontal: AppSizes.s4 + AppSizes.s2),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: c.primary,
        borderRadius: BorderRadius.circular(AppSizes.countPill),
      ),
      child: Text(
        count > 99 ? '99+' : '$count',
        textDirection: ui.TextDirection.ltr,
        style: t.numeric(t.caption.copyWith(color: c.onPrimary, fontWeight: FontWeight.w600)),
      ),
    );
  }
}
