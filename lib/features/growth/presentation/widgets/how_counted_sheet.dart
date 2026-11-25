import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/growth_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';

/// "How is this counted?" (specs/019 FR-015, Q7): the three parts, the 90 / 120-day windows, the order, refunds and
/// what never counts, in plain words; never "caused by".
class HowCountedSheet extends StatelessWidget {
  const HowCountedSheet({super.key});

  static Future<void> show(BuildContext context) =>
      showAppSideSheet<void>(context, width: 560, builder: (_) => const HowCountedSheet());

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    Widget part(String title, String body) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSizes.s4,
      children: <Widget>[
        Text(title, style: t.bodyStrong),
        Text(body, style: t.body.copyWith(color: c.textSecondary)),
      ],
    );
    return AppSideSheet(
      key: const ValueKey<String>('growth_how_counted'),
      title: GrowthStrings.howCounted.tr(),
      closeTooltip: CommonStrings.close.tr(),
      onCloseRequested: () => Navigator.of(context).pop(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s16,
        children: <Widget>[
          Text(GrowthStrings.cardSentence.tr(), style: t.body),
          part(GrowthStrings.partAds.tr(), GrowthStrings.howAds.tr()),
          part(GrowthStrings.partFlows.tr(), GrowthStrings.howFlows.tr()),
          part(GrowthStrings.partBack.tr(), GrowthStrings.howBack.tr()),
          Text(GrowthStrings.howOrder.tr(), style: t.body),
          Text(GrowthStrings.howRefunds.tr(), style: t.body),
          Text(GrowthStrings.howNever.tr(), style: t.body.copyWith(color: c.textSecondary)),
          Text(GrowthStrings.spentHelp.tr(), style: t.caption.copyWith(color: c.textSecondary)),
        ],
      ),
    );
  }
}
