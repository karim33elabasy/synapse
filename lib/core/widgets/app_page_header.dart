import 'package:flutter/material.dart';
import 'package:synapse/core/help/help_mode.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_description.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';

/// Screen title at the start, exactly one primary action at the end.
class AppPageHeader extends StatelessWidget {
  const AppPageHeader({
    required this.title,
    this.subtitle,
    this.overline,
    this.primaryAction,
    this.leading,
    this.help,
    this.hero,
    super.key,
  });

  final String title;
  final String? subtitle;

  /// For a screen about one record (a doctor, a patient): the screen's purpose as a small line
  /// above, while [title] carries the record's name (review C item 7).
  final String? overline;
  final Widget? primaryAction;
  final Widget? leading;

  /// The explanation behind the info icon after the title: what this screen is for.
  final String? help;

  /// A Hairline figure in a frame ([HairlineHero]) at the end side of the title, for the
  /// onboarding screens (set-up, ready, practice run) only; never on a screen that shows data.
  final Widget? hero;

  @override
  Widget build(BuildContext context) {
    // Help mode (specs/013 R7) shows the help line under the title; nothing listens without one.
    return help == null ? _build(context, false) : HelpModeBuilder(builder: _build);
  }

  Widget _build(BuildContext context, bool helpOn) {
    final AppColors c = context.colors;
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s16),
      child: Row(
        children: <Widget>[
          if (leading != null) ...<Widget>[leading!, const SizedBox(width: AppSizes.s8)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (overline != null)
                  Text(overline!, style: context.type.label.copyWith(color: c.textSecondary)),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: context.type.headline.copyWith(color: c.textPrimary),
                      ),
                    ),
                    if (help != null) ...<Widget>[
                      const SizedBox(width: AppSizes.s4),
                      AppInfoTip(title: title, body: help!),
                    ],
                  ],
                ),
                if (subtitle != null)
                  Text(subtitle!, style: context.type.body.copyWith(color: c.textSecondary)),
                if (helpOn) AppDescription(help!),
              ],
            ),
          ),
          if (hero != null) ...<Widget>[const SizedBox(width: AppSizes.s16), hero!],
          if (primaryAction != null) ...<Widget>[
            const SizedBox(width: AppSizes.s16),
            primaryAction!,
          ],
        ],
      ),
    );
  }
}
