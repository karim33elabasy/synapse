import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/strings/inbox_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/features/patients/domain/entities/came_from.dart';
import 'package:synapse/features/patients/presentation/manager/came_from_cubit.dart';
import 'package:synapse/features/patients/presentation/widgets/patient_filter_labels.dart'
    show heardFromLabel;

/// The words of where a person came from: "Ad: headline · date", "From an ad" (a member who
/// does not see the Inbox cannot read the ad), "Direct message" or "Walk-in".
String cameFromLabel(CameFrom c, String lang) {
  final DateTime? at = c.at;
  return switch (c.kind) {
    CameFromKind.ad when at != null => InboxStrings.personCameAd.tr(
      args: <String>[(c.headline ?? '').trim(), AppFormat.date(at.toLocal(), lang)],
    ),
    CameFromKind.ad => InboxStrings.personCameAdHidden.tr(),
    CameFromKind.directMessage => InboxStrings.personCameDirect.tr(),
    CameFromKind.walkIn => InboxStrings.personCameWalkIn.tr(),
    CameFromKind.form => cameFromFormLabel(c.page, c.campaign),
    CameFromKind.heard => heardFromLabel(c.heard ?? 'other'),
  };
}

/// «من: الصفحة الرئيسية · الحملة: …» for a person who filled in the clinic's website form (specs/024).
String cameFromFormLabel(String? page, String? campaign) {
  final String where = (page ?? '').isEmpty || page == 'home'
      ? InboxStrings.personCameFormHome.tr()
      : page!;
  final String c = (campaign ?? '').trim();
  return c.isEmpty
      ? InboxStrings.personCameForm.tr(args: <String>[where])
      : InboxStrings.personCameFormCampaign.tr(args: <String>[where, c]);
}

/// "Came from" on the profile (specs/016 T033): the first ad, or Direct message / Walk-in, kept for
/// life; and "Will link when online" while a lead link of this person waits for the internet.
/// Shows nothing when the route gives no [CameFromCubit].
class CameFromSection extends StatelessWidget {
  const CameFromSection({super.key});

  @override
  Widget build(BuildContext context) {
    final CameFromCubit? cubit = _maybe(context);
    if (cubit == null) {
      return const SizedBox.shrink();
    }
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final String lang = Localizations.localeOf(context).languageCode;
    return BlocBuilder<CameFromCubit, CameFromState>(
      bloc: cubit,
      builder: (BuildContext context, CameFromState s) {
        final CameFrom? from = s.cameFrom;
        if (!s.loaded || from == null) {
          return const SizedBox.shrink();
        }
        return Padding(
          padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s16),
          child: AppSection(
            key: const ValueKey<String>('profile_came_from'),
            title: InboxStrings.personCameFrom.tr(),
            icon: from.kind == CameFromKind.ad ? AppIcons.megaphone : AppIcons.chat,
            child: Wrap(
              spacing: AppSizes.s8,
              runSpacing: AppSizes.s8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                Text(cameFromLabel(from, lang), style: t.body.copyWith(color: c.textPrimary)),
                if (s.linkWaiting)
                  AppStatusChip(
                    key: const ValueKey<String>('profile_link_waiting'),
                    label: InboxStrings.personLinkWaiting.tr(),
                    icon: AppIcons.syncWaiting,
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  static CameFromCubit? _maybe(BuildContext context) {
    try {
      return BlocProvider.of<CameFromCubit>(context);
    } on Object {
      return null;
    }
  }
}
