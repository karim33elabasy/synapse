import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/desk_strings.dart';
import 'package:synapse/core/strings/time_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/time_input.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';

/// "5:00 pm" (or 17:00) for a minute of the clinic day, the way the clinic reads the clock.
String deskClock(int minutes) =>
    TimeInput.clock(minutes, amLabel: TimeStrings.am.tr(), pmLabel: TimeStrings.pm.tr());

/// "12 min" for an item that started at [since]; empty when it is new.
String deskAge(DateTime now, DateTime? since) {
  if (since == null) {
    return '';
  }
  final int m = now.difference(since).inMinutes;
  // A visit left unbilled on an earlier day (the "To pay" list keeps a week) reads in days.
  if (m >= 24 * 60) {
    return DeskStrings.deskAgeDays.tr(args: <String>['${m ~/ (24 * 60)}']);
  }
  return m <= 0 ? '' : DeskStrings.deskAgeMin.tr(args: <String>['$m']);
}

/// One block of the Desk: a title with its count, then rows. With nothing to show it shrinks to
/// one friendly line instead of leaving a hole in the screen.
class DeskBlock extends StatelessWidget {
  const DeskBlock({
    required this.title,
    required this.emptyText,
    required this.children,
    this.emptyKey,
    this.tone = AppTone.neutral,
    this.footer,
    this.trailing,
    this.gap = false,
    this.hero = false,
    this.icon,
    this.iconTone,
    super.key,
  });

  final String title;

  /// The block's icon badge, so each block is told apart at a glance.
  final IconData? icon;
  final TagColors? iconTone;
  final String emptyText;

  /// Beside the title (for example the Help switch of "Next steps").
  final Widget? trailing;

  /// The one hero card of the screen: draws the brand gradient thread along its top edge.
  final bool hero;

  /// Rows are cards of their own: space between them instead of a divider line.
  final bool gap;
  final List<Widget> children;
  final Key? emptyKey;

  /// Colour of the count: warning for things that wait on the receptionist.
  final AppTone tone;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return AppCard(
      hero: hero,
      padding: const EdgeInsets.all(AppSizes.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          AppSectionHeader(
            icon: icon,
            tone: iconTone,
            trailing: trailing,
            title: Row(
              spacing: AppSizes.s8,
              children: <Widget>[
                Flexible(
                  child: Text(title, style: context.type.subtitle.copyWith(color: c.textPrimary)),
                ),
                if (children.isNotEmpty) AppStatusChip(label: '${children.length}', tone: tone),
              ],
            ),
          ),
          if (children.isEmpty)
            Padding(
              key: emptyKey,
              padding: const EdgeInsets.only(top: AppSizes.s12),
              child: Row(
                spacing: AppSizes.s8,
                children: <Widget>[
                  Icon(AppIcons.checkCircle, size: AppSizes.iconDesktop, color: c.textMuted),
                  Expanded(
                    child: Text(
                      emptyText,
                      style: context.type.body.copyWith(color: c.textSecondary),
                    ),
                  ),
                ],
              ),
            )
          else
            for (int i = 0; i < children.length; i++) ...<Widget>[
              if (i == 0)
                const SizedBox(height: AppSizes.s4)
              else if (gap)
                const SizedBox(height: AppSizes.s8)
              else
                Container(height: 1, color: c.border),
              children[i],
            ],
          ?footer,
        ],
      ),
    );
  }
}

/// One row of a block: the words, a small second line (who, how long), and one action.
/// At least 56 high so a finger hits it on a tablet.
class DeskRow extends StatelessWidget {
  const DeskRow({required this.title, this.leading, this.subtitle, this.trailing, super.key});

  final String title;
  final Widget? leading;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppSizes.rowTouch),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSizes.s4),
        child: Row(
          spacing: AppSizes.s12,
          children: <Widget>[
            ?leading,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.type.bodyStrong.copyWith(color: c.textPrimary),
                  ),
                  if (subtitle != null && subtitle!.isNotEmpty)
                    Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.type.caption.copyWith(color: c.textSecondary),
                    ),
                ],
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    );
  }
}
