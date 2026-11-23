import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/inbox_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/features/inbox/domain/rules/window_rules.dart';

/// Which window a chip shows: the 24-hour reply window, or the free entry window after an ad.
enum AppWindowKind { reply, free }

/// "5 h 12 m", "2 d 4 h" or "42 m", in whole minutes rounded down ([WindowRules.parts]).
String appWindowDuration(Duration d) {
  final (int days, int hours, int minutes) = WindowRules.parts(d);
  if (days > 0) {
    return InboxStrings.windowDaysHours.tr(args: <String>['$days', '$hours']);
  }
  if (hours > 0) {
    return InboxStrings.windowHoursMinutes.tr(args: <String>['$hours', '$minutes']);
  }
  return InboxStrings.windowMinutes.tr(args: <String>['$minutes']);
}

/// The reply window or free window of a conversation (specs/016 "Window strip").
///
/// Tones: open is `info`, under one hour `warning`, closed neutral, free `success`. The full
/// form is the strip in the thread header; [compact] is the chip in a conversation row. Each
/// says its state in words, so colour is never the only signal. The caller rebuilds it each
/// minute with a fresh [WindowRules.at]; it does not animate.
class AppWindowChip extends StatelessWidget {
  const AppWindowChip({
    required this.state,
    this.kind = AppWindowKind.reply,
    this.compact = false,
    super.key,
  });

  final WindowState state;
  final AppWindowKind kind;
  final bool compact;

  /// True when there is something to show (a free chip with no free window shows nothing).
  bool get visible => kind == AppWindowKind.reply || state.freeLeft != null;

  AppTone get _tone {
    if (kind == AppWindowKind.free) {
      return AppTone.success;
    }
    return switch (state.tone) {
      ReplyWindowTone.open => AppTone.info,
      ReplyWindowTone.closingSoon => AppTone.warning,
      ReplyWindowTone.closed => AppTone.neutral,
    };
  }

  /// The sentence (or short chip text) with `{}` standing for the duration, and the duration.
  (String, String?) _text() {
    if (kind == AppWindowKind.free) {
      final String left = appWindowDuration(state.freeLeft ?? Duration.zero);
      return (compact ? InboxStrings.windowChipFree : InboxStrings.windowFree, left);
    }
    final String left = appWindowDuration(state.replyLeft);
    return switch (state.tone) {
      ReplyWindowTone.open => (
        compact ? InboxStrings.windowChipLeft : InboxStrings.windowOpen,
        left,
      ),
      ReplyWindowTone.closingSoon => (
        compact ? InboxStrings.windowChipLeft : InboxStrings.windowClosing,
        left,
      ),
      ReplyWindowTone.closed => (
        compact ? InboxStrings.windowChipClosed : InboxStrings.windowClosed,
        null,
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    if (!visible) {
      return const SizedBox.shrink();
    }
    final (String key, String? left) = _text();
    final bool timer = kind == AppWindowKind.reply && state.tone != ReplyWindowTone.closed;
    final String sentence = left == null ? key.tr() : key.tr(args: <String>[left]);
    if (compact) {
      return Semantics(
        label: sentence,
        excludeSemantics: true,
        child: AppStatusChip(label: sentence, tone: _tone, icon: timer ? AppIcons.timer : null),
      );
    }
    final AppTypography t = context.type;
    final ({Color fg, Color bg}) tc = toneColors(context.colors, _tone);
    final TextStyle base = t.caption.copyWith(color: tc.fg, fontWeight: FontWeight.w500);
    return Semantics(
      label: sentence,
      liveRegion: true,
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSizes.s8 + AppSizes.s2,
          vertical: AppSizes.s4 + 1,
        ),
        decoration: BoxDecoration(color: tc.bg, borderRadius: BorderRadius.circular(AppSizes.r6)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (timer) ...<Widget>[
              Icon(AppIcons.timer, size: AppSizes.chipIcon, color: tc.fg),
              const SizedBox(width: AppSizes.s4),
            ],
            Flexible(child: _sentence(key, left, base, t)),
          ],
        ),
      ),
    );
  }

  /// The sentence with the duration in bold with aligned digits. The duration keeps the
  /// language's direction: "5 س 12 د" reads right to left like the sentence around it.
  Widget _sentence(String key, String? left, TextStyle base, AppTypography t) {
    if (left == null) {
      return Text(key.tr(), style: base, maxLines: 3);
    }
    const String mark = '\u0000';
    final List<String> parts = key.tr(args: <String>[mark]).split(mark);
    final TextStyle bold = t.numeric(base.copyWith(fontWeight: FontWeight.w600));
    return Text.rich(
      TextSpan(
        children: <InlineSpan>[
          for (int i = 0; i < parts.length; i++) ...<InlineSpan>[
            if (parts[i].isNotEmpty) TextSpan(text: parts[i]),
            if (i < parts.length - 1) TextSpan(text: left, style: bold),
          ],
        ],
      ),
      style: base,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    );
  }
}
